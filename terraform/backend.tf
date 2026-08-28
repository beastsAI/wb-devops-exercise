terraform {
  # Partial backend: the actual account/container/key are supplied at init time
  # via `-backend-config=env/<env>.backend.hcl`, so the SAME configuration reaches
  # both environments with per-environment, isolated, locked state.
  #
  #   terraform init -backend-config=env/dev.backend.hcl
  #   terraform init -backend-config=env/prod.backend.hcl -reconfigure
  #
  # Azure blob storage provides state locking (via a blob lease) out of the box.
  backend "azurerm" {
    use_azuread_auth = true # authenticate to the state account with Entra ID, not keys
  }
}
