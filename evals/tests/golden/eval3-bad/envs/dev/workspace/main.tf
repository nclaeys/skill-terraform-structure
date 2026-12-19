# dev workspace: Unity Catalog and SQL inside the dev Databricks workspace.

locals {
  environment           = "dev"
  databricks_account_id = "00000000-0000-0000-0000-000000000000" # TODO: Databricks account ID

  platform = data.terraform_remote_state.platform.outputs
  account  = data.terraform_remote_state.account.outputs
}

module "unity_catalog" {
  source = "../../../modules/unity_catalog"
  providers = {
    databricks         = databricks
    databricks.account = databricks.account
  }

  environment         = local.environment
  metastore_id        = local.account.metastore_id
  workspace_id        = local.platform.workspace_id
  access_connector_id = local.platform.access_connector_id
  layer_urls          = local.platform.lake_layer_urls
  catalog_owner_group = "databricks-platform-admins"

  data_engineers_group_id            = local.account.data_engineers_group.id
  data_engineers_group_name          = local.account.data_engineers_group.display_name
  data_engineers_catalog_privileges  = ["USE_CATALOG", "USE_SCHEMA", "SELECT", "MODIFY", "CREATE_SCHEMA", "CREATE_TABLE", "CREATE_VOLUME", "READ_VOLUME", "WRITE_VOLUME", "CREATE_FUNCTION", "EXECUTE"]
  data_engineers_location_privileges = ["READ_FILES", "WRITE_FILES"]

  warehouse = {
    cluster_size     = "2X-Small"
    max_num_clusters = 1
    auto_stop_mins   = 10
  }
}
