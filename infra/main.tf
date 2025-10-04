# Configuración de Terraform para Backend App en AKS
terraform {
  required_version = ">= 1.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 2.0"
    }
  }
}

# Configurar el proveedor de Azure
provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

# Crear Resource Group
resource "azurerm_resource_group" "main" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

# Crear Virtual Network
resource "azurerm_virtual_network" "main" {
  name                = "${var.cluster_name}-vnet"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = var.tags
}

# Crear Subnet para AKS
resource "azurerm_subnet" "aks" {
  name                 = "${var.cluster_name}-aks-subnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]
}

# Crear Subnet para aplicaciones
resource "azurerm_subnet" "apps" {
  name                 = "${var.cluster_name}-apps-subnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.2.0/24"]
}

# Crear Azure Container Registry
resource "azurerm_container_registry" "main" {
  count               = var.enable_acr ? 1 : 0
  name                = "${replace(var.cluster_name, "-", "")}acr"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Basic"
  admin_enabled       = true
  tags                = var.tags
}

# Crear Log Analytics Workspace para monitoreo
resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "${var.cluster_name}-logs"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

# Crear Service Principal para AKS
resource "azuread_application" "aks" {
  display_name = "${var.cluster_name}-sp"
}

resource "azuread_service_principal" "aks" {
  application_id = azuread_application.aks.application_id
}

resource "azuread_service_principal_password" "aks" {
  service_principal_id = azuread_service_principal.aks.object_id
}

# Asignar permisos al Service Principal
resource "azurerm_role_assignment" "aks_contributor" {
  scope                = azurerm_resource_group.main.id
  role_definition_name = "Contributor"
  principal_id         = azuread_service_principal.aks.object_id
}

# Crear AKS Cluster
resource "azurerm_kubernetes_cluster" "main" {
  name                = var.cluster_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  dns_prefix          = var.cluster_name
  kubernetes_version  = var.kubernetes_version
  node_resource_group = "${var.cluster_name}-nodes"

  # Configuración de red
  network_profile {
    network_plugin = var.network_plugin
    network_policy = "azure"
  }

  # Configuración de identidad
  identity {
    type = "SystemAssigned"
  }

  # Configuración de Service Principal
  service_principal {
    client_id     = azuread_service_principal.aks.application_id
    client_secret = azuread_service_principal_password.aks.value
  }

  # Nodos del sistema
  default_node_pool {
    name                = "system"
    vm_size             = var.system_node_vm_size
    node_count          = var.system_node_count
    vnet_subnet_id      = azurerm_subnet.aks.id
    enable_auto_scaling = var.enable_auto_scaling
    min_count           = var.min_nodes
    max_count           = var.max_nodes
    max_pods            = 30
    os_disk_size_gb     = 50
    tags                = var.tags
  }

  # Nodos dedicados para aplicaciones backend
  dynamic "node_pool" {
    for_each = var.enable_backend_nodes ? [1] : []
    content {
      name                = "backend"
      vm_size             = var.backend_node_vm_size
      node_count          = var.backend_node_count
      vnet_subnet_id      = azurerm_subnet.apps.id
      enable_auto_scaling = var.enable_auto_scaling
      min_count           = var.backend_min_nodes
      max_count           = var.backend_max_nodes
      max_pods            = 30
      os_disk_size_gb     = 100
      node_taints         = ["backend=true:NoSchedule"]
      tags                = merge(var.tags, { "workload" = "backend" })
    }
  }

  # Configuración de monitoreo
  dynamic "oms_agent" {
    for_each = var.enable_monitoring ? [1] : []
    content {
      log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id
    }
  }

  # Configuración de addons
  addon_profile {
    azure_policy {
      enabled = true
    }
    http_application_routing {
      enabled = false
    }
    kube_dashboard {
      enabled = false
    }
    oms_agent {
      enabled                    = var.enable_monitoring
      log_analytics_workspace_id = var.enable_monitoring ? azurerm_log_analytics_workspace.main[0].id : null
    }
  }

  tags = var.tags

  depends_on = [
    azurerm_role_assignment.aks_contributor
  ]
}

# Asignar permisos de ACR al AKS
resource "azurerm_role_assignment" "aks_acr" {
  count                = var.enable_acr ? 1 : 0
  scope                = azurerm_container_registry.main[0].id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
}

# Crear Application Gateway (opcional)
resource "azurerm_public_ip" "appgw" {
  count               = var.enable_app_gateway ? 1 : 0
  name                = "${var.cluster_name}-appgw-pip"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.tags
}

resource "azurerm_application_gateway" "main" {
  count               = var.enable_app_gateway ? 1 : 0
  name                = "${var.cluster_name}-appgw"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  sku {
    name     = "Standard_v2"
    tier     = "Standard_v2"
    capacity = 2
  }

  gateway_ip_configuration {
    name      = "gateway-ip-configuration"
    subnet_id = azurerm_subnet.apps.id
  }

  frontend_port {
    name = "frontend-port"
    port = 80
  }

  frontend_ip_configuration {
    name                 = "frontend-ip-configuration"
    public_ip_address_id = azurerm_public_ip.appgw[0].id
  }

  backend_address_pool {
    name = "backend-pool"
  }

  backend_http_settings {
    name                  = "backend-http-settings"
    cookie_based_affinity = "Disabled"
    port                  = 80
    protocol              = "Http"
    request_timeout       = 60
  }

  http_listener {
    name                           = "http-listener"
    frontend_ip_configuration_name = "frontend-ip-configuration"
    frontend_port_name            = "frontend-port"
    protocol                      = "Http"
  }

  request_routing_rule {
    name                       = "routing-rule"
    rule_type                  = "Basic"
    http_listener_name         = "http-listener"
    backend_address_pool_name  = "backend-pool"
    backend_http_settings_name = "backend-http-settings"
    priority                   = 100
  }

  tags = var.tags
}

# Crear Azure Key Vault para secrets
resource "azurerm_key_vault" "main" {
  count               = var.enable_key_vault ? 1 : 0
  name                = "${replace(var.cluster_name, "-", "")}kv"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"

  access_policy {
    tenant_id = data.azurerm_client_config.current.tenant_id
    object_id = data.azurerm_client_config.current.object_id

    secret_permissions = [
      "Get",
      "List",
      "Set",
      "Delete",
      "Purge",
      "Recover"
    ]
  }

  tags = var.tags
}

# Obtener configuración del cliente actual
data "azurerm_client_config" "current" {}

# Crear secrets en Key Vault
resource "azurerm_key_vault_secret" "app_secrets" {
  count        = var.enable_key_vault ? 1 : 0
  name         = "app-secrets"
  value        = jsonencode(var.app_secrets)
  key_vault_id = azurerm_key_vault.main[0].id
}

# Crear Azure Storage Account para logs
resource "azurerm_storage_account" "logs" {
  count                    = var.enable_storage ? 1 : 0
  name                     = "${replace(var.cluster_name, "-", "")}logs"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"

  tags = var.tags
}

# Crear Azure Storage Container para logs
resource "azurerm_storage_container" "logs" {
  count                 = var.enable_storage ? 1 : 0
  name                  = "logs"
  storage_account_name  = azurerm_storage_account.logs[0].name
  container_access_type = "private"
}
