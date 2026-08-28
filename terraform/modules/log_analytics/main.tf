variable "name" { type = string }
variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "retention_in_days" {
  type    = number
  default = 30
}
variable "tags" {
  type    = map(string)
  default = {}
}

# Backs Container Insights for the cluster. AKS's oms_agent (wired in the aks
# module) streams node/pod metrics and logs here.
resource "azurerm_log_analytics_workspace" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = var.retention_in_days
  tags                = var.tags
}

output "workspace_id" {
  value = azurerm_log_analytics_workspace.this.id
}
