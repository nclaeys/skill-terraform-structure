variable "context" {
  description = "Shared naming and tagging context"
  type = object({
    name_prefix = string
    env         = string
    tags        = list(string)
  })
}

variable "node_type" {
  description = "RDB node type"
  type        = string
}

variable "private_network_id" {
  description = "Private network to attach to"
  type        = string
}
