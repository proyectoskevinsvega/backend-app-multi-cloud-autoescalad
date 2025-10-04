# Backend App Multi-Cloud con Autoescalado (Azure AKS / AWS EKS)

Este proyecto despliega tu **aplicación backend** completamente funcional en **Azure Kubernetes Service (AKS)** y **Amazon Elastic Kubernetes Service (EKS)** con **autoescalado automático** basado en CPU, memoria y métricas personalizadas, listo para producción.

## 🚀 Características Principales

- **Autoescalado Automático**: HPA (Horizontal Pod Autoscaler) y VPA (Vertical Pod Autoscaler)
- **Escalado Inteligente**: Basado en CPU, memoria, requests por segundo y latencia
- **Monitoreo Completo**: Prometheus, Grafana y alertas automáticas
- **Alta Disponibilidad**: Múltiples réplicas con distribución en nodos
- **Seguridad**: NetworkPolicies, ServiceAccount y RBAC
- **Backup Automático**: CronJobs para backup de datos
- **Logs Centralizados**: Integración con Azure Monitor

## 🏗️ Arquitectura Multi-Cloud

```
┌─────────────────────────────────────────────────────────────┐
│                Multi-Cloud Architecture                       │
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────┐ │
│  │   Azure AKS  │  │   AWS EKS       │  │   Docker    │ │
│  │   Kubernetes │  │   Kubernetes    │  │   Local     │ │
│  └─────────────────┘  └─────────────────┘  └─────────────┘ │
│           │                     │                   │       │
│  ┌────────▼─────────┐  ┌────────▼─────────┐  ┌────▼─────┐ │
│  │   Backend App    │  │   Backend App    │  │ Backend  │ │
│  │   (Auto-scaling) │  │   (Auto-scaling) │  │ App      │ │
│  └──────────────────┘  └──────────────────┘  └──────────┘ │
│           │                     │                   │       │
│  ┌────────▼─────────┐  ┌────────▼─────────┐  ┌────▼─────┐ │
│  │   HPA/VPA        │  │   HPA/VPA         │  │ Metrics  │ │
│  │   (Escalado)     │  │   (Escalado)      │  │ Server   │ │
│  └──────────────────┘  └──────────────────┘  └──────────┘ │
└─────────────────────────────────────────────────────────────┘
```

## 📁 Estructura del Proyecto

```
backend-app/
├── infra/                     # Infraestructura Azure (Terraform)
│   ├── main.tf               # Configuración principal Azure
│   ├── variables.tf          # Variables de configuración Azure
│   ├── outputs.tf            # Outputs de Terraform Azure
│   └── terraform.tfvars.example # Ejemplo de variables Azure
├── terraform/                 # Infraestructura AWS (Terraform)
│   └── aws/                  # Configuración para AWS
│       ├── main.tf           # Configuración principal AWS
│       └── variables.tf      # Variables de configuración AWS
├── k8s/                      # Manifiestos de Kubernetes
│   ├── namespace.yaml
│   ├── serviceaccount.yaml
│   ├── secret.yaml
│   ├── configmap.yaml
│   ├── deployment.yaml
│   ├── service.yaml
│   ├── ingress.yaml
│   ├── hpa.yaml
│   ├── vpa.yaml
│   ├── networkpolicy.yaml
│   ├── pdb.yaml
│   └── cronjob.yaml
├── charts/                   # Configuración de Helm
│   └── backend-app-values.yaml
├── scripts/                  # Scripts de automatización
│   ├── deploy.sh
│   ├── verify.sh
│   └── scale.sh
├── examples/                 # Ejemplos de aplicaciones
│   └── go-gin/               # Ejemplo con Go Gin
│       ├── main.go
│       ├── go.mod
│       ├── Dockerfile
│       ├── README.md
│       ├── k8s/
│       ├── deploy-example.sh
│       ├── load-balancer-demo.sh
│       ├── cloudflare-setup.sh
│       └── azure-load-balancer.md
├── monitoring/               # Configuración de monitoreo
│   ├── prometheus-config.yaml
│   └── backend-app-monitoring.yaml
└── README.md
```

