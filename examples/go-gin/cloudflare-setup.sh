#!/bin/bash

# Script de configuración de Cloudflare para Backend App
# Este script configura Cloudflare Tunnel para conectar tu aplicación backend

set -e

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Función para logging
log() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1"
}

success() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')] ✅ $1${NC}"
}

warning() {
    echo -e "${YELLOW}[$(date +'%Y-%m-%d %H:%M:%S')] ⚠️  $1${NC}"
}

error() {
    echo -e "${RED}[$(date +'%Y-%m-%d %H:%M:%S')] ❌ $1${NC}"
    exit 1
}

# Verificar que cloudflared esté instalado
check_cloudflared() {
    log "Verificando cloudflared..."
    
    if ! command -v cloudflared &> /dev/null; then
        log "Instalando cloudflared..."
        
        # Detectar sistema operativo
        if [[ "$OSTYPE" == "linux-gnu"* ]]; then
            # Linux
            wget -q https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb
            sudo dpkg -i cloudflared-linux-amd64.deb
            rm cloudflared-linux-amd64.deb
        elif [[ "$OSTYPE" == "darwin"* ]]; then
            # macOS
            brew install cloudflared
        else
            error "Sistema operativo no soportado. Instala cloudflared manualmente."
        fi
    fi
    
    success "cloudflared está instalado"
}

# Configurar variables de entorno
setup_environment() {
    log "Configurando variables de entorno..."
    
    # Solicitar información del usuario
    read -p "Ingresa tu Cloudflare API Token: " CLOUDFLARE_API_TOKEN
    read -p "Ingresa tu Cloudflare Account ID: " CLOUDFLARE_ACCOUNT_ID
    read -p "Ingresa tu dominio (ej: example.com): " DOMAIN
    read -p "Ingresa el subdominio (ej: api): " SUBDOMAIN
    
    # Configurar variables
    export CLOUDFLARE_API_TOKEN="$CLOUDFLARE_API_TOKEN"
    export CLOUDFLARE_ACCOUNT_ID="$CLOUDFLARE_ACCOUNT_ID"
    export DOMAIN="$DOMAIN"
    export SUBDOMAIN="$SUBDOMAIN"
    export FULL_DOMAIN="${SUBDOMAIN}.${DOMAIN}"
    
    # Crear archivo de configuración
    cat > cloudflare-config.env << EOF
# Configuración de Cloudflare para Backend App
CLOUDFLARE_API_TOKEN="$CLOUDFLARE_API_TOKEN"
CLOUDFLARE_ACCOUNT_ID="$CLOUDFLARE_ACCOUNT_ID"
DOMAIN="$DOMAIN"
SUBDOMAIN="$SUBDOMAIN"
FULL_DOMAIN="$FULL_DOMAIN"
EOF
    
    success "Variables de entorno configuradas"
}

# Crear tunnel
create_tunnel() {
    log "Creando Cloudflare Tunnel..."
    
    # Crear tunnel
    cloudflared tunnel create backend-app-tunnel
    
    # Obtener tunnel ID
    TUNNEL_ID=$(cloudflared tunnel list | grep backend-app-tunnel | awk '{print $1}')
    
    if [ -z "$TUNNEL_ID" ]; then
        error "No se pudo crear el tunnel"
    fi
    
    log "Tunnel ID: $TUNNEL_ID"
    
    # Crear archivo de configuración del tunnel
    cat > tunnel-config.yaml << EOF
tunnel: $TUNNEL_ID
credentials-file: /etc/cloudflared/credentials.json
ingress:
  - hostname: $FULL_DOMAIN
    service: http://backend-app.backend-app.svc.cluster.local:3000
  - service: http_status:404
EOF
    
    success "Tunnel creado: $TUNNEL_ID"
}

# Configurar DNS
setup_dns() {
    log "Configurando DNS..."
    
    # Crear registro CNAME
    cloudflared tunnel route dns $TUNNEL_ID $FULL_DOMAIN
    
    success "DNS configurado para $FULL_DOMAIN"
}

