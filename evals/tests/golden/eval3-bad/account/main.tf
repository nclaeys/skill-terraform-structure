# Account-level Unity Catalog objects shared by dev, test and prd.
#
# Databricks allows one metastore per region per account. All three environments
# share it; environments are separated by catalog name (dev_bronze, prd_gold, ...)
# and by binding each catalog to its own workspace only.
#
# New Azure Databricks accounts often already have an auto-created metastore in the
# region. If so, import it instead of creating a second one:
#   terraform import databricks_metastore.this <metastore-id>

resource "databricks_metastore" "this" {
  name          = "metastore-${var.region}"
  region        = var.region
  owner         = var.metastore_admin_group
  force_destroy = false
  # No storage_root: every catalog gets its own managed location in its own
  # environment's lake, so no data ever lands in a shared metastore bucket.
}

# The data engineers' Entra group must exist in the Databricks account, either
# through automatic identity management or SCIM provisioning. We only look it up.
data "databricks_group" "data_engineers" {
  display_name = var.data_engineers_group
}
