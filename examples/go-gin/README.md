# Backend App Go Gin - Ejemplo de Autoescalado

Este es un ejemplo de aplicación backend en Go con Gin que demuestra el autoescalado automático en AKS.

## 🚀 Características

- **Framework**: Gin (Go web framework)
- **Métricas**: Prometheus integrado
- **Health Checks**: Endpoint `/health`
- **Métricas**: Endpoint `/metrics`
- **Autoescalado**: Compatible con HPA y VPA
- **Docker**: Containerizado y listo para producción

## 📁 Estructura del Proyecto

```
go-gin/
├── main.go          # Aplicación principal
├── go.mod           # Dependencias de Go
├── Dockerfile       # Imagen de Docker
├── README.md        # Este archivo
└── k8s/             # Manifiestos de Kubernetes
    ├── deployment.yaml
    ├── service.yaml
    └── hpa.yaml
```

## 🛠️ Desarrollo Local

### 1. Instalar dependencias
```bash
go mod download
```

### 2. Ejecutar en desarrollo
```bash
go run main.go
```

### 3. Probar endpoints
```bash
# Health check
curl http://localhost:3000/health

# Hello world
curl http://localhost:3000/hello

# Información del pod
curl http://localhost:3000/info

# Métricas de Prometheus
curl http://localhost:3000/metrics
```

## 🐳 Docker

### 1. Construir imagen
```bash
docker build -t backend-app:latest .
```

### 2. Ejecutar contenedor
```bash
docker run -p 3000:3000 backend-app:latest
```

### 3. Probar aplicación
```bash
curl http://localhost:3000/health
```

## ☸️ Kubernetes

### 1. Aplicar manifiestos
```bash
kubectl apply -f k8s/
```

### 2. Verificar despliegue
```bash
kubectl get pods -l app=backend-app
kubectl get svc -l app=backend-app
kubectl get hpa -l app=backend-app
```

### 3. Probar aplicación
```bash
# Port forward
kubectl port-forward svc/backend-app 3000:3000

# Probar endpoints
curl http://localhost:3000/health
curl http://localhost:3000/hello
```

## 📊 Métricas Disponibles

### Métricas de HTTP
- `backend_app_http_requests_total` - Total de requests HTTP
- `backend_app_request_duration_seconds` - Duración de requests
- `backend_app_connections_active` - Conexiones activas

### Métricas de Base de Datos
- `backend_app_database_query_duration_seconds` - Duración de queries

### Métricas de Redis
- `backend_app_redis_operation_duration_seconds` - Duración de operaciones Redis

## 🔗 Endpoints

| Endpoint | Descripción | Método |
|----------|-------------|---------|
| `/` | Hello world | GET |
| `/hello` | Hello world con parámetro | GET |
| `/health` | Health check | GET |
| `/info` | Información del pod | GET |
| `/load` | Endpoint de carga | GET |
| `/app-metrics` | Métricas de la aplicación | GET |
| `/metrics` | Métricas de Prometheus | GET |

### Ejemplos de uso

```bash
# Hello world básico
curl http://localhost:3000/hello

# Hello world con nombre
curl http://localhost:3000/hello?name=Juan

# Simular carga pesada
curl http://localhost:3000/hello?name=heavy

# Endpoint de carga
curl http://localhost:3000/load

# Información del pod
curl http://localhost:3000/info
```

## ⚡ Autoescalado

### Configuración HPA
```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: backend-app-hpa
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: backend-app
  minReplicas: 1
  maxReplicas: 10
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
  - type: Resource
    resource:
      name: memory
      target:
        type: Utilization
        averageUtilization: 80
```

### Probar autoescalado
```bash
# Generar carga
for i in {1..1000}; do
  curl http://localhost:3000/load &
done

# Ver HPA en tiempo real
kubectl get hpa -w

# Ver pods escalando
kubectl get pods -w
```

## 🌐 Balanceador de Carga

### Azure Load Balancer
```yaml
apiVersion: v1
kind: Service
metadata:
  name: backend-app
  annotations:
    service.beta.kubernetes.io/azure-load-balancer-internal: "false"
spec:
  type: LoadBalancer
  ports:
  - port: 80
    targetPort: 3000
  selector:
    app: backend-app
```

