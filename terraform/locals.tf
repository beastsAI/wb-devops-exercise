locals {
  # One place that decides names, so every resource is consistent and greppable.
  name = "${var.prefix}-${var.environment}"

  # ACR name: globally unique, alphanumeric only, <= 50 chars.
  acr_name = lower(replace("${var.prefix}${var.environment}acr", "-", ""))

  # Key Vault name: globally unique, alphanumeric + dashes, <= 24 chars.
  key_vault_name = lower(substr("${var.prefix}-${var.environment}-kv", 0, 24))

  common_tags = merge(
    {
      environment = var.environment
      workload    = "sample-http-api"
      managedBy   = "terraform"
    },
    var.tags,
  )
}
