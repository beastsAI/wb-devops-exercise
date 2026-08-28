# AKS service delivery — Terraform, Helm, and Azure DevOps

Infrastructure and delivery for an HTTP service on Azure Kubernetes Service. The
application image is built elsewhere; everything here stands up the cluster, the
chart, and the pipeline that promotes one build from **dev** to **prod** through
a single definition.

```
.
├── bootstrap/                # Creates the remote-state backend (runs once)
├── terraform/                # AKS, ACR, Log Analytics, workload identity, Key Vault
│   ├── modules/{acr,log_analytics,aks,workload_identity}
│   └── env/{dev,prod}.tfvars + {dev,prod}.backend.hcl
├── helm/app/                 # One chart, per-env values files
├── pipelines/templates/      # Reusable stage/step templates
└── azure-pipelines.yml       # Multi-stage YAML entry point
```

## How the pieces fit

```
 git push (main) ─▶ Validate ─▶ Package chart (once)
                                     │
              ┌──────────────────────┴───────────────────────┐
              ▼                                               ▼
   Plan(dev) ▶ Apply(dev) ▶ Deploy(dev)      Plan(prod) ▶ [approval] Apply(prod) ▶ Deploy(prod)
   (terraform plan artifact)                 (same chart .tgz, values-prod.yaml)
```

- **One Terraform root** parameterised by `env/<env>.tfvars` and a partial
  backend (`env/<env>.backend.hcl`). Same code reaches both environments; state
  is remote, locked (blob lease), and isolated per environment (separate
  container + state key).
- **One Helm chart**, packaged once into a `.tgz` and promoted. Dev and prod get
  identical templates; only the values file and the pipeline-injected values
  (image, identity, Key Vault) differ.
- **One pipeline definition**. The `env-stages.yml` template runs for dev and
  prod with different parameters, so promotion is provably the same path.

## Design decisions (the "why" the exercise asks for)

**Remote state chicken-and-egg.** Terraform needs a backend before it can manage
anything, but the backend is itself Azure infrastructure. `bootstrap/` creates
the storage account + one container per environment using **local state**, and
is committed so the backend is reproducible rather than hand-clicked. It runs
effectively once. Full explanation in [`bootstrap/README.md`](bootstrap/README.md).

**Keyless identity, end to end.** No credential is stored anywhere in the repo or
a variable group:
- The cluster pulls images via its **kubelet managed identity** + an **AcrPull**
  role assignment — no `imagePullSecret`.
- The workload reaches Azure via **workload identity**: the cluster's OIDC issuer
  is enabled, and a user-assigned identity is **federated** to the app's
  Kubernetes service account. The pod gets a projected token, not a secret.
- The pipeline authenticates to Azure with **OIDC** (a workload-identity-
  federation service connection), to ACR via that same identity, and to the
  cluster with **Entra + `kubelogin`** — never the admin kubeconfig
  (`local_account_disabled = true` on the cluster).

**Ingress choice.** The chart uses the AKS **application routing add-on** (managed
NGINX) via `ingressClassName: webapprouting.kubernetes.azure.com`, rather than a
per-service public `LoadBalancer`. One shared ingress gives both environments a
single external entry point with host-based routing and TLS terminated at the
edge, instead of a separate public IP per service. A service mesh or external
ingress controller would be over-scope here (noted, not built).

**Secrets.** Sourced from **Key Vault via the CSI driver**, mounted at
`/mnt/secrets-store` using the workload identity. Only secret *names* live in the
chart; values never touch source control.

**Pod hardening.** The Deployment sets requests/limits, readiness **and** liveness
probes, `runAsNonRoot` + non-root UID, `readOnlyRootFilesystem`, dropped
capabilities, `seccompProfile: RuntimeDefault`, and a topology spread so one node
loss can't drain the service. A `_helpers.tpl` guard fails the render if the
image is missing or pinned to `latest`.