## 🚀 Despliegue Rápido

### Opción 1: Despliegue Automático (Recomendado)
```bash
# 1. Desplegar todo automáticamente
./scripts/deploy.sh

# 2. Verificar el despliegue
./scripts/verify.sh

# 3. Probar autoescalado
./scripts/scale.sh --load
```

### Opción 2: Desplegar Ejemplo de Aplicación
```bash
# 1. Ir al directorio del ejemplo
cd examples/go-gin

# 2. Construir y desplegar ejemplo
./deploy-example.sh deploy

# 3. Probar balanceador de carga
./load-balancer-demo.sh demo

# 4. Configurar Cloudflare (opcional)
./cloudflare-setup.sh
```

### Opción 3: Despliegue Manual
```bash
# 1. Configurar Azure
az login
az account set --subscription "TU-SUBSCRIPTION-ID"

# 2. Configurar variables
cp infra/terraform.tfvars.example infra/terraform.tfvars
# Editar terraform.tfvars con tus valores

# 3. Desplegar infraestructura
cd infra
terraform init
terraform plan
terraform apply

# 4. Configurar kubectl
az aks get-credentials --resource-group rg-aks-backend-prod --name aks-backend-cluster-prod

# 5. Desplegar aplicación
kubectl apply -f k8s/
```

## ⚡ Autoescalado Inteligente

### **Horizontal Pod Autoscaler (HPA)**
- **Métricas**: CPU (70%), Memoria (80%), Requests/sec (100), Latencia (0.5s)
- **Rango**: 1-10 réplicas
- **Comportamiento**: Escalado rápido hacia arriba, lento hacia abajo
- **Estabilización**: 60s para escalado, 300s para reducción

### **Vertical Pod Autoscaler (VPA)**
- **Modo**: Auto (ajuste automático de recursos)
- **CPU**: 50m - 1000m
- **Memoria**: 64Mi - 1Gi
- **Control**: Requests y Limits

### **Configuración de Escalado**
```yaml
# HPA Configuration
minReplicas: 1
maxReplicas: 10
targetCPUUtilizationPercentage: 70
targetMemoryUtilizationPercentage: 80

# VPA Configuration
updateMode: "Auto"
minAllowed:
  cpu: "50m"
  memory: "64Mi"
maxAllowed:
  cpu: "1000m"
  memory: "1Gi"
```

## 📊 Monitoreo y Alertas

### **Métricas Disponibles**
- **Aplicación**: Requests/sec, Latencia, Error rate, Conexiones activas
- **Recursos**: CPU, Memoria, Disco
- **Base de datos**: Query duration, Connection pool
- **Redis**: Operation duration, Cache hit ratio
- **Kubernetes**: Pod restarts, HPA status, VPA recommendations

### **Alertas Configuradas**
- ✅ Backend App está abajo
- ⚠️ Alta latencia (>1s)
- ⚠️ Alta tasa de errores (>5%)
- ⚠️ Alta utilización de CPU (>80%)
- ⚠️ Alta utilización de memoria (>80%)
- ⚠️ Muchas conexiones (>100)
- ⚠️ Base de datos lenta (>2s)
- ⚠️ Redis lento (>0.1s)
- ❌ Espacio en disco bajo (<10%)
- ⚠️ Pods reiniciándose
- ⚠️ HPA no puede escalar
- ℹ️ VPA recomendaciones

## 🛠️ Gestión de Escalado

### **Comandos de Escalado**
```bash
# Ver estado actual
./scripts/scale.sh --status

# Escalar manualmente
./scripts/scale.sh --replicas 5

# Configurar autoescalado
./scripts/scale.sh --min 2 --max 20 --cpu 80 --memory 90

# Habilitar/deshabilitar autoescalado
./scripts/scale.sh --auto
./scripts/scale.sh --disable

# Generar carga para probar
./scripts/scale.sh --load
```

