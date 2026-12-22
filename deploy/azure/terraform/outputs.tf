locals {
  service_fqdn = azurerm_container_app.qc.ingress[0].fqdn
}

output "step1_put_deliveries" {
  description = "Where deliveries go."
  value       = "Put deliveries in the container deliveries of storage account ${azurerm_storage_account.qc.name}, as a delivery writer (Storage Blob Data Contributor on the container; delivery_writers grants it): az storage blob upload-batch --auth-mode login --account-name ${azurerm_storage_account.qc.name} --destination deliveries --destination-path <folder> --source <local folder>."
}

output "step2_check_a_delivery" {
  description = "How a delivery is checked."
  value       = "POST https://${local.service_fqdn}/v1/folder with Authorization: Bearer <token> and {\"location\": \"${local.deliveries_root}<folder>/\"}: the delivery's verdict, the files that are ready, and those kept back with why. An answer that takes long is 202 with the address to ask again. The API is in docs/service.md of github.com/deltaforge-org/subsurface-qc."
}

output "step3_read_the_service_lines" {
  description = "Where the service's lines go."
  value       = "Each check and request is a line in Log Analytics workspace ${azurerm_log_analytics_workspace.qc.name}: ContainerAppConsoleLogs_CL where ContainerAppName_s is ${azurerm_container_app.qc.name}."
}

output "service_endpoint" {
  description = "The service's API, behind the ingress."
  value       = "https://${local.service_fqdn}"
}

output "service_fqdn" {
  description = "The service's host name."
  value       = local.service_fqdn
}

output "app_name" {
  description = "The container app's name."
  value       = azurerm_container_app.qc.name
}

output "deliveries_root" {
  description = "The root deliveries are put under for a check."
  value       = local.deliveries_root
}

output "results_location" {
  description = "Where the QC file of each file and the asynchronous checks are kept."
  value       = local.results_location
}

output "storage_account_name" {
  description = "The storage account of the deliveries and the checks."
  value       = azurerm_storage_account.qc.name
}

output "identity_principal_id" {
  description = "The principal id of the identity the service runs as, for granting it more storage or a registry."
  value       = azurerm_user_assigned_identity.qc.principal_id
}

output "identity_client_id" {
  description = "The client id of the identity the service runs as."
  value       = azurerm_user_assigned_identity.qc.client_id
}

output "log_analytics_workspace_id" {
  description = "The Log Analytics workspace the service's lines go to."
  value       = azurerm_log_analytics_workspace.qc.id
}
