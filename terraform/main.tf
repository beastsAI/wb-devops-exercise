##############################################################################
# Root configuration
#
# One root, driven by env/<env>.tfvars + env/<env>.backend.hcl, so the same code
# and the same pipeline reach both dev and prod. Grouped into small modules by
# concern: registry, observability, cluster, and the workload's identity/secrets.
##############################################################################

resource "azurerm_resource_group" "main" {
  name     = "${local.name}-rg"
  location = var.location
  tags     = local.common_tags
}

module "log_analytics" {
  source = "./modules/log_analytics"

  name                = "${local.name}-law"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

module "acr" {
  source = "./modules/acr"

  name                = local.acr_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.acr_sku
  tags                = local.common_tags
}

module "aks" {
  source = "./modules/aks"

  name                = "${local.name}-aks"
  dns_prefix          = local.name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  kubernetes_version         = var.kubernetes_version
  node_count                 = var.system_node_count
  node_vm_size               = var.system_node_vm_size
  enable_auto_scaling        = var.enable_auto_scaling
  min_count                  = var.system_node_min_count
  max_count                  = var.system_node_max_count
  log_analytics_workspace_id = module.log_analytics.workspace_id
  tenant_id                  = data.azurerm_client_config.current.tenant_id

  tags = local.common_tags
}

# Let the cluster's kubelet identity pull images from ACR — no imagePullSecret,
# no registry password stored anywhere.
resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                            = module.acr.id
  role_definition_name             = "AcrPull"
  principal_id                     = module.aks.kubelet_identity_object_id
  skip_service_principal_aad_check = true
}

# The workload's own identity: a user-assigned MI federated to the app's K8s
# service account via the cluster's OIDC issuer, plus a Key Vault it can read
# with that identity. This is how the pod reaches Azure with no stored secret.
module "workload_identity" {
  source = "./modules/workload_identity"

  name                = "${local.name}-workload-id"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  oidc_issuer_url           = module.aks.oidc_issuer_url
  service_account_name      = var.workload_service_account
  service_account_namespace = var.workload_namespace

  key_vault_name     = local.key_vault_name
  tenant_id          = data.azurerm_client_config.current.tenant_id
  kv_admin_object_id = data.azurerm_client_config.current.object_id

  tags = local.common_tags
}

data "azurerm_client_config" "current" {}
