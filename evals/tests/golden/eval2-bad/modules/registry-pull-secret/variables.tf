variable "server" {
  description = "Registry host, e.g. rg.fr-par.scw.cloud"
  type        = string
}

variable "secret_key" {
  description = "Scaleway secret key with ContainerRegistryReadOnly"
  type        = string
  sensitive   = true
}

variable "namespaces" {
  description = "Namespaces that get the pull secret"
  type        = list(string)
}

variable "secret_name" {
  description = "Name of the pull secret"
  type        = string
  default     = "scw-registry"
}
