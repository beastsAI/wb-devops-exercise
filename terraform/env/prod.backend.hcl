# Fill from the bootstrap outputs. Consumed via:
#   terraform init -backend-config=env/prod.backend.hcl -reconfigure
resource_group_name  = "wb-tfstate-rg"
storage_account_name = "wbtfstateXXXXXX" # bootstrap output: storage_account_name
container_name       = "tfstate-prod"
key                  = "aks/prod.tfstate"
use_azuread_auth     = true
