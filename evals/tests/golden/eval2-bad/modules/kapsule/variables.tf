variable "context" {
  description = "Shared naming and tagging context"
  type = object({
    name_prefix = string
    env         = string
    tags        = list(string)
  })
}

variable "private_network_id" {
  description = "Private network the cluster attaches to"
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes minor version (x.y); patches come from auto-upgrade"
  type        = string
}

variable "node_type" {
  description = "Instance type of the default pool"
  type        = string
}

variable "min_size" {
  description = "Minimum number of nodes in the default pool"
  type        = number
}

variable "max_size" {
  description = "Maximum number of nodes in the default pool"
  type        = number
}
