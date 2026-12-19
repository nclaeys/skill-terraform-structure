terraform {
  required_providers {
    databricks = {
      source                = "databricks/databricks"
      version               = "~> 1.70"
      configuration_aliases = [databricks.account]
    }
  }
}
