variable "context" {
  description = "Shared naming and tagging context"
  type = object({
    name_prefix = string
    env         = string
    tags        = list(string)
  })
}

variable "project_id" {
  description = "Project that holds the namespace; the pull key is scoped to it"
  type        = string
}
