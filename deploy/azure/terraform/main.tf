# DeltaForge Subsurface QC on Azure: the QC service on Container Apps.
#
# The same deployment as ../main.bicep (the Azure Marketplace offer's
# template), for Terraform, into an existing resource group:
#   - a Log Analytics workspace and a Container Apps environment that sends it
#     the service's lines;
#   - a user-assigned managed identity, the one identity the service runs as:
#     it reads the deliveries, writes the results, and pulls the
#     image from a private registry when one is named without a password;
#   - an ADLS Gen2 storage account that takes no shared key, with a container
#     `deliveries` (a root checks may read) and a container `qc-results` (where
#     the QC file of each file and asynchronous checks are kept), and a
#     lifecycle rule that deletes the checks after results_retention_days;
#   - the container app: the service's settings from these variables as its
#     environment variables, the callers' tokens from a secret, its probes, and
#     an HTTP and a CPU scale rule.
#
# The settings are the template's: each key of the service's configuration is
# the variable SSQC_ and the key in capitals (docs/service.md), and the app
# runs `serve` with no file, so an image's own /etc/subsurface-qc/service.yaml
# is not read. With no rules the service runs the built-in library alone, as
# the published image is; an image built FROM it with your rules
# (examples/service/Dockerfile) names them in var.rules. See ../README.md.

data "azurerm_resource_group" "qc" {
  name = var.resource_group_name
}

locals {
  location     = coalesce(var.location, data.azurerm_resource_group.qc.location)
  storage_name = "${substr(var.name_prefix, 0, min(11, length(var.name_prefix)))}${substr(sha1("${data.azurerm_resource_group.qc.id}/${var.name_prefix}"), 0, 13)}"

  deliveries_scope = "${azurerm_storage_account.qc.id}/blobServices/default/containers/${azurerm_storage_container.deliveries.name}"
  results_scope    = "${azurerm_storage_account.qc.id}/blobServices/default/containers/${azurerm_storage_container.results.name}"
  deliveries_root  = "abfss://deliveries@${azurerm_storage_account.qc.primary_dfs_host}/"
  results_location = "abfss://qc-results@${azurerm_storage_account.qc.primary_dfs_host}/"

  # service_settings over the template's defaults, and the keys the template
  # owns over both. auth is a word or an object, so it is decoded from JSON to
  # take either.
  configuration = merge({ max_runs = var.http_concurrency }, var.service_settings, {
    listen        = "0.0.0.0:8080"
    rules         = var.rules
    roots         = concat([local.deliveries_root], var.extra_roots)
    auth          = jsondecode(var.auth == "none" ? jsonencode("none") : jsonencode({ tokens_env = "QC_TOKENS" }))
    results       = local.results_location
    drain_seconds = var.drain_seconds
  })

  # Each key of the configuration as the service's environment variable, SSQC_
  # and the key in capitals, holding the value as JSON, which the service reads
  # as YAML.
  setting_variables = { for key, value in local.configuration : "SSQC_${upper(key)}" => jsonencode(value) }

  # The callers' tokens from Key Vault, read by Container Apps with the app's
  # identity so they never pass through the deployment, else from var.tokens.
  tokens_from_key_vault = var.auth == "tokens" && var.tokens_key_vault_secret_id != ""
  with_tokens           = local.tokens_from_key_vault || (var.auth == "tokens" && nonsensitive(length(var.tokens)) > 0)
  registry_by_identity  = var.registry_server != "" && nonsensitive(var.registry_password == "")
  grants_registry       = local.registry_by_identity && var.registry_resource_id != ""
}

resource "azurerm_log_analytics_workspace" "qc" {
  name                = "${var.name_prefix}-logs"
  location            = local.location
  resource_group_name = data.azurerm_resource_group.qc.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = var.tags
}

resource "azurerm_container_app_environment" "qc" {
  name                       = "${var.name_prefix}-env"
  location                   = local.location
  resource_group_name        = data.azurerm_resource_group.qc.name
  log_analytics_workspace_id = azurerm_log_analytics_workspace.qc.id
  tags                       = var.tags
}

resource "azurerm_user_assigned_identity" "qc" {
  name                = "${var.name_prefix}-identity"
  location            = local.location
  resource_group_name = data.azurerm_resource_group.qc.name
  tags                = var.tags
}

resource "azurerm_storage_account" "qc" {
  name                            = local.storage_name
  location                        = local.location
  resource_group_name             = data.azurerm_resource_group.qc.name
  account_kind                    = "StorageV2"
  account_tier                    = "Standard"
  account_replication_type        = var.storage_replication
  is_hns_enabled                  = true
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true
  allow_nested_items_to_be_public = false
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  tags                            = var.tags
}

resource "azurerm_storage_container" "deliveries" {
  name                  = "deliveries"
  storage_account_id    = azurerm_storage_account.qc.id
  container_access_type = "private"
}

resource "azurerm_storage_container" "results" {
  name                  = "qc-results"
  storage_account_id    = azurerm_storage_account.qc.id
  container_access_type = "private"
}

resource "azurerm_storage_management_policy" "qc" {
  storage_account_id = azurerm_storage_account.qc.id

  rule {
    name    = "delete-old-checks"
    enabled = true

    filters {
      blob_types   = ["blockBlob"]
      prefix_match = ["qc-results/checks/"]
    }

    actions {
      base_blob {
        delete_after_days_since_modification_greater_than = var.results_retention_days
      }
    }
  }
}

