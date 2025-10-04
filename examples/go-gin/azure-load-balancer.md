# Configuración de Balanceador de Carga con Azure

## 🌐 Azure Load Balancer

### 1. Configuración Automática
El balanceador de carga se configura automáticamente cuando usas un servicio de tipo `LoadBalancer`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: backend-app-loadbalancer
  annotations:
    service.beta.kubernetes.io/azure-load-balancer-internal: "false"
    service.beta.kubernetes.io/azure-dns-label-name: "backend-app-lb"
spec:
  type: LoadBalancer
  ports:
  - port: 80
    targetPort: 3000
  selector:
    app: backend-app
```

### 2. Obtener IP Externa
```bash
# Obtener IP del LoadBalancer
kubectl get svc backend-app-loadbalancer -n backend-app

# Obtener solo la IP
kubectl get svc backend-app-loadbalancer -n backend-app -o jsonpath='{.status.loadBalancer.ingress[0].ip}'
```

### 3. Configuración DNS
```bash
# Crear registro A en tu DNS
# Nombre: api
# Tipo: A
# Valor: [IP_DEL_LOAD_BALANCER]
```

## ☁️ Cloudflare

### 1. Configuración DNS en Cloudflare
```
Tipo: CNAME
Nombre: api
Contenido: tu-cluster-aks.westeurope.cloudapp.azure.com
Proxy: Activado (naranja)
```

### 2. Cloudflare Tunnel
```bash
# Instalar cloudflared
curl -L --output cloudflared.deb https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb
sudo dpkg -i cloudflared.deb

# Crear tunnel
cloudflared tunnel create backend-app-tunnel

# Configurar tunnel
cloudflared tunnel route dns backend-app-tunnel api.yourdomain.com
```

### 3. Configuración en Kubernetes
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cloudflare-tunnel
spec:
  replicas: 1
  selector:
    matchLabels:
      app: cloudflare-tunnel
  template:
    metadata:
      labels:
        app: cloudflare-tunnel
    spec:
      containers:
      - name: cloudflared
        image: cloudflare/cloudflared:latest
        command: ["cloudflared", "tunnel", "run"]
        args: ["--config", "/etc/cloudflared/config.yaml"]
        volumeMounts:
        - name: config
          mountPath: /etc/cloudflared
      volumes:
      - name: config
        configMap:
          name: cloudflare-tunnel-config
```

## 🔧 Configuración Avanzada

### 1. Health Checks
```yaml
apiVersion: v1
kind: Service
metadata:
  name: backend-app-loadbalancer
  annotations:
    service.beta.kubernetes.io/azure-load-balancer-health-probe-request-path: "/health"
    service.beta.kubernetes.io/azure-load-balancer-health-probe-interval: "5"
    service.beta.kubernetes.io/azure-load-balancer-health-probe-num-of-probe: "2"
    service.beta.kubernetes.io/azure-load-balancer-health-probe-timeout: "3"
```

### 2. SSL/TLS
```yaml
apiVersion: v1
kind: Service
metadata:
  name: backend-app-loadbalancer
  annotations:
    service.beta.kubernetes.io/azure-load-balancer-ssl-cert: "your-ssl-cert"
    service.beta.kubernetes.io/azure-load-balancer-ssl-key: "your-ssl-key"
```

### 3. Configuración de Red
```yaml
apiVersion: v1
kind: Service
metadata:
  name: backend-app-loadbalancer
  annotations:
    service.beta.kubernetes.io/azure-load-balancer-internal: "false"
    service.beta.kubernetes.io/azure-load-balancer-internal-subnet: "subnet-name"
```

## 📊 Monitoreo

### 1. Métricas del LoadBalancer
```bash
# Ver métricas del servicio
kubectl describe svc backend-app-loadbalancer -n backend-app

# Ver eventos
kubectl get events -n backend-app --sort-by='.lastTimestamp'
```

