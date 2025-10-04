# Variables para Backend App en AKS

# Configuración básica
variable "resource_group_name" {
  description = "Nombre del Resource Group"
  type        = string
  default     = "rg-aks-backend-prod"
}

variable "location" {
  description = "Región de Azure"
  type        = string
  default     = "West Europe"
}

variable "cluster_name" {
  description = "Nombre del clúster AKS"
  type        = string
  default     = "aks-backend-cluster-prod"
}

variable "kubernetes_version" {
  description = "Versión de Kubernetes"
  type        = string
  default     = "1.28"
}

# Configuración de nodos del sistema
variable "system_node_vm_size" {
  description = "Tamaño de VM para nodos del sistema"
  type        = string
  default     = "Standard_D2s_v3"
}

variable "system_node_count" {
  description = "Número de nodos del sistema"
  type        = number
  default     = 1
}

# Configuración de nodos para backend
variable "enable_backend_nodes" {
  description = "Habilitar nodos dedicados para aplicaciones backend"
  type        = bool
  default     = true
}

variable "backend_node_vm_size" {
  description = "Tamaño de VM para nodos de backend"
  type        = string
  default     = "Standard_D4s_v3"
}

variable "backend_node_count" {
  description = "Número de nodos para backend"
  type        = number
  default     = 2
}

variable "backend_min_nodes" {
  description = "Número mínimo de nodos para backend"
  type        = number
  default     = 1
}

variable "backend_max_nodes" {
  description = "Número máximo de nodos para backend"
  type        = number
  default     = 10
}

# Configuración de red
variable "network_plugin" {
  description = "Plugin de red para AKS"
  type        = string
  default     = "azure"
  validation {
    condition     = contains(["azure", "kubenet"], var.network_plugin)
    error_message = "El plugin de red debe ser 'azure' o 'kubenet'."
  }
}

# Configuración de autoescalado
variable "enable_auto_scaling" {
  description = "Habilitar autoescalado"
  type        = bool
  default     = true
}

variable "min_nodes" {
  description = "Número mínimo de nodos"
  type        = number
  default     = 1
}

variable "max_nodes" {
  description = "Número máximo de nodos"
  type        = number
  default     = 20
}

# Configuración de monitoreo
variable "enable_monitoring" {
  description = "Habilitar monitoreo con Azure Monitor"
  type        = bool
  default     = true
}

variable "enable_acr" {
  description = "Habilitar Azure Container Registry"
  type        = bool
  default     = true
}

# Configuración de Application Gateway
variable "enable_app_gateway" {
  description = "Habilitar Application Gateway"
  type        = bool
  default     = false
}

# Configuración de Key Vault
variable "enable_key_vault" {
  description = "Habilitar Azure Key Vault"
  type        = bool
  default     = true
}

# Configuración de Storage
variable "enable_storage" {
  description = "Habilitar Azure Storage Account"
  type        = bool
  default     = true
}

# Configuración de la aplicación
variable "app_name" {
  description = "Nombre de la aplicación"
  type        = string
  default     = "backend-app"
}

variable "app_version" {
  description = "Versión de la aplicación"
  type        = string
  default     = "1.0.0"
}

variable "app_port" {
  description = "Puerto de la aplicación"
  type        = number
  default     = 3000
}

variable "app_replicas" {
  description = "Número de réplicas de la aplicación"
  type        = number
  default     = 2
}

variable "app_min_replicas" {
  description = "Número mínimo de réplicas"
  type        = number
  default     = 1
}

variable "app_max_replicas" {
  description = "Número máximo de réplicas"
  type        = number
  default     = 10
}

# Configuración de recursos
variable "app_cpu_request" {
  description = "CPU request para la aplicación"
  type        = string
  default     = "100m"
}

variable "app_cpu_limit" {
  description = "CPU limit para la aplicación"
  type        = string
  default     = "500m"
}

variable "app_memory_request" {
  description = "Memoria request para la aplicación"
  type        = string
  default     = "128Mi"
}

variable "app_memory_limit" {
  description = "Memoria limit para la aplicación"
  type        = string
  default     = "512Mi"
}

# Configuración de HPA
variable "hpa_cpu_threshold" {
  description = "Umbral de CPU para HPA"
  type        = number
  default     = 70
}

variable "hpa_memory_threshold" {
  description = "Umbral de memoria para HPA"
  type        = number
  default     = 80
}

# Configuración de VPA
variable "enable_vpa" {
  description = "Habilitar Vertical Pod Autoscaler"
  type        = bool
  default     = true
}

# Configuración de secrets
variable "app_secrets" {
  description = "Secrets de la aplicación"
  type        = map(string)
  default = {
    database_url      = "postgresql://user:password@localhost:5432/db"
    redis_url         = "redis://localhost:6379"
    jwt_secret        = "your-jwt-secret"
    api_key           = "your-api-key"
    encryption_key    = "your-encryption-key"
  }
  sensitive = true
}

# Configuración de entorno
variable "environment" {
  description = "Entorno de la aplicación"
  type        = string
  default     = "production"
  validation {
    condition     = contains(["development", "staging", "production"], var.environment)
    error_message = "El entorno debe ser 'development', 'staging' o 'production'."
  }
}

# Configuración de dominio
variable "domain_name" {
  description = "Nombre de dominio para la aplicación"
  type        = string
  default     = ""
}

# Configuración de SSL
variable "enable_ssl" {
  description = "Habilitar SSL/TLS"
  type        = bool
  default     = false
}

variable "ssl_certificate" {
  description = "Certificado SSL"
  type        = string
  default     = ""
}

# Configuración de backup
variable "enable_backup" {
  description = "Habilitar backup automático"
  type        = bool
  default     = true
}

variable "backup_schedule" {
  description = "Horario de backup (cron format)"
  type        = string
  default     = "0 2 * * *"  # Diario a las 2 AM
}

variable "backup_retention_days" {
  description = "Días de retención de backup"
  type        = number
  default     = 7
}

# Configuración de logging
variable "log_level" {
  description = "Nivel de logging"
  type        = string
  default     = "info"
  validation {
    condition     = contains(["debug", "info", "warn", "error"], var.log_level)
    error_message = "El nivel de logging debe ser 'debug', 'info', 'warn' o 'error'."
  }
}

# Configuración de métricas
variable "enable_metrics" {
  description = "Habilitar métricas"
  type        = bool
  default     = true
}

variable "metrics_port" {
  description = "Puerto para métricas"
  type        = number
  default     = 9090
}

# Configuración de health checks
variable "health_check_path" {
  description = "Ruta para health check"
  type        = string
  default     = "/health"
}

variable "health_check_interval" {
  description = "Intervalo de health check (segundos)"
  type        = number
  default     = 30
}

variable "health_check_timeout" {
  description = "Timeout de health check (segundos)"
  type        = number
  default     = 5
}

variable "health_check_retries" {
  description = "Número de reintentos de health check"
  type        = number
  default     = 3
}

# Tags
variable "tags" {
  description = "Tags para los recursos"
  type        = map(string)
  default = {
    Environment = "Production"
    Project     = "Backend-App"
    ManagedBy   = "Terraform"
    Owner       = "DevOps Team"
    CostCenter  = "IT-Infrastructure"
    Application = "Backend"
  }
}
