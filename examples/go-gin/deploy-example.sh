#!/bin/bash

# Script para construir y desplegar la aplicación de ejemplo Go Gin
# Este script construye la imagen Docker y la despliega en Kubernetes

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

# Verificar prerrequisitos
check_prerequisites() {
    log "Verificando prerrequisitos..."
    
    # Verificar Docker
    if ! command -v docker &> /dev/null; then
        error "Docker no está instalado"
    fi
    
    # Verificar kubectl
    if ! command -v kubectl &> /dev/null; then
        error "kubectl no está instalado"
    fi
    
    # Verificar conexión a Kubernetes
    if ! kubectl cluster-info &> /dev/null; then
        error "No hay conexión al cluster de Kubernetes"
    fi
    
    # Verificar que el namespace existe
    if ! kubectl get namespace backend-app &> /dev/null; then
        log "Creando namespace backend-app..."
        kubectl create namespace backend-app
    fi
    
    success "Prerrequisitos verificados"
}

# Construir imagen Docker
build_docker_image() {
    log "Construyendo imagen Docker..."
    
    # Construir imagen
    docker build -t backend-app:latest .
    
    # Etiquetar para Azure Container Registry (si está configurado)
    if [ -n "$ACR_NAME" ]; then
        log "Etiquetando imagen para ACR..."
        docker tag backend-app:latest $ACR_NAME.azurecr.io/backend-app:latest
    fi
    
    success "Imagen Docker construida"
}

# Desplegar en Kubernetes
deploy_to_kubernetes() {
    log "Desplegando en Kubernetes..."
    
    # Aplicar manifiestos
    kubectl apply -f k8s/
    
    # Esperar a que esté listo
    kubectl wait --for=condition=available --timeout=300s deployment/backend-app -n backend-app
    
    success "Aplicación desplegada en Kubernetes"
}

# Verificar despliegue
verify_deployment() {
    log "Verificando despliegue..."
    
    # Verificar pods
    log "Pods:"
    kubectl get pods -n backend-app -l app=backend-app
    
    # Verificar servicios
    log "Servicios:"
    kubectl get svc -n backend-app
    
    # Verificar HPA
    log "HPA:"
    kubectl get hpa -n backend-app
    
    # Verificar ingress
    log "Ingress:"
    kubectl get ingress -n backend-app
    
    success "Despliegue verificado"
}

# Probar aplicación
test_application() {
    log "Probando aplicación..."
    
    # Port forward para pruebas
    log "Iniciando port forward..."
    kubectl port-forward svc/backend-app 3000:3000 -n backend-app &
    PORT_FORWARD_PID=$!
    
    # Esperar a que el port forward esté listo
    sleep 5
    
    # Probar endpoints
    log "Probando endpoints..."
    
    # Health check
    if curl -s http://localhost:3000/health | grep -q "healthy"; then
        success "Health check: OK"
    else
        warning "Health check: Falló"
    fi
    
    # Hello endpoint
    if curl -s http://localhost:3000/hello | grep -q "Hello"; then
        success "Hello endpoint: OK"
    else
        warning "Hello endpoint: Falló"
    fi
    
    # Info endpoint
    if curl -s http://localhost:3000/info | grep -q "hostname"; then
        success "Info endpoint: OK"
    else
        warning "Info endpoint: Falló"
    fi
    
    # Métricas
    if curl -s http://localhost:3000/metrics | grep -q "backend_app"; then
        success "Métricas: OK"
    else
        warning "Métricas: Falló"
    fi
    
    # Detener port forward
    kill $PORT_FORWARD_PID 2>/dev/null || true
    
    success "Pruebas completadas"
}

# Mostrar información de acceso
show_access_info() {
    log "Información de acceso:"
    
    echo ""
    echo "=========================================="
    echo "INFORMACIÓN DE ACCESO"
    echo "=========================================="
    echo ""
    
    # Obtener IP del LoadBalancer
    LB_IP=$(kubectl get svc backend-app-loadbalancer -n backend-app -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "Pendiente")
    
    echo "LoadBalancer IP: $LB_IP"
    echo ""
    
    if [ "$LB_IP" != "Pendiente" ]; then
        echo "URLs de acceso:"
        echo "http://$LB_IP/health"
        echo "http://$LB_IP/hello"
        echo "http://$LB_IP/info"
        echo "http://$LB_IP/metrics"
        echo ""
    fi
    
    echo "Comandos útiles:"
    echo "kubectl get pods -n backend-app"
    echo "kubectl get svc -n backend-app"
    echo "kubectl get hpa -n backend-app"
    echo "kubectl logs -n backend-app -l app=backend-app"
    echo ""
    echo "Para probar localmente:"
    echo "kubectl port-forward svc/backend-app 3000:3000 -n backend-app"
    echo "curl http://localhost:3000/health"
    echo ""
    echo "Para probar autoescalado:"
    echo "./load-balancer-demo.sh demo"
    echo ""
    echo "Para configurar Cloudflare:"
    echo "./cloudflare-setup.sh"
    echo "=========================================="
}

# Limpiar recursos
cleanup() {
    log "Limpiando recursos..."
    
    # Eliminar recursos
    kubectl delete -f k8s/ --ignore-not-found=true
    
    success "Recursos limpiados"
}

# Función principal
main() {
    local action=${1:-"deploy"}
    
    case $action in
        "deploy")
            log "Iniciando despliegue de Backend App..."
            check_prerequisites
            build_docker_image
            deploy_to_kubernetes
            verify_deployment
            test_application
            show_access_info
            success "Despliegue completado exitosamente!"
            ;;
        "build")
            log "Construyendo imagen Docker..."
            check_prerequisites
            build_docker_image
            success "Imagen construida"
            ;;
        "deploy-k8s")
            log "Desplegando en Kubernetes..."
            check_prerequisites
            deploy_to_kubernetes
            verify_deployment
            test_application
            show_access_info
            success "Despliegue en Kubernetes completado"
            ;;
        "test")
            log "Probando aplicación..."
            check_prerequisites
            test_application
            success "Pruebas completadas"
            ;;
        "cleanup")
            log "Limpiando recursos..."
            cleanup
            success "Limpieza completada"
            ;;
        "info")
            log "Mostrando información..."
            show_access_info
            ;;
        *)
            echo "Uso: $0 [deploy|build|deploy-k8s|test|cleanup|info]"
            echo ""
            echo "Comandos disponibles:"
            echo "  deploy     - Construir y desplegar completamente"
            echo "  build      - Solo construir imagen Docker"
            echo "  deploy-k8s - Solo desplegar en Kubernetes"
            echo "  test       - Solo probar aplicación"
            echo "  cleanup    - Limpiar recursos"
            echo "  info       - Mostrar información de acceso"
            exit 1
            ;;
    esac
}

# Ejecutar función principal
main "$@"
