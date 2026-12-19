# Unity Catalog wiring for one environment's workspace.
# Default provider: the workspace. databricks.account: the account console.

locals {
  catalogs = { for layer in var.layers : layer => "${var.environment}_${layer}" }
}

# --- Account level -----------------------------------------------------------

resource "databricks_metastore_assignment" "this" {
  provider     = databricks.account
  metastore_id = var.metastore_id
  workspace_id = var.workspace_id
}

# Give the data engineers' group access to this workspace.
resource "databricks_mws_permission_assignment" "data_engineers" {
  provider     = databricks.account
  workspace_id = var.workspace_id
  principal_id = var.data_engineers_group_id
  permissions  = ["USER"]
}

# --- Storage -----------------------------------------------------------------

resource "databricks_storage_credential" "lake" {
  name    = "${var.environment}-lake"
  comment = "Access connector for the ${var.environment} lake. Managed by Terraform."

  azure_managed_identity {
    access_connector_id = var.access_connector_id
  }

  isolation_mode = "ISOLATION_MODE_ISOLATED"

  depends_on = [databricks_metastore_assignment.this]
}

resource "databricks_external_location" "layer" {
  for_each = var.layer_urls

  name            = "${var.environment}-${each.key}"
  url             = each.value
  credential_name = databricks_storage_credential.lake.name
  isolation_mode  = "ISOLATION_MODE_ISOLATED"
  comment         = "${each.key} layer of the ${var.environment} lake. Managed by Terraform."
}

# --- Catalogs: one per layer, bound to this workspace only ------------------

resource "databricks_catalog" "layer" {
  for_each = local.catalogs

  name           = each.value
  storage_root   = databricks_external_location.layer[each.key].url
  isolation_mode = "ISOLATED"
  owner          = var.catalog_owner_group
  comment        = "${each.key} layer, ${var.environment}. Managed by Terraform."

  properties = {
    environment = var.environment
    layer       = each.key
  }
}

resource "databricks_workspace_binding" "catalog" {
  for_each = databricks_catalog.layer

  securable_name = each.value.name
  securable_type = "catalog"
  workspace_id   = var.workspace_id
  binding_type   = "BINDING_TYPE_READ_WRITE"
}

# --- Grants for the data engineers ------------------------------------------
# databricks_grant is additive per principal: it does not wipe grants others made.

resource "databricks_grant" "catalog_data_engineers" {
  for_each = databricks_catalog.layer

  catalog    = each.value.name
  principal  = var.data_engineers_group_name
  privileges = var.data_engineers_catalog_privileges
}

resource "databricks_grant" "external_location_data_engineers" {
  for_each = length(var.data_engineers_location_privileges) > 0 ? databricks_external_location.layer : {}

  external_location = each.value.name
  principal         = var.data_engineers_group_name
  privileges        = var.data_engineers_location_privileges
}

# --- SQL warehouse ------------------------------------------------------------

resource "databricks_sql_endpoint" "this" {
  name                      = "${var.environment}-warehouse"
  cluster_size              = var.warehouse.cluster_size
  min_num_clusters          = 1
  max_num_clusters          = var.warehouse.max_num_clusters
  auto_stop_mins            = var.warehouse.auto_stop_mins
  enable_serverless_compute = true
  warehouse_type            = "PRO"

  tags {
    custom_tags {
      key   = "environment"
      value = var.environment
    }
  }

  depends_on = [databricks_metastore_assignment.this]
}

resource "databricks_permissions" "warehouse" {
  sql_endpoint_id = databricks_sql_endpoint.this.id

  access_control {
    group_name       = var.data_engineers_group_name
    permission_level = "CAN_USE"
  }

  depends_on = [databricks_mws_permission_assignment.data_engineers]
}
