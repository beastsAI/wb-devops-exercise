# State backend bootstrap

Terraform needs somewhere to keep its state before it can manage anything — but
that "somewhere" (an Azure Storage account) is itself an Azure resource. That is
the chicken-and-egg problem the exercise asks about.

The resolution here: this `bootstrap/` configuration creates the storage account
and one container per environment using **local state**, and is committed to the
repo. It is the only Terraform that does not use a remote backend, because it is
what makes the remote backend exist. It runs rarely — effectively once per
subscription — so keeping its `terraform.tfstate` local (or checking the created
resources by hand) is acceptable, and far cleaner than clicking the account
together in the portal and losing reproducibility.

Everything under `../terraform` then points its `azurerm` backend at the
container this creates, one container per environment for isolation.

## Run it once

```bash
cd bootstrap
export ARM_SUBSCRIPTION_ID=<sub-id>
az login

terraform init
terraform apply \
  -var subscription_id=$ARM_SUBSCRIPTION_ID \
  -var suffix=<short-unique-string> \
  -var state_writer_object_id=$(az ad signed-in-user show --query id -o tsv)
```

Copy the three outputs into `../terraform/env/dev.backend.hcl` and
`../terraform/env/prod.backend.hcl` (they are pre-filled with placeholders).

## Notes

- Access keys are disabled on the account; state reads/writes authenticate with
  Entra ID (`use_azuread_auth = true` in the backend config). That is why the
  bootstrap grants **Storage Blob Data Owner** to whoever runs Terraform.
- Blob versioning + a 30-day soft-delete window give the state file an undo path.
- In a real org this bootstrap would run under a privileged identity separate
  from the day-to-day pipeline identity.
