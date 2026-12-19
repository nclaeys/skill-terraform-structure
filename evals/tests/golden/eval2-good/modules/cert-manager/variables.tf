variable "context" {
  description = "Shared naming and tagging context"
  type = object({
    name_prefix = string
    env         = string
    tags        = list(string)
  })
}

variable "chart_version" {
  description = "Version of the cert-manager Helm chart, e.g. v1.22.0"
  type        = string
}

variable "replicas" {
  description = "Number of cert-manager controller replicas"
  type        = number
}
