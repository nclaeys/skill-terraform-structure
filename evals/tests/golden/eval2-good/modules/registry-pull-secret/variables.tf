variable "context" {
  description = "Shared naming and tagging context"
  type = object({
    name_prefix = string
    env         = string
    tags        = list(string)
  })
}

variable "namespaces" {
  description = "Namespaces that get the registry-pull imagePullSecret; they must already exist"
  type        = list(string)
}

variable "secret_name" {
  description = "Secret Manager secret holding the .dockerconfigjson (platform output registry_pull_secret_name)"
  type        = string
}
