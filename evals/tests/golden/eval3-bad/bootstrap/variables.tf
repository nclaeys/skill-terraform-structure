variable "subscription_id" {
  description = "Subscription that holds the Terraform state."
  type        = string
}

variable "prefix" {
  description = "Short, lowercase prefix for resource names (letters and digits only)."
  type        = string
  default     = "dataplatform"
}

variable "location" {
  type    = string
  default = "westeurope"
}

variable "tags" {
  type = map(string)
  default = {
    managed_by = "terraform"
    layer      = "bootstrap"
  }
}
