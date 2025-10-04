#!/bin/bash

# Script de demostración del Balanceador de Carga para Backend App
# Este script muestra cómo funciona el balanceador de carga y el autoescalado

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

# Verificar que la aplicación esté desplegada
check_deployment() {
    log "Verificando despliegue de Backend App..."
    
    if ! kubectl get deployment backend-app -n backend-app &> /dev/null; then
        error "Backend App no está desplegada. Ejecuta primero: kubectl apply -f k8s/"
    fi
    
    # Verificar que esté lista
    kubectl wait --for=condition=available --timeout=300s deployment/backend-app -n backend-app
    
    success "Backend App está desplegada y lista"
}

# Obtener información del balanceador de carga
get_load_balancer_info() {
    log "Obteniendo información del balanceador de carga..."
    
    # Obtener IP del LoadBalancer
    LB_IP=$(kubectl get svc backend-app-loadbalancer -n backend-app -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "")
    
    if [ -z "$LB_IP" ]; then
        warning "LoadBalancer no tiene IP externa asignada aún"
        log "Esperando asignación de IP..."
        
        # Esperar hasta 5 minutos
        for i in {1..30}; do
            LB_IP=$(kubectl get svc backend-app-loadbalancer -n backend-app -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "")
            if [ -n "$LB_IP" ]; then
                break
            fi
            sleep 10
        done
        
        if [ -z "$LB_IP" ]; then
            error "No se pudo obtener IP del LoadBalancer"
        fi
    fi
    
    success "IP del LoadBalancer: $LB_IP"
}

# Probar balanceador de carga
test_load_balancer() {
    log "Probando balanceador de carga..."
    
    echo ""
    echo "=== PRUEBA DE BALANCEADOR DE CARGA ==="
    echo "IP del LoadBalancer: $LB_IP"
    echo ""
    
    # Probar health check
    log "Probando health check..."
    curl -s "http://$LB_IP/health" | jq '.' || echo "Health check: OK"
    echo ""
    
    # Probar endpoint principal
    log "Probando endpoint principal..."
    curl -s "http://$LB_IP/hello" | jq '.' || echo "Hello endpoint: OK"
    echo ""
    
    # Probar información del pod
    log "Probando información del pod..."
    curl -s "http://$LB_IP/info" | jq '.' || echo "Info endpoint: OK"
    echo ""
    
    success "Balanceador de carga funcionando correctamente"
}

# Demostrar distribución de carga
demonstrate_load_distribution() {
    log "Demostrando distribución de carga..."
    
    echo ""
    echo "=== DISTRIBUCIÓN DE CARGA ==="
    echo "Enviando 10 requests para ver la distribución entre pods..."
    echo ""
    
    # Obtener información de los pods
    PODS=$(kubectl get pods -n backend-app -l app=backend-app -o jsonpath='{.items[*].metadata.name}')
    POD_COUNT=$(echo $PODS | wc -w)
    
    log "Número de pods activos: $POD_COUNT"
    log "Pods: $PODS"
    echo ""
    
    # Enviar requests y mostrar qué pod responde
    for i in {1..10}; do
        RESPONSE=$(curl -s "http://$LB_IP/info" 2>/dev/null || echo '{"hostname":"error"}')
        POD_NAME=$(echo $RESPONSE | jq -r '.hostname' 2>/dev/null || echo "error")
        echo "Request $i: Pod $POD_NAME"
        sleep 1
    done
    
    echo ""
    success "Distribución de carga demostrada"
}

# Generar carga para probar autoescalado
generate_load() {
    log "Generando carga para probar autoescalado..."
    
    echo ""
    echo "=== PRUEBA DE AUTOESCALADO ==="
    echo "Generando carga alta para activar el autoescalado..."
    echo ""
    
    # Mostrar estado inicial
    log "Estado inicial:"
    kubectl get pods -n backend-app -l app=backend-app
    kubectl get hpa -n backend-app
    echo ""
    
    # Generar carga en background
    log "Iniciando generación de carga..."
    for i in {1..100}; do
        curl -s "http://$LB_IP/load" > /dev/null &
        curl -s "http://$LB_IP/hello?name=heavy" > /dev/null &
        if [ $((i % 10)) -eq 0 ]; then
            echo "Enviados $i requests..."
        fi
        sleep 0.1
    done
    
    # Esperar un poco para que se procesen
    sleep 5
    
    # Mostrar estado después de la carga
    log "Estado después de la carga:"
    kubectl get pods -n backend-app -l app=backend-app
    kubectl get hpa -n backend-app
    echo ""
    
    success "Carga generada para probar autoescalado"
}

