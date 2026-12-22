# DeltaForge Subsurface QC on Azure

Find out which well logs or seismic files need correction before you sign off on a delivery. Check files in Azure storage against industry standards and your own records. The software is free. Azure resource charges apply.

Deploy the QC service ([docs/service.md](../../docs/service.md)) on Azure Container
Apps, in one deployment: [`main.bicep`](main.bicep) (the template the Azure
Marketplace offer is packaged from, with
[`createUiDefinition.json`](createUiDefinition.json) as its wizard) or the same
deployment in Terraform ([`terraform/`](terraform)). Both take the same
choices under the same meanings; Bicep names them in camel case
(`namePrefix`), Terraform in snake case (`name_prefix`).

## What it deploys

Into one resource group:

| Resource | Name | What it is for |
| --- | --- | --- |
| Container app | `<prefix>` | The service: `ssqc serve` with the settings the template sets as its `SSQC_` environment variables, an ingress on port 443 with a managed certificate, probes on `/healthz` and `/readyz`, an HTTP and a CPU scale rule |
| Container Apps environment | `<prefix>-env` | Where the app runs, sending every line the service writes to Log Analytics |
| Log Analytics workspace | `<prefix>-logs` | The service's lines: one for every request and every check (`ContainerAppConsoleLogs_CL`) |
| User-assigned managed identity | `<prefix>-identity` | The one identity the service runs as: Storage Blob Data Reader on `deliveries`, Storage Blob Data Contributor on `qc-results`, AcrPull on a private registry when asked |
| Storage account (ADLS Gen2) | `<prefix, 11 characters><unique>` | `deliveries`, a root checks may read; `qc-results`, where the QC file and the metadata of each file are kept, and asynchronous checks, which a lifecycle rule deletes after `resultsRetentionDays`. It takes no shared key: everything reaches it with Microsoft Entra ID |

Nothing here holds a key or a password but the callers' tokens (and a private
registry's password, if you give one), which are secrets of the app.

## Deploy with Bicep

```sh
az group create --name qc-rg --location westeurope

az deployment group create --resource-group qc-rg \
  --template-file deploy/azure/main.bicep \
  --parameters tokens='<a token of at least 16 characters>' externalIngress=true

az deployment group show --resource-group qc-rg --name main \
  --query properties.outputs.serviceEndpoint.value -o tsv
```

The outputs `step1_PutDeliveries`, `step2_CheckADelivery` and
`step3_ReadTheServiceLines` say what to do next, with this deployment's names in
them.

## Deploy with Terraform

```sh
cd deploy/azure/terraform
cp terraform.tfvars.example terraform.tfvars   # then fill it in
terraform init
terraform apply
terraform output service_endpoint
```

The resource group exists before (`resource_group_name`). The state holds the
tokens: keep it in a remote backend that is encrypted and access-controlled,
never in git ([`.gitignore`](terraform/.gitignore) keeps it out).

## The choices

