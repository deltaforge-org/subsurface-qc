variable "subscription_id" {
  description = "The subscription the resource group is in; ARM_SUBSCRIPTION_ID when not given."
  type        = string
  default     = null
}

variable "resource_group_name" {
  description = "The resource group every resource goes into; it exists already."
  type        = string
}

variable "name_prefix" {
  description = "Short prefix for resource names: the container app is named so. Lowercase letters and digits."
  type        = string
  default     = "subsurfaceqc"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,15}$", var.name_prefix))
    error_message = "name_prefix is 3 to 16 lowercase letters and digits, beginning with a letter."
  }
}

variable "location" {
  description = "The region of every resource; the resource group's when not given."
  type        = string
  default     = null
}

variable "image" {
  description = "The Subsurface QC container image. Defaults to the published public image; an image built FROM it carries your rules."
  type        = string
  default     = "ghcr.io/deltaforge-org/subsurface-qc:latest"
}

variable "registry_server" {
  description = "Private registry login server (e.g. <acr>.azurecr.io). Leave empty to pull the public image."
  type        = string
  default     = ""
}

variable "registry_username" {
  description = "Private registry username. Only with registry_password; leave both empty to pull with the app's managed identity."
  type        = string
  default     = ""
}

variable "registry_password" {
  description = "Private registry password or token. Leave empty to pull with the app's managed identity (AcrPull)."
  type        = string
  default     = ""
  sensitive   = true
}

variable "registry_resource_id" {
  description = "Resource id of the Azure Container Registry of registry_server, when it is pulled by identity: the app's identity is granted AcrPull on it. Empty when the grant is made otherwise."
  type        = string
  default     = ""
}

variable "rules" {
  description = "Rule files or folders inside the image, as the configuration's rules key names them. Empty runs the built-in library alone."
  type        = list(string)
  default     = []
}

variable "auth" {
  description = "Who may call it: tokens (the holders of a token of var.tokens) or none (anyone; only behind a gateway that authenticates its callers)."
  type        = string
  default     = "tokens"

  validation {
    condition     = contains(["tokens", "none"], var.auth)
    error_message = "auth is tokens or none."
  }
}

variable "tokens" {
  description = "The tokens callers present, each at least 16 characters. At least one with auth tokens."
  type        = list(string)
  default     = []
  sensitive   = true

  validation {
    condition     = alltrue([for token in var.tokens : length(trimspace(token)) >= 16 && length(regexall("[\\r\\n,]", token)) == 0])
    error_message = "Every token is at least 16 characters, on one line, without commas."
  }
}

variable "tokens_key_vault_secret_id" {
  description = "The callers' tokens kept in Azure Key Vault, in place of tokens: the versionless ID of the secret holding them with commas between them (https://<vault>.vault.azure.net/secrets/<name>), which Container Apps reads with the app's identity. The identity needs Key Vault Secrets User on the vault (key_vault_id grants it)."
  type        = string
  default     = ""

  validation {
    condition     = var.tokens_key_vault_secret_id == "" || can(regex("^https://[^/]+/secrets/[A-Za-z0-9-]+/?$", var.tokens_key_vault_secret_id))
    error_message = "tokens_key_vault_secret_id is https://<vault>.vault.azure.net/secrets/<name>."
  }
}

variable "key_vault_id" {
  description = "The resource ID of an Azure Key Vault whose secrets the app's identity may read (Key Vault Secrets User): the vault tokens_key_vault_secret_id names, and the one $${keyvault:...} references of service_settings (the rules repository's token or GitHub App key) name. Empty grants nothing."
  type        = string
  default     = ""
}

variable "external_ingress" {
  description = "Whether the ingress takes requests from outside the environment (true) or only from inside it (false)."
  type        = bool
  default     = false
}

variable "allowed_ip_ranges" {
  description = "The address ranges (CIDR) the ingress takes requests from; every one when empty."
  type        = list(string)
  default     = []
}