### 2. Logs de Azure
```bash
# Ver logs de Azure Load Balancer
az monitor activity-log list --resource-group your-resource-group
```

## 🚀 Pruebas

### 1. Probar Balanceador de Carga
```bash
# Obtener IP
LB_IP=$(kubectl get svc backend-app-loadbalancer -n backend-app -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# Probar endpoints
curl http://$LB_IP/health
curl http://$LB_IP/hello
curl http://$LB_IP/info
```

### 2. Probar Distribución de Carga
```bash
# Enviar múltiples requests
for i in {1..10}; do
  curl -s http://$LB_IP/info | jq '.hostname'
done
```

### 3. Probar Autoescalado
```bash
# Generar carga
for i in {1..100}; do
  curl -s http://$LB_IP/load &
done

# Ver escalado
kubectl get hpa -n backend-app -w
```

## 🔒 Seguridad

### 1. Network Policies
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

### 2. Firewall Rules
```bash
# Configurar reglas de firewall en Azure
az network nsg rule create \
  --resource-group your-resource-group \
  --nsg-name your-nsg \
  --name allow-backend-app \
  --priority 100 \
  --source-address-prefixes '*' \
  --source-port-ranges '*' \
  --destination-address-prefixes '*' \
  --destination-port-ranges 80 443 \
  --access Allow \
  --protocol Tcp
```

## 📈 Optimización

### 1. Configuración de Pool
```yaml
apiVersion: v1
kind: Service
metadata:
  name: backend-app-loadbalancer
  annotations:
    service.beta.kubernetes.io/azure-load-balancer-backend-pool-name: "backend-app-pool"
```

### 2. Configuración de Timeout
```yaml
apiVersion: v1
kind: Service
metadata:
  name: backend-app-loadbalancer
  annotations:
    service.beta.kubernetes.io/azure-load-balancer-tcp-idle-timeout: "30"
```

### 3. Configuración de Distribución
```yaml
apiVersion: v1
kind: Service
metadata:
  name: backend-app-loadbalancer
  annotations:
    service.beta.kubernetes.io/azure-load-balancer-distribution: "sourceIP"
```

## 🎯 Casos de Uso

### 1. API REST
```bash
# Endpoint básico
curl https://api.yourdomain.com/hello

# Con parámetros
curl https://api.yourdomain.com/hello?name=Juan

# Health check
curl https://api.yourdomain.com/health
```

### 2. Load Testing
```bash
# Apache Bench
ab -n 1000 -c 10 https://api.yourdomain.com/load

# curl en bucle
for i in {1..100}; do
  curl https://api.yourdomain.com/load &
done
```

### 3. Monitoreo
```bash
# Métricas
curl https://api.yourdomain.com/metrics

# Información del pod
curl https://api.yourdomain.com/info
```

## 🔧 Troubleshooting

### 1. Verificar Estado
```bash
# Estado del servicio
kubectl get svc backend-app-loadbalancer -n backend-app

# Estado de los pods
kubectl get pods -n backend-app -l app=backend-app

# Logs de la aplicación
kubectl logs -n backend-app -l app=backend-app
```

### 2. Verificar Conectividad
```bash
# Port forward para pruebas locales
kubectl port-forward svc/backend-app 3000:3000 -n backend-app

# Probar localmente
curl http://localhost:3000/health
```

### 3. Verificar DNS
```bash
# Resolver DNS
nslookup api.yourdomain.com

# Probar conectividad
ping api.yourdomain.com
```

## 📚 Recursos Adicionales

- [Azure Load Balancer](https://docs.microsoft.com/en-us/azure/load-balancer/)
- [Kubernetes Services](https://kubernetes.io/docs/concepts/services-networking/service/)
- [Cloudflare Tunnel](https://developers.cloudflare.com/cloudflare-one/connections/connect-apps/)
- [Azure DNS](https://docs.microsoft.com/en-us/azure/dns/)

---

**¡Tu balanceador de carga está configurado y funcionando!** 🚀
