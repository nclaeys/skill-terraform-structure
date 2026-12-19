output "metastore_id" {
  value = databricks_metastore.this.id
}

output "data_engineers_group" {
  value = {
    id           = data.databricks_group.data_engineers.id
    display_name = data.databricks_group.data_engineers.display_name
  }
}
