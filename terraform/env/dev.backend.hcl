# Fill from the bootstrap outputs. Consumed via:
#   terraform init -backend-config=env/dev.backend.hcl
resource_group_name  = "wb-tfstate-rg"
storage_account_name = "wbtfstateXXXXXX" # bootstrap output: storage_account_name
container_name       = "tfstate-dev"
key                  = "aks/dev.tfstate"
use_azuread_auth     = true
