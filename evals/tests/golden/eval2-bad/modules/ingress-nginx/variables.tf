variable "chart_version" {
  description = "ingress-nginx Helm chart version"
  type        = string
}

variable "replicas" {
  description = "Number of controller replicas"
  type        = number
  default     = 1
}
