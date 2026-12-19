output "catalogs" {
  value = { for layer, c in databricks_catalog.layer : layer => c.name }
}

output "warehouse_id" {
  value = databricks_sql_endpoint.this.id
}

output "warehouse_jdbc_url" {
  value = databricks_sql_endpoint.this.jdbc_url
}
