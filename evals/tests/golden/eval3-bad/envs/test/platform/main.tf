# test platform: Azure resources only (azurerm, azuread).
# Everything inside the Databricks workspace lives in ../workspace, in its own state,
# because the databricks provider needs this layer's workspace URL to exist first.

locals {
  environment     = "test"
  subscription_id = "00000000-0000-0000-0000-00000000000e" # TODO: the test subscription
  location        = "westeurope"
  name            = "dataplatform-test"
  name_compact    = "dataplatformtest" # for storage account and Key Vault names

  tags = {
    environment = local.environment
    managed_by  = "terraform"
    system      = "data-platform"
  }
}

data "azurerm_client_config" "current" {}

data "azuread_group" "data_engineers" {
  display_name     = "sg-data-engineers"
  security_enabled = true
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${local.name}"
  location = local.location
  tags     = local.tags
}

module "databricks_workspace" {
  source = "../../../modules/databricks_workspace"

  name                = "dbw-${local.name}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

module "lake" {
  source = "../../../modules/lake"

  name                       = "st${local.name_compact}lake"
  resource_group_name        = azurerm_resource_group.this.name
  location                   = azurerm_resource_group.this.location
  replication_type           = "ZRS"
  unity_catalog_principal_id = module.databricks_workspace.access_connector_principal_id

  group_roles = {
    (data.azuread_group.data_engineers.object_id) = "Storage Blob Data Contributor"
  }

  tags = local.tags
}

module "key_vault" {
  source = "../../../modules/key_vault"

  name                     = "kv-${local.name_compact}"
  resource_group_name      = azurerm_resource_group.this.name
  location                 = azurerm_resource_group.this.location
  tenant_id                = data.azurerm_client_config.current.tenant_id
  purge_protection_enabled = false

  role_assignments = {
    (data.azurerm_client_config.current.object_id) = "Key Vault Administrator"
    (data.azuread_group.data_engineers.object_id)  = "Key Vault Secrets User"
  }

  tags = local.tags
}
