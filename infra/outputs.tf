# Outputs para Backend App en AKS

# Información del Resource Group
output "resource_group_name" {
  description = "Nombre del Resource Group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_location" {
  description = "Ubicación del Resource Group"
  value       = azurerm_resource_group.main.location
}

# Información del AKS Cluster
output "aks_cluster_name" {
  description = "Nombre del clúster AKS"
  value       = azurerm_kubernetes_cluster.main.name
}

output "aks_cluster_id" {
  description = "ID del clúster AKS"
  value       = azurerm_kubernetes_cluster.main.id
}

output "aks_cluster_fqdn" {
  description = "FQDN del clúster AKS"
  value       = azurerm_kubernetes_cluster.main.fqdn
}

output "aks_cluster_private_fqdn" {
  description = "FQDN privado del clúster AKS"
  value       = azurerm_kubernetes_cluster.main.private_fqdn
}

output "aks_cluster_portal_fqdn" {
  description = "FQDN del portal del clúster AKS"
  value       = azurerm_kubernetes_cluster.main.portal_fqdn
}

# Información de conexión a AKS
output "kube_config" {
  description = "Configuración de kubectl"
  value       = azurerm_kubernetes_cluster.main.kube_config_raw
  sensitive   = true
}

output "kube_config_host" {
  description = "Host del clúster Kubernetes"
  value       = azurerm_kubernetes_cluster.main.kube_config[0].host
}

output "kube_config_client_certificate" {
  description = "Certificado de cliente"
  value       = azurerm_kubernetes_cluster.main.kube_config[0].client_certificate
  sensitive   = true
}

output "kube_config_client_key" {
  description = "Clave de cliente"
  value       = azurerm_kubernetes_cluster.main.kube_config[0].client_key
  sensitive   = true
}

output "kube_config_cluster_ca_certificate" {
  description = "Certificado CA del clúster"
  value       = azurerm_kubernetes_cluster.main.kube_config[0].cluster_ca_certificate
  sensitive   = true
}

# Información de red
output "vnet_id" {
  description = "ID de la Virtual Network"
  value       = azurerm_virtual_network.main.id
}

output "vnet_name" {
  description = "Nombre de la Virtual Network"
  value       = azurerm_virtual_network.main.name
}

output "aks_subnet_id" {
  description = "ID de la subnet de AKS"
  value       = azurerm_subnet.aks.id
}

output "apps_subnet_id" {
  description = "ID de la subnet de aplicaciones"
  value       = azurerm_subnet.apps.id
}

# Información de Azure Container Registry
output "acr_name" {
  description = "Nombre del Azure Container Registry"
  value       = var.enable_acr ? azurerm_container_registry.main[0].name : null
}

output "acr_login_server" {
  description = "Servidor de login del ACR"
  value       = var.enable_acr ? azurerm_container_registry.main[0].login_server : null
}

output "acr_admin_username" {
  description = "Usuario administrador del ACR"
  value       = var.enable_acr ? azurerm_container_registry.main[0].admin_username : null
  sensitive   = true
}

output "acr_admin_password" {
  description = "Contraseña del administrador del ACR"
  value       = var.enable_acr ? azurerm_container_registry.main[0].admin_password : null
  sensitive   = true
}

# Información de monitoreo
output "log_analytics_workspace_id" {
  description = "ID del Log Analytics Workspace"
  value       = var.enable_monitoring ? azurerm_log_analytics_workspace.main[0].id : null
}

output "log_analytics_workspace_name" {
  description = "Nombre del Log Analytics Workspace"
  value       = var.enable_monitoring ? azurerm_log_analytics_workspace.main[0].name : null
}

# Información de Application Gateway
output "app_gateway_public_ip" {
  description = "IP pública del Application Gateway"
  value       = var.enable_app_gateway ? azurerm_public_ip.appgw[0].ip_address : null
}

output "app_gateway_fqdn" {
  description = "FQDN del Application Gateway"
  value       = var.enable_app_gateway ? azurerm_application_gateway.main[0].fqdn : null
}

# Información de Key Vault
output "key_vault_name" {
  description = "Nombre del Key Vault"
  value       = var.enable_key_vault ? azurerm_key_vault.main[0].name : null
}

output "key_vault_uri" {
  description = "URI del Key Vault"
  value       = var.enable_key_vault ? azurerm_key_vault.main[0].vault_uri : null
}

# Información de Storage
output "storage_account_name" {
  description = "Nombre del Storage Account"
  value       = var.enable_storage ? azurerm_storage_account.logs[0].name : null
}

output "storage_account_primary_endpoint" {
  description = "Endpoint primario del Storage Account"
  value       = var.enable_storage ? azurerm_storage_account.logs[0].primary_blob_endpoint : null
}

# Información de la aplicación
output "app_name" {
  description = "Nombre de la aplicación"
  value       = var.app_name
}

output "app_version" {
  description = "Versión de la aplicación"
  value       = var.app_version
}

output "app_port" {
  description = "Puerto de la aplicación"
  value       = var.app_port
}

output "app_replicas" {
  description = "Número de réplicas de la aplicación"
  value       = var.app_replicas
}

# Comandos útiles
output "kubectl_config_command" {
  description = "Comando para configurar kubectl"
  value       = "az aks get-credentials --resource-group ${azurerm_resource_group.main.name} --name ${azurerm_kubernetes_cluster.main.name}"
}

output "helm_install_command" {
  description = "Comando para instalar Helm"
  value       = "helm repo add bitnami https://charts.bitnami.com/bitnami && helm repo update"
}

output "app_deploy_command" {
  description = "Comando para desplegar la aplicación"
  value       = "kubectl apply -f k8s/"
}

output "app_scale_command" {
  description = "Comando para escalar la aplicación"
  value       = "kubectl scale deployment ${var.app_name} --replicas=3 -n ${var.app_name}"
}

output "app_logs_command" {
  description = "Comando para ver logs de la aplicación"
  value       = "kubectl logs -f deployment/${var.app_name} -n ${var.app_name}"
}

output "app_status_command" {
  description = "Comando para ver estado de la aplicación"
  value       = "kubectl get all -n ${var.app_name}"
}

# Información de conexión
output "app_url" {
  description = "URL de la aplicación"
  value       = var.enable_app_gateway ? "http://${azurerm_public_ip.appgw[0].ip_address}" : "http://localhost:${var.app_port}"
}

output "app_health_check_url" {
  description = "URL del health check"
  value       = var.enable_app_gateway ? "http://${azurerm_public_ip.appgw[0].ip_address}${var.health_check_path}" : "http://localhost:${var.app_port}${var.health_check_path}"
}

# Información de métricas
output "metrics_url" {
  description = "URL de métricas"
  value       = var.enable_app_gateway ? "http://${azurerm_public_ip.appgw[0].ip_address}:${var.metrics_port}/metrics" : "http://localhost:${var.metrics_port}/metrics"
}

# Información de autoescalado
output "hpa_status_command" {
  description = "Comando para ver estado del HPA"
  value       = "kubectl get hpa -n ${var.app_name}"
}

output "vpa_status_command" {
  description = "Comando para ver estado del VPA"
  value       = "kubectl get vpa -n ${var.app_name}"
}

# Información de monitoreo
output "monitoring_dashboard_url" {
  description = "URL del dashboard de monitoreo"
  value       = var.enable_monitoring ? "https://portal.azure.com/#@${data.azurerm_client_config.current.tenant_id}/resource${azurerm_log_analytics_workspace.main[0].id}" : null
}

# Información de backup
output "backup_status_command" {
  description = "Comando para ver estado de backup"
  value       = "kubectl get cronjob -n ${var.app_name}"
}

# Información de troubleshooting
output "troubleshooting_commands" {
  description = "Comandos de troubleshooting"
  value = {
    "Ver pods"           = "kubectl get pods -n ${var.app_name}"
    "Ver servicios"      = "kubectl get svc -n ${var.app_name}"
    "Ver deployments"    = "kubectl get deployment -n ${var.app_name}"
    "Ver HPA"            = "kubectl get hpa -n ${var.app_name}"
    "Ver eventos"        = "kubectl get events -n ${var.app_name}"
    "Ver logs"           = "kubectl logs -f deployment/${var.app_name} -n ${var.app_name}"
    "Describir pod"      = "kubectl describe pod -l app=${var.app_name} -n ${var.app_name}"
    "Ver métricas"       = "kubectl top pods -n ${var.app_name}"
    "Ver nodos"          = "kubectl get nodes"
    "Ver recursos"       = "kubectl describe nodes"
  }
}