**Why each quality gate earns its place** (in `pipelines/templates/validate.yml`):
| Gate | Why it's worth a build minute |
|------|-------------------------------|
| `terraform fmt -check` | Style drift is caught before review, not during it. |
| `terraform validate` | Catches type/reference errors before a plan is attempted. |
| `tflint` | Flags provider misuse and deprecated/invalid arguments `validate` misses. |
| `checkov` | IaC security scan — public exposure, missing encryption, weak TLS, before provisioning. |
| `helm lint` | Proves the chart renders and is structurally valid with real values. |

**Plan integrity.** `terraform plan -out=tfplan` is published as an artifact and
the apply stage consumes that exact file (`terraform apply tfplan`) — what a
reviewer saw is what gets applied, with no re-plan in between.

**Triggers / branch policy.** CI runs on PRs to `main` and pushes to `main`, path-
filtered to `terraform/`, `helm/`, and the pipeline. PR builds run Validate →
Plan and **stop** (`applyCondition` requires `main`); only merges to `main` apply
and deploy. Prod is additionally gated by a manual-approval **check on the `prod`
Environment**. In the repo, `main` would carry a branch policy requiring this
pipeline to pass and a review before merge.

## Running it

### 1. Bootstrap the backend (once)
See [`bootstrap/README.md`](bootstrap/README.md). Copy the three outputs into
`terraform/env/dev.backend.hcl` and `terraform/env/prod.backend.hcl`.

### 2. Terraform, locally, for one environment
```bash
cd terraform
export ARM_SUBSCRIPTION_ID=<sub-id>
az login

terraform init -backend-config=env/dev.backend.hcl
terraform plan  -var-file=env/dev.tfvars -var subscription_id=$ARM_SUBSCRIPTION_ID -out=tfplan
terraform apply tfplan
```
Switch environments with `terraform init -backend-config=env/prod.backend.hcl -reconfigure`.

### 3. Render the chart (no cluster needed)
```bash
helm template app helm/app -f helm/app/values-dev.yaml \
  --set image.repository=<acr>.azurecr.io/sample-http-api \
  --set image.tag=sha-abc123 \
  --set serviceAccount.workloadIdentityClientId=<client-id> \
  --set keyVault.name=<kv> --set keyVault.tenantId=<tenant>
```

### 4. Pipeline
Point an Azure DevOps pipeline at `azure-pipelines.yml`. Prerequisites:
- A **workload-identity-federation** service connection (no secret) — its name,
  the subscription ID, and the ACR name go in a **non-secret** variable group
  `aks-delivery` (`serviceConnection`, `subscriptionId`).
- Azure DevOps **Environments** `dev` and `prod`; add an **approval check** to
  `prod`.
- The service principal needs, per environment: Contributor (or scoped
  equivalent) on the subscription/RG, Storage Blob Data Owner on the state
  account, `User Access Administrator` (for the role assignments Terraform
  creates), and an **Azure Kubernetes Service RBAC Cluster Admin** / Writer
  assignment for the Helm deploy.
- Queue with the `imageTag` parameter set to the immutable tag/digest already
  pushed to ACR.

## Assumptions & scope

- The container image exists and is pullable from ACR; building/testing it is out
  of scope. `imageTag` is supplied at queue time.
- No live subscription is required to review this: `terraform plan` and
  `helm template` render fully from the code here.
- Networking is left at what the cluster needs (Azure CNI overlay + Cilium). No
  private cluster, hub-and-spoke, or firewall — noted where they'd fit but not
  central to the exercise.
- Autoscaling tuning, dashboards, alerting, and cost governance are called out as
  natural next steps rather than built, per the exercise's out-of-scope list.

## Provider pinning
`terraform/versions.tf` constrains `azurerm ~> 4.14`; the committed
`.terraform.lock.hcl` (generated by `terraform init`) pins the exact patch and
checksums so CI and laptops resolve identical providers.
