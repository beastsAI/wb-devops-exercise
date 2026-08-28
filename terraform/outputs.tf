# These outputs are the contract with the delivery pipeline. The apply stage
# reads them and passes them to Helm (image registry, the SA's client id to
# annotate, the Key Vault to mount), so nothing environment-specific is
# hard-coded in the chart.

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "aks_name" {
  value = module.aks.name
}

output "acr_login_server" {
  value = module.acr.login_server
}

output "oidc_issuer_url" {
  value = module.aks.oidc_issuer_url
}

output "workload_identity_client_id" {
  description = "Annotate the app's ServiceAccount with this for workload identity."
  value       = module.workload_identity.client_id
}

output "key_vault_name" {
  value = module.workload_identity.key_vault_name
}

output "workload_namespace" {
  value = var.workload_namespace
}
