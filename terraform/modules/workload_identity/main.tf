variable "name" { type = string }
variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "oidc_issuer_url" { type = string }
variable "service_account_name" { type = string }
variable "service_account_namespace" { type = string }
variable "key_vault_name" { type = string }
variable "tenant_id" { type = string }
variable "kv_admin_object_id" {
  type        = string
  description = "Identity allowed to manage secrets (the deployer), for seeding."
}
variable "tags" {
  type    = map(string)
  default = {}
}

# The workload's identity. The pod assumes this via a projected token; no client
# secret is ever created or stored.
resource "azurerm_user_assigned_identity" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags
}

# Federate that identity to a specific Kubernetes service account. The subject
# MUST match "system:serviceaccount:<namespace>:<sa>" that Helm creates.
resource "azurerm_federated_identity_credential" "this" {
  name                = "${var.name}-fed"
  resource_group_name = var.resource_group_name
  parent_id           = azurerm_user_assigned_identity.this.id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = var.oidc_issuer_url
  subject             = "system:serviceaccount:${var.service_account_namespace}:${var.service_account_name}"
}

# Key Vault the workload reads secrets from, via the CSI driver + this identity.
resource "azurerm_key_vault" "this" {
  name                       = var.key_vault_name
  resource_group_name        = var.resource_group_name
  location                   = var.location
  tenant_id                  = var.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true # RBAC, not access policies
  purge_protection_enabled   = true
  tags                       = var.tags
}

# The workload identity may read secrets...
resource "azurerm_role_assignment" "workload_kv_reader" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.this.principal_id
}

# ...and the deployer may manage them (to seed the sample secret out-of-band).
resource "azurerm_role_assignment" "deployer_kv_officer" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = var.kv_admin_object_id
}

output "client_id" {
  value = azurerm_user_assigned_identity.this.client_id
}

output "principal_id" {
  value = azurerm_user_assigned_identity.this.principal_id
}

output "key_vault_name" {
  value = azurerm_key_vault.this.name
}
