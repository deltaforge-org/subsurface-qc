terraform {
  required_version = ">= 1.8"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  # The subscription of var.resource_group_name; ARM_SUBSCRIPTION_ID when not given.
  subscription_id = var.subscription_id

  # The storage account takes no shared key, and whoever applies this holds no
  # role on its data: its containers and policy are managed through Azure
  # Resource Manager alone, never the storage data plane.
  features {
    storage {
      data_plane_available = false
    }
  }
}
