# Prod sizing: larger pool, more headroom, Premium ACR (geo-replication/zone
# redundancy available). Same code as dev — only these inputs differ.
environment        = "prod"
location           = "eastus2"
kubernetes_version = "1.30"

system_node_count     = 3
system_node_vm_size   = "Standard_D4s_v5"
enable_auto_scaling   = true
system_node_min_count = 3
system_node_max_count = 6

acr_sku = "Premium"

workload_namespace       = "sample-prod"
workload_service_account = "app"