### **Monitoreo en Tiempo Real**
```bash
# Ver HPA en tiempo real
kubectl get hpa -n backend-app -w

# Ver VPA en tiempo real
kubectl get vpa -n backend-app -w

# Ver métricas de recursos
kubectl top pods -n backend-app

# Ver logs de la aplicación
kubectl logs -f deployment/backend-app -n backend-app
```

## 🔧 Configuración Avanzada

### **Variables de Entorno**
```bash
# Configuración de la aplicación
APP_NAME=backend-app
APP_VERSION=1.0.0
APP_PORT=3000
ENVIRONMENT=production
LOG_LEVEL=info

# Configuración de base de datos
DATABASE_URL=postgresql://user:password@localhost:5432/db
DB_HOST=postgresql.postgresql.svc.cluster.local
DB_PORT=5432
DB_NAME=appdb
DB_USER=postgres
DB_PASSWORD=postgrespassword

# Configuración de Redis
REDIS_URL=redis://localhost:6379
REDIS_HOST=redis-cluster.redis.svc.cluster.local
REDIS_PORT=6379

# Configuración de monitoreo
METRICS_PORT=9090
HEALTH_CHECK_PATH=/health
METRICS_PATH=/metrics
```

### **Configuración de Recursos**
```yaml
resources:
  requests:
    memory: "128Mi"
    cpu: "100m"
  limits:
    memory: "512Mi"
    cpu: "500m"
```

### **Configuración de Nodos**
```yaml
nodeSelector:
  backend: "true"
tolerations:
  - key: "backend"
    operator: "Equal"
    value: "true"
    effect: "NoSchedule"
```

## 🚨 Troubleshooting

### **Problemas de Autoescalado**

#### **HPA no escala**
```bash
# Verificar métricas
kubectl get hpa -n backend-app
kubectl describe hpa backend-app-hpa -n backend-app

# Verificar métricas server
kubectl top pods -n backend-app

# Verificar eventos
kubectl get events -n backend-app
```

#### **VPA no recomienda**
```bash
# Verificar VPA
kubectl get vpa -n backend-app
kubectl describe vpa backend-app-vpa -n backend-app

# Verificar métricas
kubectl top pods -n backend-app
```

#### **Pods no se crean**
```bash
# Verificar recursos de nodos
kubectl describe nodes

# Verificar quotas
kubectl get resourcequota -n backend-app

# Verificar límites
kubectl describe deployment backend-app -n backend-app
```

### **Problemas de Rendimiento**

#### **Alta latencia**
```bash
# Verificar métricas de aplicación
kubectl logs -f deployment/backend-app -n backend-app

# Verificar base de datos
kubectl exec -it postgresql-0 -n postgresql -- psql -U postgres -d appdb

# Verificar Redis
kubectl exec -it redis-cluster-0 -n redis -- redis-cli
```

#### **Alta utilización de recursos**
```bash
# Ver métricas detalladas
kubectl top pods -n backend-app --containers

# Ver logs de la aplicación
kubectl logs -f deployment/backend-app -n backend-app

# Verificar configuración de recursos
kubectl describe deployment backend-app -n backend-app
```

## 📈 Optimización de Rendimiento

### **Configuración Recomendada**
```yaml
# Para aplicaciones de alto tráfico
hpa:
  minReplicas: 3
  maxReplicas: 20
  targetCPUUtilizationPercentage: 60
  targetMemoryUtilizationPercentage: 70

# Para aplicaciones de bajo tráfico
hpa:
  minReplicas: 1
  maxReplicas: 5
  targetCPUUtilizationPercentage: 80
  targetMemoryUtilizationPercentage: 85
```

### **Tuning de Recursos**
```yaml
# Recursos optimizados
resources:
  requests:
    memory: "256Mi"
    cpu: "200m"
  limits:
    memory: "1Gi"
    cpu: "1000m"
```

## 🔒 Seguridad

### **NetworkPolicies**
- Tráfico restringido entre namespaces
- Solo puertos necesarios abiertos
- Comunicación segura con base de datos y Redis

### **RBAC**
- ServiceAccount dedicado
- Permisos mínimos necesarios
- Acceso a métricas y logs

### **Secrets Management**
- Credenciales en Kubernetes Secrets
- Integración con Azure Key Vault
- Rotación automática de secrets

