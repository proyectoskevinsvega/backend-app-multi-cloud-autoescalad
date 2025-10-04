#!/bin/bash

# Script de verificación para Backend App en AKS
# Este script verifica el estado del despliegue de tu aplicación backend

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
}

# Verificar namespace
check_namespace() {
    log "Verificando namespace de Backend App..."
    
    if kubectl get namespace backend-app &> /dev/null; then
        success "Namespace 'backend-app' existe"
    else
        error "Namespace 'backend-app' no existe"
        return 1
    fi
}

# Verificar pods
check_pods() {
    log "Verificando pods de Backend App..."
    
    local pods=$(kubectl get pods -n backend-app -l app=backend-app --no-headers | wc -l)
    
    if [ $pods -gt 0 ]; then
        success "Se encontraron $pods pod(s) de Backend App"
        
        # Verificar estado de los pods
        kubectl get pods -n backend-app -l app=backend-app
        
        # Verificar que todos los pods estén en estado Running
        local running_pods=$(kubectl get pods -n backend-app -l app=backend-app --field-selector=status.phase=Running --no-headers | wc -l)
        
        if [ $running_pods -eq $pods ]; then
            success "Todos los pods están en estado Running"
        else
            warning "Algunos pods no están en estado Running"
            kubectl describe pods -n backend-app -l app=backend-app
        fi
    else
        error "No se encontraron pods de Backend App"
        return 1
    fi
}

# Verificar servicios
check_services() {
    log "Verificando servicios de Backend App..."
    
    local services=$(kubectl get svc -n backend-app -l app=backend-app --no-headers | wc -l)
    
    if [ $services -gt 0 ]; then
        success "Se encontraron $services servicio(s) de Backend App"
        kubectl get svc -n backend-app -l app=backend-app
        
        # Verificar endpoints
        local endpoints=$(kubectl get endpoints -n backend-app -l app=backend-app --no-headers | wc -l)
        if [ $endpoints -gt 0 ]; then
            success "Endpoints configurados correctamente"
        else
            warning "No se encontraron endpoints"
        fi
    else
        error "No se encontraron servicios de Backend App"
        return 1
    fi
}

# Verificar HPA
check_hpa() {
    log "Verificando HorizontalPodAutoscaler..."
    
    if kubectl get hpa -n backend-app backend-app-hpa &> /dev/null; then
        success "HPA 'backend-app-hpa' existe"
        kubectl get hpa -n backend-app backend-app-hpa
        
        # Verificar métricas
        local metrics=$(kubectl get hpa -n backend-app backend-app-hpa -o jsonpath='{.status.conditions[?(@.type=="AbleToScale")].status}')
        if [ "$metrics" = "True" ]; then
            success "HPA puede escalar correctamente"
        else
            warning "HPA puede tener problemas para escalar"
        fi
    else
        warning "HPA 'backend-app-hpa' no existe"
    fi
}

# Verificar VPA
check_vpa() {
    log "Verificando VerticalPodAutoscaler..."
    
    if kubectl get vpa -n backend-app backend-app-vpa &> /dev/null; then
        success "VPA 'backend-app-vpa' existe"
        kubectl get vpa -n backend-app backend-app-vpa
    else
        warning "VPA 'backend-app-vpa' no existe"
    fi
}