| Bicep | Terraform | Default | What it is |
| --- | --- | --- | --- |
| `location` | `location` | the resource group's | Region of every resource |
| `namePrefix` | `name_prefix` | `subsurfaceqc` | Names every resource; lowercase letters and digits, 3 to 16 |
| `image` | `image` | `ghcr.io/deltaforge-org/subsurface-qc:latest` | The image. Pin a version for anything but a trial |
| `registryServer`, `registryUsername`, `registryPassword` | `registry_server`, `registry_username`, `registry_password` | none | A private registry. With no password the app pulls with its identity |
| `registryResourceId` | `registry_resource_id` | none | The registry's resource id, so the template grants the identity AcrPull on it |
| `rules` | `rules` | none: the built-in library alone | Rule folders inside the image, e.g. `/srv/qc/rules` |
| `auth` | `auth` | `tokens` | `tokens`, or `none` behind a gateway that authenticates callers |
| `tokens` | `tokens` | none | The callers' tokens (Bicep: commas between them; Terraform: a list), each at least 16 characters |
| `tokensKeyVaultSecretUrl` | `tokens_key_vault_secret_id` | none | The callers' tokens kept in Azure Key Vault in place of `tokens`: the secret's URL (`https://<vault>.vault.azure.net/secrets/<name>`, the tokens with commas between them), read by Container Apps with the app's identity, so they never pass through the deployment |
| `keyVaultResourceId` | `key_vault_id` | none | An Azure Key Vault the app's identity may read (Key Vault Secrets User): the one `tokensKeyVaultSecretUrl` names, and the one the `${keyvault:...}` references of `serviceSettings` name (the rules repository's token or GitHub App key) |
| `externalIngress` | `external_ingress` | `false` | `true` takes requests from the internet; `false` only from the environment |
| `allowedIpRanges` | `allowed_ip_ranges` | every address | Address ranges (CIDR) the ingress takes requests from |
| `deliveryWriters` | `delivery_writers` | none | Who may write deliveries (Storage Blob Data Contributor on `deliveries`): the pipeline that drops them |
| `extraRoots`, `readStorageAccountIds` | `extra_roots`, `read_storage_account_ids` | none | Your own storage a check may read: its `abfss://` URLs, and the accounts the identity is made a reader of |
| `resultsRetentionDays` | `results_retention_days` | `30` | Days an asynchronous check is kept |
| `storageSku` | `storage_replication` | `Standard_LRS` / `LRS` | The storage account's redundancy |
| `serviceSettings` | `service_settings` | none | More configuration keys: `repositories` (your rules repositories on GitHub, a list, each read with a token or a GitHub App whose secret is a `${keyvault:...}` reference), `run_seconds`, `queue_seconds`, `max_queued`, `rules_refresh_seconds`, `max_files`, `jobs`, `rules_update`, `built_in`, `block_on`, `metadata`, `settle_seconds` |
| `httpConcurrency` | `http_concurrency` | `2` | Checks a replica runs at once (`max_runs`), and the open requests a replica takes before another is added |
| `drainSeconds` | `drain_seconds` | `20` | What a stopping replica gives its checks; the grace period is 20 seconds more |
| `cpuCores`, `memory` | `cpu_cores`, `memory` | `2.0`, `4Gi` | Each replica's size (Consumption: 0.25 to 4 vCPU, twice as many GiB) |
| `minReplicas`, `maxReplicas` | `min_replicas`, `max_replicas` | `1`, `5` | The scale rules' bounds; at least one replica, as a CPU rule never scales to zero |
| `cpuUtilization` | `cpu_utilization` | `70` | The processor use above which a replica is added |
| `logRetentionDays` | `log_retention_days` | `30` | Days Log Analytics keeps the lines |
| `tags` | `tags` | none | Tags on every resource |

The configuration keys `listen`, `rules`, `roots`, `auth`, `results` and
`drain_seconds` are the template's; the rest of `serviceSettings` is set as
given. Every key reaches the service as its environment variable, `SSQC_` and
the key in capitals, and the callers' tokens as the secret `QC_TOKENS`
([Configuration](../../docs/service.md#configuration)): nothing is mounted.

## Your own rules

The published image runs the built-in rule library. For your packs, build an
image FROM it with them, in a folder holding
[`examples/service`](../../examples/service)'s `Dockerfile` and `service.yaml`
and your packs in `rules/`, push it to your registry, and deploy with it:

```sh
az acr build --registry acmeregistry --image subsurface-qc-acme:1.2.0 \
  --build-arg VERSION=1.2.0 .

az deployment group create --resource-group qc-rg --template-file deploy/azure/main.bicep \
  --parameters tokens='<token>' image=acmeregistry.azurecr.io/subsurface-qc-acme:1.2.0 \
  registryServer=acmeregistry.azurecr.io \
  registryResourceId=$(az acr show --name acmeregistry --query id -o tsv) \
  rules='["/srv/qc/rules"]' serviceSettings='{"rules_refresh_seconds": 300}'
```

A new set of rules is a new image and a new deployment: Container Apps starts
a revision on it and stops the old one, whose replicas finish what they hold
within `drainSeconds`.

## Deliveries already in your storage

The template's `deliveries` container is one root. To check deliveries where
they already are, name them in `extraRoots` and their accounts in
`readStorageAccountIds`; the identity is made a reader of each account.

## Network

The ingress is internal unless `externalIngress` is true; with it, use tokens or
a gateway, and `allowedIpRanges` where callers come from known addresses. The
environment is not joined to a virtual network, and the storage account takes
requests from every network (with Entra ID only). To keep both private, deploy
the environment into a subnet of yours and give the storage account a private
endpoint; neither is part of these templates.

## Marketplace packaging

`deploy/azure/package-marketplace.sh subsurface-qc` at the repository's root
compiles `main.bicep` to `mainTemplate.json`, puts `createUiDefinition.json`
beside it in `deploy/azure/dist/subsurface-qc.zip`, and runs ARM-TTK over both;
`scripts/release/publish-azure-marketplace.sh --offer subsurface-qc` does that
under the strict gate after checking the image is public, and submits it to
Partner Center when its credentials are set.

## Tested

`scripts/qc-e2e/azure_e2e.py` deploys both templates into resource groups of
their own, checks deliveries through each live service (the identity's reads,
tokens, every refusal, an asynchronous check, scaling under load, a restart
that interrupts checks, the lines in Log Analytics), and deletes what it made.

## Removing it

```sh
az group delete --name qc-rg --yes
```

That deletes the deliveries and the checks in the storage account with it.
