variable "name" {
  description = "Storage account name (3-24 lowercase letters and digits, globally unique)."
  type        = string
}

variable "resource_group_name" {
  type = string
}

variable "location" {
  type = string
}

variable "layers" {
  description = "Medallion layers; one container each."
  type        = list(string)
  default     = ["bronze", "silver", "gold"]
}

variable "replication_type" {
  type    = string
  default = "ZRS"
}

variable "soft_delete_days" {
  type    = number
  default = 7
}

variable "public_network_access_enabled" {
  description = "Set false once private endpoints are in place."
  type        = bool
  default     = true
}

variable "unity_catalog_principal_id" {
  description = "Principal ID of the Databricks access connector's managed identity."
  type        = string
}

variable "group_roles" {
  description = "Map of Entra group object ID to storage role name."
  type        = map(string)
  default     = {}
}

variable "tags" {
  type    = map(string)
  default = {}
}
