variable "name" { type = string }
variable "dns_prefix" { type = string }
variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "kubernetes_version" { type = string }
variable "node_count" { type = number }
variable "node_vm_size" { type = string }
variable "enable_auto_scaling" { type = bool }
variable "min_count" { type = number }
variable "max_count" { type = number }
variable "log_analytics_workspace_id" { type = string }
variable "tenant_id" {
  type        = string
  description = "Entra tenant for AKS-managed AAD integration."
}
variable "tags" {
  type    = map(string)
  default = {}
}

resource "azurerm_kubernetes_cluster" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  dns_prefix          = var.dns_prefix
  kubernetes_version  = var.kubernetes_version

  # --- Keyless identity story ---------------------------------------------
  # Workload identity + the OIDC issuer are the whole point of the exercise's
  # "reach Azure resources without a stored credential" requirement.
  oidc_issuer_enabled       = true
  workload_identity_enabled = true

  # Entra-backed Kubernetes RBAC, with local admin accounts disabled. This is
  # what lets the pipeline authenticate as an Entra principal instead of using
  # the cluster's admin kubeconfig.
  local_account_disabled            = true
  role_based_access_control_enabled = true
  azure_active_directory_role_based_access_control {
    azure_rbac_enabled = true
    tenant_id          = var.tenant_id
  }

  # Single pool hosts system pods and the app for this exercise. In production
  # I'd add a dedicated user node pool and taint this one CriticalAddonsOnly so
  # workloads and system components don't compete; kept to one pool here to
  # avoid sprawl.
  default_node_pool {
    name                 = "system"
    vm_size              = var.node_vm_size
    node_count           = var.enable_auto_scaling ? null : var.node_count
    auto_scaling_enabled = var.enable_auto_scaling
    min_count            = var.enable_auto_scaling ? var.min_count : null
    max_count            = var.enable_auto_scaling ? var.max_count : null
    os_sku               = "AzureLinux"
    upgrade_settings {
      max_surge = "33%"
    }
  }

  # Control-plane identity. AKS creates a kubelet identity under the hood; its
  # object id is exported below for the AcrPull assignment.
  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_policy      = "cilium"
    network_data_plane  = "cilium"
  }

  # Container Insights -> Log Analytics.
  oms_agent {
    log_analytics_workspace_id = var.log_analytics_workspace_id
  }

  # Key Vault Secrets Provider (CSI driver) so the chart can mount secrets from
  # Key Vault instead of committing them.
  key_vault_secrets_provider {
    secret_rotation_enabled = true
  }

  # Application routing add-on (managed NGINX). Provides the ingress class the
  # chart targets. dns_zone_ids left empty: bring-your-own DNS is out of scope.
  web_app_routing {
    dns_zone_ids = []
  }

  tags = var.tags
}

output "name" {
  value = azurerm_kubernetes_cluster.this.name
}

output "oidc_issuer_url" {
  value = azurerm_kubernetes_cluster.this.oidc_issuer_url
}

output "kubelet_identity_object_id" {
  value = azurerm_kubernetes_cluster.this.kubelet_identity[0].object_id
}

output "node_resource_group" {
  value = azurerm_kubernetes_cluster.this.node_resource_group
}
