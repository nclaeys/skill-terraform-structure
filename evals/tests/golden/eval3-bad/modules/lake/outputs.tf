output "id" {
  value = azurerm_storage_account.lake.id
}

output "name" {
  value = azurerm_storage_account.lake.name
}

output "dfs_endpoint" {
  value = azurerm_storage_account.lake.primary_dfs_endpoint
}

output "layer_urls" {
  description = "abfss:// URL per layer, for Unity Catalog external locations."
  value = {
    for layer, c in azurerm_storage_container.layer :
    layer => "abfss://${c.name}@${azurerm_storage_account.lake.name}.dfs.core.windows.net/"
  }
}