## 📚 Comandos Útiles

### **Gestión de la Aplicación**
```bash
# Ver estado general
kubectl get all -n backend-app

# Ver logs
kubectl logs -f deployment/backend-app -n backend-app

# Conectar a la aplicación
kubectl port-forward -n backend-app svc/backend-app 3000:3000

# Ver métricas
kubectl port-forward -n backend-app svc/backend-app 9090:9090
```

### **Gestión de Autoescalado**
```bash
# Ver HPA
kubectl get hpa -n backend-app

# Ver VPA
kubectl get vpa -n backend-app

# Escalar manualmente
kubectl scale deployment backend-app --replicas=5 -n backend-app

# Ver eventos de escalado
kubectl get events -n backend-app --field-selector reason=SuccessfulRescale
```

### **Monitoreo**
```bash
# Ver métricas de recursos
kubectl top pods -n backend-app
kubectl top nodes

# Ver logs de monitoreo
kubectl logs -f deployment/prometheus -n monitoring
kubectl logs -f deployment/grafana -n monitoring
```

## 🎯 Casos de Uso

### **Aplicación Web**
- Autoescalado basado en requests
- Latencia objetivo < 500ms
- Disponibilidad 99.9%

### **API de Alto Rendimiento**
- Autoescalado agresivo
- Múltiples métricas
- Recursos optimizados

### **Aplicación de Bajo Tráfico**
- Autoescalado conservador
- Recursos mínimos
- Costo optimizado

## 🤝 Contribuciones

Las contribuciones son bienvenidas. Por favor:

1. Fork el proyecto
2. Crea una rama para tu feature (`git checkout -b feature/AmazingFeature`)
3. Commit tus cambios (`git commit -m 'Add some AmazingFeature'`)
4. Push a la rama (`git push origin feature/AmazingFeature`)
5. Abre un Pull Request

## 📄 Licencia

Este proyecto está bajo la Licencia MIT. Ver el archivo [LICENSE](LICENSE) para más detalles.

## 🆘 Soporte

Si tienes problemas o preguntas:

1. Revisa la documentación
2. Busca en los issues existentes
3. Crea un nuevo issue con detalles del problema
4. Contacta al equipo de DevOps

---

## 🎯 Ejemplo de Aplicación

### Aplicación de Ejemplo Go Gin
Incluimos una aplicación de ejemplo completa en `examples/go-gin/` que demuestra:

- **Aplicación Backend**: API REST con Go y Gin
- **Métricas**: Prometheus integrado
- **Health Checks**: Endpoints de salud
- **Autoescalado**: Compatible con HPA y VPA
- **Balanceador de Carga**: Configuración con Azure Load Balancer
- **Cloudflare**: Configuración de tunnel

### Características del Ejemplo
- ✅ **API REST** con endpoints `/health`, `/hello`, `/info`, `/metrics`
- ✅ **Métricas de Prometheus** para monitoreo
- ✅ **Health Checks** para Kubernetes
- ✅ **Docker** containerizado
- ✅ **Kubernetes** listo para producción
- ✅ **Autoescalado** con HPA
- ✅ **Balanceador de Carga** con Azure
- ✅ **Cloudflare Tunnel** para acceso externo

### Uso del Ejemplo
```bash
# Desplegar ejemplo
cd examples/go-gin
./deploy-example.sh deploy

# Probar balanceador de carga
./load-balancer-demo.sh demo

# Configurar Cloudflare
./cloudflare-setup.sh
```

### Endpoints Disponibles
- `GET /health` - Health check
- `GET /hello` - Hello world
- `GET /info` - Información del pod
- `GET /load` - Endpoint de carga
- `GET /metrics` - Métricas de Prometheus

---

**¡Tu aplicación backend está lista para escalar automáticamente!** 🚀

**Características clave:**
- ✅ Autoescalado automático basado en carga
- ✅ Monitoreo completo con alertas
- ✅ Alta disponibilidad y seguridad
- ✅ Optimización de costos
- ✅ Configuración lista para producción
