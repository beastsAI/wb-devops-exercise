# Dev sizing: small and cheap. subscription_id is supplied by the pipeline
# (ARM_SUBSCRIPTION_ID) / -var, never committed.
environment        = "dev"
location           = "eastus2"
kubernetes_version = "1.30"

system_node_count     = 2
system_node_vm_size   = "Standard_D2s_v5"
enable_auto_scaling   = true
system_node_min_count = 2
system_node_max_count = 3

acr_sku = "Standard"

workload_namespace       = "sample-dev"
workload_service_account = "app"
