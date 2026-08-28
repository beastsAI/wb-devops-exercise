variable "subscription_id" {
  type        = string
  description = "Target Azure subscription ID."
}

variable "environment" {
  type        = string
  description = "Deployment stage. Drives naming and per-env sizing."
  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "location" {
  type        = string
  description = "Azure region."
  default     = "eastus2"
}

variable "prefix" {
  type        = string
  description = "Short naming prefix shared by all resources."
  default     = "wb"
}

# ---- AKS -------------------------------------------------------------------

variable "kubernetes_version" {
  type        = string
  description = "AKS control-plane version. Pin it; don't float."
  default     = "1.30"
}

variable "system_node_count" {
  type        = number
  description = "Node count for the system node pool."
  default     = 2
}

variable "system_node_vm_size" {
  type    = string
  default = "Standard_D2s_v5"
}

variable "enable_auto_scaling" {
  type    = bool
  default = true
}

variable "system_node_min_count" {
  type    = number
  default = 2
}

variable "system_node_max_count" {
  type    = number
  default = 4
}

# ---- ACR -------------------------------------------------------------------

variable "acr_sku" {
  type    = string
  default = "Standard"
}

# ---- Workload identity binding --------------------------------------------

variable "workload_namespace" {
  type        = string
  description = "Kubernetes namespace the app's service account lives in."
}

variable "workload_service_account" {
  type        = string
  description = "Kubernetes service account name the workload identity is federated to."
  default     = "app"
}

variable "tags" {
  type    = map(string)
  default = {}
}
