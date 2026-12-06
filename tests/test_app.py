"""Unit tests for the Flask app (no Docker needed).

Run: pip install flask pytest && pytest -q
"""

import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "app"))

from app import app  # noqa: E402


def client():
    app.config.update(TESTING=True)
    return app.test_client()


def test_health():
    r = client().get("/health")
    assert r.status_code == 200
    assert r.get_json()["status"] == "ok"


def test_index_direct_is_not_via_proxy():
    r = client().get("/")
    assert r.status_code == 200
    assert r.get_json()["via_proxy"] is False


def test_index_with_proxy_headers():
    r = client().get("/", headers={"X-Forwarded-Proto": "http", "X-Real-IP": "10.0.0.5"})
    data = r.get_json()
    assert data["via_proxy"] is True
    assert data["client_ip"] == "10.0.0.5"
