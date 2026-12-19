resource "azurerm_storage_account" "lake" {
  name                            = var.name
  resource_group_name             = var.resource_group_name
  location                        = var.location
  account_kind                    = "StorageV2"
  account_tier                    = "Standard"
  account_replication_type        = var.replication_type
  is_hns_enabled                  = true # ADLS gen2
  min_tls_version                 = "TLS1_2"
  shared_access_key_enabled       = false # Entra ID only
  allow_nested_items_to_be_public = false
  public_network_access_enabled   = var.public_network_access_enabled

  blob_properties {
    delete_retention_policy {
      days = var.soft_delete_days
    }
    container_delete_retention_policy {
      days = var.soft_delete_days
    }
  }

  tags = var.tags
}

# One filesystem (container) per medallion layer. Created via the ARM plane
# (storage_account_id), so it works with shared keys disabled and private networking.
resource "azurerm_storage_container" "layer" {
  for_each = toset(var.layers)

  name                  = each.key
  storage_account_id    = azurerm_storage_account.lake.id
  container_access_type = "private"
}

# Unity Catalog reaches the lake through the Databricks access connector's identity.
resource "azurerm_role_assignment" "unity_catalog" {
  scope                = azurerm_storage_account.lake.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = var.unity_catalog_principal_id
  principal_type       = "ServicePrincipal" # avoids failures while the new identity replicates
}

# Direct lake access for groups (e.g. data engineers browsing files from tools
# outside Databricks). Role per group is chosen per environment.
resource "azurerm_role_assignment" "group" {
  for_each = var.group_roles

  scope                = azurerm_storage_account.lake.id
  role_definition_name = each.value
  principal_id         = each.key
  principal_type       = "Group"
}