resource "azurerm_role_assignment" "reads_deliveries" {
  scope                = local.deliveries_scope
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_user_assigned_identity.qc.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "writes_results" {
  scope                = local.results_scope
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.qc.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "writes_deliveries" {
  for_each = { for writer in var.delivery_writers : writer.principal_id => writer }

  scope                = local.deliveries_scope
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = each.value.principal_id
  principal_type       = each.value.principal_type
}

resource "azurerm_role_assignment" "reads_storage" {
  for_each = toset(var.read_storage_account_ids)

  scope                = each.value
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_user_assigned_identity.qc.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "pulls_images" {
  count = local.grants_registry ? 1 : 0

  scope                = var.registry_resource_id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.qc.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "reads_key_vault" {
  count = var.key_vault_id != "" ? 1 : 0

  scope                = var.key_vault_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.qc.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_container_app" "qc" {
  name                         = var.name_prefix
  container_app_environment_id = azurerm_container_app_environment.qc.id
  resource_group_name          = data.azurerm_resource_group.qc.name
  revision_mode                = "Single"
  tags                         = var.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.qc.id]
  }

  dynamic "registry" {
    for_each = var.registry_server == "" ? [] : [var.registry_server]
    content {
      server               = registry.value
      identity             = local.registry_by_identity ? azurerm_user_assigned_identity.qc.id : null
      username             = local.registry_by_identity ? null : var.registry_username
      password_secret_name = local.registry_by_identity ? null : "registry-password"
    }
  }

  # The callers' tokens, with commas between them, given to the service as
  # QC_TOKENS (auth.tokens_env).
  dynamic "secret" {
    for_each = local.with_tokens ? ["qc-tokens"] : []
    content {
      name                = secret.value
      value               = local.tokens_from_key_vault ? null : join(",", [for token in var.tokens : trimspace(token) if trimspace(token) != ""])
      key_vault_secret_id = local.tokens_from_key_vault ? var.tokens_key_vault_secret_id : null
      identity            = local.tokens_from_key_vault ? azurerm_user_assigned_identity.qc.id : null
    }
  }

  dynamic "secret" {
    for_each = var.registry_server != "" && !local.registry_by_identity ? ["registry-password"] : []
    content {
      name  = secret.value
      value = var.registry_password
    }
  }

  ingress {
    external_enabled           = var.external_ingress
    target_port                = 8080
    transport                  = "http"
    allow_insecure_connections = false

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }

    dynamic "ip_security_restriction" {
      for_each = var.allowed_ip_ranges
      content {
        name             = "allow-${ip_security_restriction.key}"
        action           = "Allow"
        ip_address_range = ip_security_restriction.value
      }
    }
  }

  template {
    min_replicas                     = var.min_replicas
    max_replicas                     = var.max_replicas
    termination_grace_period_seconds = var.drain_seconds + 20

    container {
      name   = "subsurface-qc"
      image  = var.image
      cpu    = var.cpu_cores
      memory = var.memory
      args   = ["serve"]

      # The identity the service reads and writes storage as.
      env {
        name  = "AZURE_CLIENT_ID"
        value = azurerm_user_assigned_identity.qc.client_id
      }

      dynamic "env" {
        for_each = local.with_tokens ? ["qc-tokens"] : []
        content {
          name        = "QC_TOKENS"
          secret_name = env.value
        }
      }

      dynamic "env" {
        for_each = local.setting_variables
        content {
          name  = env.key
          value = env.value
        }
      }

      startup_probe {
        transport               = "HTTP"
        port                    = 8080
        path                    = "/healthz"
        initial_delay           = 5
        interval_seconds        = 15
        timeout                 = 5
        failure_count_threshold = 10
      }

      liveness_probe {
        transport               = "HTTP"
        port                    = 8080
        path                    = "/healthz"
        interval_seconds        = 30
        timeout                 = 5
        failure_count_threshold = 3
      }

      readiness_probe {
        transport               = "HTTP"
        port                    = 8080
        path                    = "/readyz"
        interval_seconds        = 10
        timeout                 = 5
        failure_count_threshold = 3
      }
    }

    http_scale_rule {
      name                = "requests"
      concurrent_requests = tostring(var.http_concurrency)
    }

    custom_scale_rule {
      name             = "cpu"
      custom_rule_type = "cpu"
      metadata = {
        type  = "Utilization"
        value = tostring(var.cpu_utilization)
      }
    }
  }

  depends_on = [
    azurerm_role_assignment.reads_deliveries,
    azurerm_role_assignment.writes_results,
    azurerm_role_assignment.pulls_images,
    # A revision reads its Key Vault secrets as it starts.
    azurerm_role_assignment.reads_key_vault,
  ]

  lifecycle {
    precondition {
      condition     = var.auth == "none" || nonsensitive(length(var.tokens)) > 0
      error_message = "auth tokens needs at least one token in var.tokens; auth none takes any caller."
    }
    precondition {
      condition     = var.min_replicas <= var.max_replicas
      error_message = "min_replicas is at most max_replicas."
    }
  }
}
