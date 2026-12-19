variable "context" {
  description = "Shared naming and tagging context"
  type = object({
    name_prefix = string
    env         = string
    tags        = list(string)
  })
}