# Verificar conectividad
check_connectivity() {
    log "Verificando conectividad a Backend App..."
    
    # Obtener información del servicio
    local service_name=$(kubectl get svc -n backend-app -l app=backend-app -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")
    
    if [ -n "$service_name" ]; then
        log "Probando conexión a Backend App..."
        
        # Crear pod temporal para probar conexión
        kubectl run backend-app-test --rm --tty -i --restart='Never' --namespace backend-app --image busybox --command -- wget --spider -q http://$service_name:3000/health
        
        if [ $? -eq 0 ]; then
            success "Conexión a Backend App exitosa"
        else
            error "No se pudo conectar a Backend App"
            return 1
        fi
    else
        error "No se pudo obtener información del servicio de Backend App"
        return 1
    fi
}

# Verificar logs
check_logs() {
    log "Verificando logs de Backend App..."
    
    local pods=$(kubectl get pods -n backend-app -l app=backend-app -o jsonpath='{.items[*].metadata.name}')
    
    if [ -n "$pods" ]; then
        for pod in $pods; do
            log "Logs del pod $pod:"
            kubectl logs -n backend-app $pod --tail=10
            echo ""
        done
    else
        warning "No se encontraron pods para verificar logs"
    fi
}

# Verificar recursos
check_resources() {
    log "Verificando uso de recursos..."
    
    kubectl top pods -n backend-app 2>/dev/null || warning "No se pudo obtener métricas de recursos (metrics-server puede no estar instalado)"
    kubectl top nodes 2>/dev/null || warning "No se pudo obtener métricas de nodos"
}

# Verificar configuración de red
check_network() {
    log "Verificando configuración de red..."
    
    # Verificar NetworkPolicy
    if kubectl get networkpolicy -n backend-app backend-app-network-policy &> /dev/null; then
        success "NetworkPolicy 'backend-app-network-policy' existe"
    else
        warning "NetworkPolicy 'backend-app-network-policy' no existe"
    fi
    
    # Verificar ServiceAccount
    if kubectl get serviceaccount -n backend-app backend-app-sa &> /dev/null; then
        success "ServiceAccount 'backend-app-sa' existe"
    else
        warning "ServiceAccount 'backend-app-sa' no existe"
    fi
}

# Verificar Ingress
check_ingress() {
    log "Verificando Ingress..."
    
    if kubectl get ingress -n backend-app backend-app-ingress &> /dev/null; then
        success "Ingress 'backend-app-ingress' existe"
        kubectl get ingress -n backend-app backend-app-ingress
    else
        warning "Ingress 'backend-app-ingress' no existe"
    fi
}

# Verificar CronJobs
check_cronjobs() {
    log "Verificando CronJobs..."
    
    local cronjobs=$(kubectl get cronjob -n backend-app --no-headers | wc -l)
    
    if [ $cronjobs -gt 0 ]; then
        success "Se encontraron $cronjobs CronJob(s)"
        kubectl get cronjob -n backend-app
    else
        warning "No se encontraron CronJobs"
    fi
}

# Verificar métricas
check_metrics() {
    log "Verificando métricas..."
    
    # Verificar si el endpoint de métricas responde
    local service_name=$(kubectl get svc -n backend-app -l app=backend-app -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")
    
    if [ -n "$service_name" ]; then
        kubectl run metrics-test --rm --tty -i --restart='Never' --namespace backend-app --image busybox --command -- wget --spider -q http://$service_name:9090/metrics
        
        if [ $? -eq 0 ]; then
            success "Endpoint de métricas responde correctamente"
        else
            warning "Endpoint de métricas no responde"
        fi
    else
        warning "No se pudo verificar el endpoint de métricas"
    fi
}

# Verificar autoescalado
check_autoscaling() {
    log "Verificando configuración de autoescalado..."
    
    # Verificar HPA
    local hpa_status=$(kubectl get hpa -n backend-app backend-app-hpa -o jsonpath='{.status.conditions[?(@.type=="AbleToScale")].status}' 2>/dev/null || echo "Unknown")
    
    if [ "$hpa_status" = "True" ]; then
        success "HPA está funcionando correctamente"
    else
        warning "HPA puede tener problemas"
    fi
    
    # Verificar VPA
    local vpa_status=$(kubectl get vpa -n backend-app backend-app-vpa -o jsonpath='{.status.conditions[?(@.type=="RecommendationProvided")].status}' 2>/dev/null || echo "Unknown")
    
    if [ "$vpa_status" = "True" ]; then
        success "VPA está funcionando correctamente"
    else
        warning "VPA puede tener problemas"
    fi
}

# Función principal
main() {
    log "Iniciando verificación de Backend App en AKS..."
    
    local failed_checks=0
    
    # Ejecutar verificaciones
    check_namespace || ((failed_checks++))
    check_pods || ((failed_checks++))
    check_services || ((failed_checks++))
    check_hpa || ((failed_checks++))
    check_vpa || ((failed_checks++))
    check_connectivity || ((failed_checks++))
    check_network || ((failed_checks++))
    check_ingress || ((failed_checks++))
    check_cronjobs || ((failed_checks++))
    check_metrics || ((failed_checks++))
    check_autoscaling || ((failed_checks++))
    
    # Verificaciones opcionales
    check_logs
    check_resources
    
    echo ""
    echo "=========================================="
    echo "RESUMEN DE VERIFICACIÓN"
    echo "=========================================="
    
    if [ $failed_checks -eq 0 ]; then
        success "Todas las verificaciones pasaron correctamente"
        echo ""
        echo "Backend App está funcionando correctamente en AKS!"
        echo ""
        echo "Para conectarte a tu aplicación:"
        echo "kubectl port-forward -n backend-app svc/backend-app 3000:3000"
        echo "kubectl port-forward -n backend-app svc/backend-app 9090:9090"
        echo ""
        echo "Para ver el autoescalado en acción:"
        echo "kubectl get hpa -n backend-app -w"
        echo "kubectl get vpa -n backend-app -w"
    else
        error "$failed_checks verificación(es) fallaron"
        echo ""
        echo "Revisa los errores anteriores y ejecuta:"
        echo "kubectl get all -n backend-app"
        echo "kubectl describe pods -n backend-app"
    fi
    
    echo "=========================================="
}

# Ejecutar función principal
main "$@"