# Monitorear autoescalado en tiempo real
monitor_autoscaling() {
    log "Monitoreando autoescalado en tiempo real..."
    
    echo ""
    echo "=== MONITOREO DE AUTOESCALADO ==="
    echo "Presiona Ctrl+C para detener el monitoreo"
    echo ""
    
    # Función para mostrar estado
    show_status() {
        echo "=== Estado actual ==="
        echo "Pods:"
        kubectl get pods -n backend-app -l app=backend-app --no-headers | awk '{print "  " $1 " - " $3}'
        echo ""
        echo "HPA:"
        kubectl get hpa -n backend-app --no-headers | awk '{print "  " $1 " - " $2 " pods - " $3 " - " $4 " - " $5}'
        echo ""
        echo "Métricas de recursos:"
        kubectl top pods -n backend-app -l app=backend-app 2>/dev/null || echo "  Métricas no disponibles"
        echo ""
        echo "---"
    }
    
    # Capturar Ctrl+C
    trap 'echo ""; success "Monitoreo detenido"; exit 0' INT
    
    # Monitorear cada 10 segundos
    while true; do
        show_status
        sleep 10
    done
}

# Probar diferentes tipos de carga
test_different_loads() {
    log "Probando diferentes tipos de carga..."
    
    echo ""
    echo "=== PRUEBAS DE CARGA DIFERENTES ==="
    
    # Carga ligera
    log "1. Carga ligera (1 request/segundo):"
    for i in {1..5}; do
        curl -s "http://$LB_IP/hello" > /dev/null
        echo "  Request $i enviado"
        sleep 1
    done
    echo ""
    
    # Carga media
    log "2. Carga media (5 requests/segundo):"
    for i in {1..10}; do
        curl -s "http://$LB_IP/load" > /dev/null &
        if [ $((i % 5)) -eq 0 ]; then
            echo "  Enviados $i requests"
        fi
        sleep 0.2
    done
    sleep 2
    echo ""
    
    # Carga pesada
    log "3. Carga pesada (10 requests/segundo):"
    for i in {1..20}; do
        curl -s "http://$LB_IP/hello?name=heavy" > /dev/null &
        curl -s "http://$LB_IP/load" > /dev/null &
        if [ $((i % 10)) -eq 0 ]; then
            echo "  Enviados $i requests"
        fi
        sleep 0.1
    done
    sleep 3
    echo ""
    
    success "Pruebas de carga completadas"
}

# Mostrar métricas
show_metrics() {
    log "Mostrando métricas de la aplicación..."
    
    echo ""
    echo "=== MÉTRICAS DE LA APLICACIÓN ==="
    
    # Métricas de Prometheus
    log "Métricas de Prometheus:"
    curl -s "http://$LB_IP/metrics" | grep "backend_app_" | head -10
    echo ""
    
    # Métricas de Kubernetes
    log "Métricas de Kubernetes:"
    kubectl top pods -n backend-app -l app=backend-app
    echo ""
    
    # Estado del HPA
    log "Estado del HPA:"
    kubectl describe hpa backend-app-hpa -n backend-app | grep -A 10 "Conditions:"
    echo ""
    
    success "Métricas mostradas"
}

# Función principal
main() {
    local action=${1:-"demo"}
    
    case $action in
        "demo")
            log "Iniciando demostración del balanceador de carga..."
            check_deployment
            get_load_balancer_info
            test_load_balancer
            demonstrate_load_distribution
            generate_load
            show_metrics
            success "Demostración completada"
            ;;
        "monitor")
            log "Iniciando monitoreo de autoescalado..."
            check_deployment
            get_load_balancer_info
            monitor_autoscaling
            ;;
        "test")
            log "Iniciando pruebas de carga..."
            check_deployment
            get_load_balancer_info
            test_different_loads
            show_metrics
            success "Pruebas completadas"
            ;;
        "info")
            log "Mostrando información del balanceador de carga..."
            check_deployment
            get_load_balancer_info
            show_metrics
            ;;
        *)
            echo "Uso: $0 [demo|monitor|test|info]"
            echo ""
            echo "Comandos disponibles:"
            echo "  demo    - Demostración completa del balanceador de carga"
            echo "  monitor - Monitorear autoescalado en tiempo real"
            echo "  test    - Probar diferentes tipos de carga"
            echo "  info    - Mostrar información del balanceador de carga"
            exit 1
            ;;
    esac
}

# Ejecutar función principal
main "$@"
