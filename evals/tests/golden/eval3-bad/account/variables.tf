variable "databricks_account_id" {
  description = "Azure Databricks account ID (accounts.azuredatabricks.net)."
  type        = string
}

variable "region" {
  description = "Azure region of the metastore; must match the workspaces' region."
  type        = string
  default     = "westeurope"
}

variable "metastore_admin_group" {
  description = "Account group that owns the metastore (a group, never a person)."
  type        = string
  default     = "databricks-metastore-admins"
}

variable "data_engineers_group" {
  description = "Display name of the data engineers' Entra group, as synced to the Databricks account."
  type        = string
  default     = "sg-data-engineers"
}
