provider "azurerm" {
  features {}

  # subscription_id is passed in (var / ARM_SUBSCRIPTION_ID). In CI, auth is OIDC:
  # ARM_USE_OIDC=true with a federated service connection, so no client secret
  # ever lands in a variable group.
  subscription_id = var.subscription_id
}

provider "azuread" {}
