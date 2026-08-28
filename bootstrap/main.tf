##############################################################################
# Remote state backend bootstrap
#
# This is a small, self-contained configuration whose only job is to create the
# storage that every OTHER Terraform state file lives in. It runs ONCE, with
# local state, and is committed so the backend is reproducible rather than
# clicked together in the portal.
#
# One storage account holds both environments, separated by container:
#   - tfstate-dev   -> terraform/env/dev.backend.hcl
#   - tfstate-prod  -> terraform/env/prod.backend.hcl
# Separate containers keep the two state files (and their locks) fully isolated.
##############################################################################

locals {
  # Storage account names are globally unique, 3-24 chars, lowercase alphanumeric.
  storage_account_name = lower(replace("${var.prefix}tfstate${var.suffix}", "-", ""))
}

resource "azurerm_resource_group" "state" {
  name     = "${var.prefix}-tfstate-rg"
  location = var.location
  tags     = var.tags
}

resource "azurerm_storage_account" "state" {
  name                     = local.storage_account_name
  resource_group_name      = azurerm_resource_group.state.name
  location                 = azurerm_resource_group.state.location
  account_tier             = "Standard"
  account_replication_type = "GRS"
  min_tls_version          = "TLS1_2"

  # No credentials in code: apply/plan authenticate with Entra ID, not keys.
  shared_access_key_enabled       = false
  allow_nested_items_to_be_public = false

  blob_properties {
    versioning_enabled = true
    delete_retention_policy {
      days = 30
    }
  }

  tags = var.tags
}

resource "azurerm_storage_container" "state" {
  for_each              = toset(var.environments)
  name                  = "tfstate-${each.value}"
  storage_account_id    = azurerm_storage_account.state.id
  container_access_type = "private"
}

# Whoever bootstraps also needs data-plane rights to write blobs, since access
# keys are disabled. Grant the deployer the Blob Data Owner role on the account.
resource "azurerm_role_assignment" "state_blob_owner" {
  scope                = azurerm_storage_account.state.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = var.state_writer_object_id
}