variable "extra_roots" {
  description = "More locations checks may read beside the deliveries container: abfss:// URLs of accounts read_storage_account_ids grants."
  type        = list(string)
  default     = []
}

variable "read_storage_account_ids" {
  description = "Resource ids of storage accounts the app's identity may read (Storage Blob Data Reader), for extra_roots."
  type        = list(string)
  default     = []
}

variable "delivery_writers" {
  description = "Who may write deliveries into the deliveries container (Storage Blob Data Contributor): principal_type is User, Group or ServicePrincipal."
  type = list(object({
    principal_id   = string
    principal_type = string
  }))
  default = []

  validation {
    condition     = alltrue([for writer in var.delivery_writers : contains(["User", "Group", "ServicePrincipal"], writer.principal_type)])
    error_message = "principal_type is User, Group or ServicePrincipal."
  }
}

variable "results_retention_days" {
  description = "The days an asynchronous check's document is kept after it was last written."
  type        = number
  default     = 30

  validation {
    condition     = var.results_retention_days >= 1 && var.results_retention_days <= 36500
    error_message = "results_retention_days is from 1 to 36500."
  }
}

variable "storage_replication" {
  description = "The storage account's redundancy."
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "ZRS", "GRS", "RAGRS", "GZRS", "RAGZRS"], var.storage_replication)
    error_message = "storage_replication is LRS, ZRS, GRS, RAGRS, GZRS or RAGZRS."
  }
}

variable "service_settings" {
  description = "More keys of the service's configuration (docs/service.md): repositories (the rules repositories on GitHub, a list, each one's token or GitHub App key a $${keyvault:vault/name} reference read with the app's identity), max_runs, queue_seconds, run_seconds, max_files, jobs, max_queued, rules_refresh_seconds, rules_update, built_in, block_on, metadata, settle_seconds. listen, rules, roots, auth, results and drain_seconds are the template's; max_runs is http_concurrency unless given here."
  type        = any
  default     = {}
}

variable "drain_seconds" {
  description = "How many seconds a replica told to stop gives the checks it holds; the grace period the platform gives it is 20 seconds more."
  type        = number
  default     = 20

  validation {
    condition     = var.drain_seconds >= 0 && var.drain_seconds <= 580
    error_message = "drain_seconds is from 0 to 580."
  }
}

variable "cpu_cores" {
  description = "vCPU for each replica (Consumption: 0.25-4)."
  type        = number
  default     = 2
}

variable "memory" {
  description = "Memory for each replica (e.g. 4Gi). Must pair with cpu_cores."
  type        = string
  default     = "4Gi"
}

variable "min_replicas" {
  description = "The fewest replicas; at least 1, as a CPU rule never scales to zero."
  type        = number
  default     = 1

  validation {
    condition     = var.min_replicas >= 1 && var.min_replicas <= 300
    error_message = "min_replicas is from 1 to 300."
  }
}

variable "max_replicas" {
  description = "The most replicas."
  type        = number
  default     = 5

  validation {
    condition     = var.max_replicas >= 1 && var.max_replicas <= 300
    error_message = "max_replicas is from 1 to 300."
  }
}

variable "http_concurrency" {
  description = "Checks a replica runs at once (the configuration's max_runs), and the requests open at once per replica before another is added."
  type        = number
  default     = 2

  validation {
    condition     = var.http_concurrency >= 1 && var.http_concurrency <= 1024
    error_message = "http_concurrency is from 1 to 1024."
  }
}

variable "cpu_utilization" {
  description = "The average processor use (percent) above which a replica is added."
  type        = number
  default     = 70

  validation {
    condition     = var.cpu_utilization >= 1 && var.cpu_utilization <= 100
    error_message = "cpu_utilization is from 1 to 100."
  }
}

variable "log_retention_days" {
  description = "The days Log Analytics keeps the service's lines."
  type        = number
  default     = 30

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "log_retention_days is from 30 to 730."
  }
}

variable "tags" {
  description = "Tags on every resource."
  type        = map(string)
  default     = {}
}
