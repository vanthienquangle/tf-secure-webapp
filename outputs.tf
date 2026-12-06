output "app_url" {
  description = "Public entry point (Nginx)."
  value       = "http://localhost:${var.host_port}"
}

output "network_name" {
  value = docker_network.app_net.name
}

output "containers" {
  value = [docker_container.nginx.name, docker_container.flask.name]
}

output "log_volume" {
  value = docker_volume.nginx_logs.name
}
