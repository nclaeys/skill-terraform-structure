variable "context" {
  description = "Shared naming and tagging context"
  type = object({
    name_prefix = string
    env         = string
    tags        = list(string)
  })
}

variable "kubernetes_version" {
  description = "Kubernetes minor version, e.g. \"1.34\" (patches come from auto_upgrade)"
  type        = string
}

variable "node_type" {
  description = "Instance type of the default pool, e.g. DEV1-M or PRO2-S"
  type        = string
}

variable "pool_max_size" {
  description = "Maximum number of nodes in the default pool"
  type        = number
}

variable "pool_min_size" {
  description = "Minimum (and initial) number of nodes in the default pool"
  type        = number

  validation {
    condition     = var.pool_min_size >= 1
    error_message = "The default pool needs at least one node."
  }
}

variable "private_network_id" {
  description = "Private network the cluster is attached to"
  type        = string
}

variable "project_id" {
  description = "Scaleway project that holds the registry; scope of the pull policy"
  type        = string
}

variable "registry_endpoint" {
  description = "Endpoint of the registry namespace the nodes pull from, e.g. rg.fr-par.scw.cloud/acme-dev"
  type        = string
}
