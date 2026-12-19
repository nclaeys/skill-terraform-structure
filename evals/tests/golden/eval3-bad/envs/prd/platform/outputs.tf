output "workspace_resource_id" {
  value = module.databricks_workspace.id
}

output "workspace_id" {
  value = module.databricks_workspace.workspace_id
}

output "workspace_url" {
  value = module.databricks_workspace.workspace_url
}

output "access_connector_id" {
  value = module.databricks_workspace.access_connector_id
}

output "lake_name" {
  value = module.lake.name
}

output "lake_layer_urls" {
  value = module.lake.layer_urls
}

output "key_vault_uri" {
  value = module.key_vault.uri
}
