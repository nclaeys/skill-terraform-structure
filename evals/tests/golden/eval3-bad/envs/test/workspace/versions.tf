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
    key                  = "test/workspace.tfstate"
    use_azuread_auth     = true
  }
}

data "terraform_remote_state" "platform" {
  backend = "azurerm"
  config = {
    resource_group_name  = "rg-dataplatform-tfstate"
    storage_account_name = "stdataplatformtfstate"
    container_name       = "tfstate"
    key                  = "test/platform.tfstate"
    use_azuread_auth     = true
  }
}

data "terraform_remote_state" "account" {
  backend = "azurerm"
  config = {
    resource_group_name  = "rg-dataplatform-tfstate"
    storage_account_name = "stdataplatformtfstate"
    container_name       = "tfstate"
    key                  = "account.tfstate"
    use_azuread_auth     = true
  }
}

# Workspace-level provider, pointed at the workspace the platform layer created.
provider "databricks" {
  host                        = data.terraform_remote_state.platform.outputs.workspace_url
  azure_workspace_resource_id = data.terraform_remote_state.platform.outputs.workspace_resource_id
}

provider "databricks" {
  alias      = "account"
  host       = "https://accounts.azuredatabricks.net"
  account_id = local.databricks_account_id
}
