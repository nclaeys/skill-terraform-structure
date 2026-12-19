terraform {
  required_version = ">= 1.9"
  required_providers {
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.70"
    }
  }

  backend "azurerm" {
    resource_group_name  = "rg-dataplatform-tfstate"
    storage_account_name = "stdataplatformtfstate"
    container_name       = "tfstate"
    key                  = "account.tfstate"
    use_azuread_auth     = true
  }
}

# Account-level provider. Authenticates with the Azure CLI / service principal
# of the caller, who must be a Databricks account admin.
provider "databricks" {
  host       = "https://accounts.azuredatabricks.net"
  account_id = var.databricks_account_id
}
