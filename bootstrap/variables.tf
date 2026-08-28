variable "subscription_id" {
  type        = string
  description = "Azure subscription the state backend is created in."
}

variable "prefix" {
  type        = string
  description = "Short prefix for naming (e.g. \"wb\")."
  default     = "wb"
}

variable "suffix" {
  type        = string
  description = "Uniqueness suffix for the globally-unique storage account name."
}

variable "location" {
  type        = string
  description = "Azure region for the state resource group and storage account."
  default     = "eastus2"
}

variable "environments" {
  type        = list(string)
  description = "One state container is created per environment."
  default     = ["dev", "prod"]
}

variable "state_writer_object_id" {
  type        = string
  description = <<-EOT
    Entra object ID of the principal that runs Terraform (your user for the
    first local bootstrap, and the pipeline's workload-identity service
    principal thereafter). Granted Storage Blob Data Owner on the account
    because shared access keys are disabled.
  EOT
}

variable "tags" {
  type    = map(string)
  default = {
    workload  = "terraform-state"
    managedBy = "terraform"
  }
}
