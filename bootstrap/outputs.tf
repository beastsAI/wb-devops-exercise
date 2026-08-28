output "resource_group_name" {
  value       = azurerm_resource_group.state.name
  description = "Feeds resource_group_name in the env *.backend.hcl files."
}

output "storage_account_name" {
  value       = azurerm_storage_account.state.name
  description = "Feeds storage_account_name in the env *.backend.hcl files."
}

output "container_names" {
  value       = { for k, c in azurerm_storage_container.state : k => c.name }
  description = "Feeds container_name in the env *.backend.hcl files."
}
