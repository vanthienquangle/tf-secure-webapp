# Terraform & Docker IaC — Secure Web Application (Option 1)

Terraform (Docker provider) deploys a two-container stack on a user-defined network:

| Container     | Role                                   | Host exposure          |
|---------------|----------------------------------------|------------------------|
| `nginx-proxy` | Reverse proxy, security layer          | `127.0.0.1:8080` only  |
| `flask-app`   | Flask API (`/`, `/health`) on gunicorn | none (private)         |

```
host:8080 ──► nginx-proxy ──(secure-app-net, by name)──► flask-app:5000
                  ├─ bind mount:  ./nginx/nginx.conf → /etc/nginx/nginx.conf (ro)
                  └─ named volume: nginx-logs → /var/log/nginx
```

**Industry application:** Putting a reverse proxy in front of an app server is a standard production pattern. The proxy is the single public entry point, enforces security policy, and keeps the app off the network edge.

**Functionality beyond the lecture examples (all checked by `test.sh`):**
- **Rate limiting:** 5 req/s per client IP (burst 5). Excess requests get HTTP 429.
- **Security headers:** `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`, `Content-Security-Policy`. The Nginx version is hidden.
- **Private backend:** Flask publishes no host port. Only Nginx can reach it.
- **Hardened image:** Flask runs as a non-root user and has a Docker `HEALTHCHECK`.
- **Persistent logs:** Nginx access logs are kept in the `nginx-logs` named volume.
- **Change-aware rebuilds:** the Flask image is rebuilt only when a file in `app/` changes, so a second `terraform plan` reports no changes.

## Prerequisites
Terraform ≥ 1.5 and Docker must be running.
```bash
terraform version
docker version
docker ps
```

## Deploy
```bash
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply -auto-approve
```

## Test
```bash
docker ps
docker network inspect secure-app-net
curl http://localhost:8080/health
./test.sh; echo "exit code: $?"
terraform plan        # expect: No changes
```

## Destroy
```bash
terraform destroy -auto-approve
```
