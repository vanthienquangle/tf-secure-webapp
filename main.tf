locals {
  app_dir = "${path.module}/app"

  # Rebuild the Flask image only when a file in app/ changes,
  # so a second `terraform plan` reports no changes.
  app_hash = sha1(join("", [
    for f in sort(fileset(local.app_dir, "**")) : filesha1("${local.app_dir}/${f}")
  ]))
}

# ---------- Network ----------
resource "docker_network" "app_net" {
  name   = var.network_name
  driver = "bridge"
}

# ---------- Storage ----------
# Named volume that keeps Nginx access/error logs.
resource "docker_volume" "nginx_logs" {
  name = "nginx-logs"
}

# ---------- Images ----------
resource "docker_image" "flask" {
  name = "secure-flask-app:latest"

  build {
    context = local.app_dir
  }

  triggers = {
    app_hash = local.app_hash
  }

  keep_locally = false
}

resource "docker_image" "nginx" {
  name         = var.nginx_image
  keep_locally = true
}

# ---------- Container 1: Flask (private) ----------
resource "docker_container" "flask" {
  name  = "flask-app"
  image = docker_image.flask.image_id

  env = ["APP_ENV=lab"]

  # No `ports` block: Flask is NOT reachable from the host,
  # only from containers on app_net.
  networks_advanced {
    name = docker_network.app_net.name
  }

  restart = "unless-stopped"
}

# ---------- Container 2: Nginx reverse proxy (public) ----------
resource "docker_container" "nginx" {
  name  = "nginx-proxy"
  image = docker_image.nginx.image_id

  # Only Nginx is published, and only on localhost.
  ports {
    internal = 80
    external = var.host_port
    ip       = "127.0.0.1"
  }

  # Bind mount: custom Nginx configuration (read-only).
  volumes {
    host_path      = abspath("${path.module}/nginx/nginx.conf")
    container_path = "/etc/nginx/nginx.conf"
    read_only      = true
  }

  # Named volume: persistent access/error logs.
  volumes {
    volume_name    = docker_volume.nginx_logs.name
    container_path = "/var/log/nginx"
  }

  networks_advanced {
    name = docker_network.app_net.name
  }

  restart = "unless-stopped"

  # Nginx resolves `flask-app` at startup, so Flask must exist first.
  depends_on = [docker_container.flask]
}
