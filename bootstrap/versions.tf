terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source = "hashicorp/azurerm"
      # Pinned to the 4.x line; the committed .terraform.lock.hcl pins the exact patch.
      version = "~> 4.14"
    }
  }

  # The bootstrap deliberately uses LOCAL state. It is the one thing that cannot
  # live in a remote backend, because it is what creates that backend. See README.md.
}

provider "azurerm" {
  features {}
  # Auth comes from the environment (az login locally, or OIDC in CI).
  subscription_id = var.subscription_id
  # Account keys are disabled on the state account, so manage the container via
  # the storage data plane using Entra ID rather than a shared key.
  storage_use_azuread = true
}