### Nginx Ingress
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: backend-app-ingress
  annotations:
    kubernetes.io/ingress.class: "nginx"
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  rules:
  - host: api.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: backend-app
            port:
              number: 3000
```

## ☁️ Cloudflare

### Configuración DNS
```
Tipo: CNAME
Nombre: api
Contenido: tu-cluster-aks.westeurope.cloudapp.azure.com
Proxy: Activado (naranja)
```

### Configuración de Cloudflare
```yaml
# Cloudflare Tunnel
apiVersion: v1
kind: ConfigMap
metadata:
  name: cloudflare-tunnel-config
data:
  config.yaml: |
    tunnel: your-tunnel-id
    credentials-file: /etc/cloudflared/credentials.json
    ingress:
      - hostname: api.example.com
        service: http://backend-app:3000
      - service: http_status:404
```

### Variables de entorno para Cloudflare
```bash
# Cloudflare API Token
CLOUDFLARE_API_TOKEN=your-api-token

# Tunnel ID
CLOUDFLARE_TUNNEL_ID=your-tunnel-id

# Account ID
CLOUDFLARE_ACCOUNT_ID=your-account-id
```

## 🔧 Configuración de Producción

### Variables de entorno
```bash
# Puerto de la aplicación
PORT=3000

# Modo de Gin
GIN_MODE=release

# Configuración de base de datos
DATABASE_URL=postgresql://user:password@localhost:5432/db

# Configuración de Redis
REDIS_URL=redis://localhost:6379

# Configuración de métricas
METRICS_ENABLED=true
METRICS_PORT=9090
```

### Recursos recomendados
```yaml
resources:
  requests:
    memory: "128Mi"
    cpu: "100m"
  limits:
    memory: "512Mi"
    cpu: "500m"
```

## 🚨 Troubleshooting

### Ver logs
```bash
kubectl logs -f deployment/backend-app
```

### Ver métricas
```bash
kubectl port-forward svc/backend-app 9090:9090
curl http://localhost:9090/metrics
```

### Ver HPA
```bash
kubectl describe hpa backend-app-hpa
```

### Ver eventos
```bash
kubectl get events --sort-by='.lastTimestamp'
```

## 📈 Monitoreo

### Métricas importantes
- Requests por segundo
- Latencia (p95, p99)
- Tasa de errores
- Utilización de CPU
- Utilización de memoria
- Conexiones activas

### Alertas recomendadas
- Latencia > 1s
- Tasa de errores > 5%
- CPU > 80%
- Memoria > 80%
- Pods reiniciándose

## 🎯 Casos de Uso

### 1. API REST
```bash
# Endpoint básico
curl http://api.example.com/hello

# Con parámetros
curl http://api.example.com/hello?name=Juan

# Health check
curl http://api.example.com/health
```

### 2. Load Testing
```bash
# Generar carga con Apache Bench
ab -n 1000 -c 10 http://api.example.com/load

# Generar carga con curl
for i in {1..100}; do
  curl http://api.example.com/load &
done
```

### 3. Monitoreo
```bash
# Ver métricas
curl http://api.example.com/metrics

# Ver información del pod
curl http://api.example.com/info
```

## 🔒 Seguridad

### NetworkPolicies
```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: backend-app-network-policy
spec:
  podSelector:
    matchLabels:
      app: backend-app
  policyTypes:
  - Ingress
  - Egress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          name: ingress-nginx
    ports:
    - protocol: TCP
      port: 3000
```

### RBAC
```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: backend-app-role
rules:
- apiGroups: [""]
  resources: ["secrets", "configmaps"]
  verbs: ["get", "list", "watch"]
```

## 📚 Recursos Adicionales

- [Gin Framework](https://gin-gonic.com/)
- [Prometheus Go Client](https://github.com/prometheus/client_golang)
- [Kubernetes HPA](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/)
- [Azure Load Balancer](https://docs.microsoft.com/en-us/azure/load-balancer/)
- [Cloudflare Tunnel](https://developers.cloudflare.com/cloudflare-one/connections/connect-apps/)

---

**¡Tu aplicación backend está lista para autoescalar!** 🚀
