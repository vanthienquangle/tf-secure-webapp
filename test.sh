#!/usr/bin/env bash
# Automated verification for the Nginx + Flask stack.
# Exits non-zero if any check fails.

set -u

BASE_URL="${BASE_URL:-http://localhost:8080}"
NETWORK="${NETWORK:-secure-app-net}"
PROXY="nginx-proxy"
APP="flask-app"

PASS=0
FAIL=0

pass() { echo "  [PASS] $1"; PASS=$((PASS + 1)); }
fail() { echo "  [FAIL] $1"; FAIL=$((FAIL + 1)); }

echo "== 1. Containers are running =="
for c in "$PROXY" "$APP"; do
  state=$(docker inspect -f '{{.State.Status}}' "$c" 2>/dev/null || echo "missing")
  [ "$state" = "running" ] && pass "$c is running" || fail "$c state: $state"
done

echo "== 2. Both containers are on the custom network '$NETWORK' =="
members=$(docker network inspect -f '{{range .Containers}}{{.Name}} {{end}}' "$NETWORK" 2>/dev/null || true)
for c in "$PROXY" "$APP"; do
  echo "$members" | grep -qw "$c" && pass "$c attached to $NETWORK" || fail "$c not on $NETWORK"
done

echo "== 3. Container-to-container HTTP by NAME (nginx-proxy -> flask-app:5000) =="
body=$(docker exec "$PROXY" wget -qO- "http://$APP:5000/health" 2>/dev/null || true)
echo "     response: $body"
echo "$body" | grep -q '"status":"ok"' && pass "nginx-proxy reached flask-app by name" || fail "name-based call failed"

echo "== 4. Host -> Nginx -> Flask (/health) =="
body=$(curl -s "$BASE_URL/health" || true)
echo "     response: $body"
echo "$body" | grep -q '"service":"flask"' && pass "/health served by Flask through Nginx" || fail "/health did not reach Flask"

echo "== 5. Request on / carries proxy headers =="
body=$(curl -s "$BASE_URL/" || true)
echo "     response: $body"
echo "$body" | grep -q '"via_proxy":true' && pass "Flask saw X-Forwarded-* headers from Nginx" || fail "proxy headers missing"

echo "== 6. Flask port is private (not published to host) =="
published=$(docker port "$APP" 2>/dev/null || true)
[ -z "$published" ] && pass "flask-app publishes no host ports" || fail "flask-app publishes: $published"
if curl -s --max-time 2 "http://localhost:5000/health" 2>/dev/null | grep -q '"service":"flask"'; then
  fail "Flask is reachable from the host on localhost:5000"
else
  pass "Flask is NOT reachable from the host on localhost:5000"
fi

echo "== 7. Security headers and hidden server version =="
headers=$(curl -s -D - -o /dev/null "$BASE_URL/health" | tr -d '\r')
for h in "X-Content-Type-Options: nosniff" "X-Frame-Options: DENY" "Referrer-Policy: no-referrer" "Content-Security-Policy:"; do
  echo "$headers" | grep -qi "^$h" && pass "header present -> $h" || fail "header missing -> $h"
done
server=$(echo "$headers" | grep -i '^Server:' || true)
echo "$server" | grep -qiE 'nginx/[0-9]' && fail "Server header leaks version: $server" || pass "Server header hides version ($server)"

echo "== 8. Rate limiting (30 rapid requests to /, limit 5 r/s + burst 5) =="
codes=""
for _ in $(seq 1 30); do
  codes="$codes $(curl -s -o /dev/null -w '%{http_code}' "$BASE_URL/")"
done
ok=$(echo "$codes" | tr ' ' '\n' | grep -c '^200$' || true)
limited=$(echo "$codes" | tr ' ' '\n' | grep -c '^429$' || true)
echo "     200 responses: $ok | 429 responses: $limited"
[ "$limited" -gt 0 ] && [ "$ok" -gt 0 ] && pass "excess requests were throttled with HTTP 429" || fail "rate limiting not observed"
sleep 2

echo "== 9. Named volume 'nginx-logs' stores access logs =="
lines=$(docker exec "$PROXY" sh -c 'wc -l < /var/log/nginx/proxy_access.log' 2>/dev/null | tr -d ' ' || echo 0)
echo "     access.log lines: $lines"
echo "     last entries:"
docker exec "$PROXY" tail -n 3 /var/log/nginx/proxy_access.log 2>/dev/null | sed 's/^/       /'
[ "${lines:-0}" -gt 0 ] && pass "access.log is written to the named volume" || fail "no log entries in volume"

echo
echo "Result: $PASS passed, $FAIL failed"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
exit 0