# Crear manifiestos de Kubernetes
create_k8s_manifests() {
    log "Creando manifiestos de Kubernetes para Cloudflare..."
    
    # Crear ConfigMap para la configuración del tunnel
    cat > k8s/cloudflare-tunnel-configmap.yaml << EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: cloudflare-tunnel-config
  namespace: backend-app
  labels:
    app: cloudflare-tunnel
    component: config
data:
  config.yaml: |
    tunnel: $TUNNEL_ID
    credentials-file: /etc/cloudflared/credentials.json
    ingress:
      - hostname: $FULL_DOMAIN
        service: http://backend-app:3000
      - service: http_status:404
EOF

    # Crear Secret para las credenciales
    cat > k8s/cloudflare-tunnel-secret.yaml << EOF
apiVersion: v1
kind: Secret
metadata:
  name: cloudflare-tunnel-credentials
  namespace: backend-app
  labels:
    app: cloudflare-tunnel
    component: secret
type: Opaque
data:
  credentials.json: $(base64 -w 0 ~/.cloudflared/$TUNNEL_ID.json)
EOF

    # Crear Deployment para el tunnel
    cat > k8s/cloudflare-tunnel-deployment.yaml << EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cloudflare-tunnel
  namespace: backend-app
  labels:
    app: cloudflare-tunnel
    component: tunnel
spec:
  replicas: 1
  selector:
    matchLabels:
      app: cloudflare-tunnel
  template:
    metadata:
      labels:
        app: cloudflare-tunnel
        component: tunnel
    spec:
      containers:
      - name: cloudflared
        image: cloudflare/cloudflared:latest
        command: ["cloudflared", "tunnel", "run"]
        args: ["--config", "/etc/cloudflared/config.yaml"]
        env:
        - name: TUNNEL_TOKEN
          value: "$TUNNEL_ID"
        volumeMounts:
        - name: config
          mountPath: /etc/cloudflared
          readOnly: true
        - name: credentials
          mountPath: /etc/cloudflared/credentials.json
          readOnly: true
          subPath: credentials.json
        resources:
          requests:
            memory: "64Mi"
            cpu: "50m"
          limits:
            memory: "128Mi"
            cpu: "100m"
      volumes:
      - name: config
        configMap:
          name: cloudflare-tunnel-config
      - name: credentials
        secret:
          secretName: cloudflare-tunnel-credentials
      restartPolicy: Always
EOF

    success "Manifiestos de Kubernetes creados"
}

# Aplicar configuración
apply_configuration() {
    log "Aplicando configuración de Cloudflare..."
    
    # Aplicar manifiestos
    kubectl apply -f k8s/cloudflare-tunnel-configmap.yaml
    kubectl apply -f k8s/cloudflare-tunnel-secret.yaml
    kubectl apply -f k8s/cloudflare-tunnel-deployment.yaml
    
    # Esperar a que esté listo
    kubectl wait --for=condition=available --timeout=300s deployment/cloudflare-tunnel -n backend-app
    
    success "Configuración de Cloudflare aplicada"
}

# Verificar conexión
verify_connection() {
    log "Verificando conexión..."
    
    # Esperar un poco para que el tunnel se establezca
    sleep 30
    
    # Probar conexión
    if curl -s "https://$FULL_DOMAIN/health" | grep -q "healthy"; then
        success "Conexión a $FULL_DOMAIN exitosa"
    else
        warning "No se pudo verificar la conexión. Revisa los logs:"
        kubectl logs -n backend-app -l app=cloudflare-tunnel
    fi
}

# Mostrar información de conexión
show_connection_info() {
    log "Información de conexión:"
    
    echo ""
    echo "=========================================="
    echo "CONFIGURACIÓN DE CLOUDFLARE"
    echo "=========================================="
    echo "Dominio: $FULL_DOMAIN"
    echo "Tunnel ID: $TUNNEL_ID"
    echo "Servicio: http://backend-app:3000"
    echo ""
    echo "URLs de prueba:"
    echo "https://$FULL_DOMAIN/health"
    echo "https://$FULL_DOMAIN/hello"
    echo "https://$FULL_DOMAIN/info"
    echo "https://$FULL_DOMAIN/metrics"
    echo ""
    echo "Comandos útiles:"
    echo "kubectl get pods -n backend-app -l app=cloudflare-tunnel"
    echo "kubectl logs -n backend-app -l app=cloudflare-tunnel"
    echo "kubectl describe deployment cloudflare-tunnel -n backend-app"
    echo "=========================================="
}

# Función principal
main() {
    log "Iniciando configuración de Cloudflare para Backend App..."
    
    check_cloudflared
    setup_environment
    create_tunnel
    setup_dns
    create_k8s_manifests
    apply_configuration
    verify_connection
    show_connection_info
    
    success "Configuración de Cloudflare completada exitosamente!"
    log "Tu aplicación backend está disponible en: https://$FULL_DOMAIN"
}

# Ejecutar función principal
main "$@"
