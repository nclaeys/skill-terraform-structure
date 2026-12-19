variable "context" {
  description = "Shared naming and tagging context"
  type = object({
    name_prefix = string
    env         = string
    tags        = list(string)
  })
}

variable "chart_version" {
  description = "Version of the ingress-nginx Helm chart"
  type        = string
}

variable "load_balancer_type" {
  description = "Scaleway Load Balancer type in front of the controller, e.g. LB-S"
  type        = string
}

variable "replicas" {
  description = "Number of controller replicas"
  type        = number
}
