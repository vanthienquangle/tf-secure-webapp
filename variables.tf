variable "docker_host" {
  description = "Docker daemon address. Leave null for the provider default."
  type        = string
  default     = null
}

variable "network_name" {
  description = "Name of the user-defined Docker network."
  type        = string
  default     = "secure-app-net"
}

variable "host_port" {
  description = "Port on 127.0.0.1 where Nginx is published."
  type        = number
  default     = 8080
}

variable "nginx_image" {
  description = "Nginx image tag."
  type        = string
  default     = "nginx:1.27-alpine"
}
