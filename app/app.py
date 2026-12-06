"""Small Flask service that sits behind an Nginx reverse proxy.

Only Nginx is published to the host; this app listens on port 5000
inside the private Docker network and is reached by container name.
"""

import os
import socket
from datetime import datetime, timezone

from flask import Flask, jsonify, request

app = Flask(__name__)


@app.get("/")
def index():
    return jsonify(
        message="Hello from Flask behind Nginx",
        served_by=socket.gethostname(),
        # Set by Nginx; proves the request actually came through the proxy.
        via_proxy=request.headers.get("X-Forwarded-Proto") is not None,
        client_ip=request.headers.get("X-Real-IP", request.remote_addr),
        time_utc=datetime.now(timezone.utc).isoformat(timespec="seconds"),
    )


@app.get("/health")
def health():
    return jsonify(status="ok", service="flask", env=os.getenv("APP_ENV", "dev"))


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
