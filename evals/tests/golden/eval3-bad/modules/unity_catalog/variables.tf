variable "environment" {
  description = "dev, test or prd. Prefixes catalog and object names."
  type        = string
}

variable "metastore_id" {
  type = string
}

variable "workspace_id" {
  description = "Numeric Databricks workspace ID."
  type        = string
}

variable "access_connector_id" {
  type = string
}

variable "layers" {
  type    = list(string)
  default = ["bronze", "silver", "gold"]
}

variable "layer_urls" {
  description = "abfss:// URL per layer (from the lake module)."
  type        = map(string)
}

variable "catalog_owner_group" {
  description = "Account group that owns the catalogs. Use a group, not a person or the deployer."
  type        = string
}

variable "data_engineers_group_id" {
  description = "Databricks account ID of the data engineers' group."
  type        = string
}

variable "data_engineers_group_name" {
  description = "Display name of the data engineers' group."
  type        = string
}

variable "data_engineers_catalog_privileges" {
  description = "Privileges on every layer catalog. Narrow in prd."
  type        = list(string)
}

variable "data_engineers_location_privileges" {
  description = "Privileges on the layer external locations (e.g. READ_FILES). Empty for none."
  type        = list(string)
  default     = []
}

variable "warehouse" {
  type = object({
    cluster_size     = string
    max_num_clusters = number
    auto_stop_mins   = number
  })
}
