# Premium SKU is required for Unity Catalog.
resource "azurerm_databricks_workspace" "this" {
  name                          = var.name
  resource_group_name           = var.resource_group_name
  location                      = var.location
  sku                           = "premium"
  managed_resource_group_name   = "${var.resource_group_name}-dbw-managed"
  public_network_access_enabled = true

  custom_parameters {
    no_public_ip = true # secure cluster connectivity
  }

  tags = var.tags
}

# Identity Unity Catalog uses to read and write the lake (storage credential).
resource "azurerm_databricks_access_connector" "this" {
  name                = "${var.name}-ac"
  resource_group_name = var.resource_group_name
  location            = var.location

  identity {
    type = "SystemAssigned"
  }

  tags = var.tags
}
