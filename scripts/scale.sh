#!/bin/bash

# Script de escalado para Backend App en AKS
# Este script permite escalar manualmente tu aplicación backend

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

# Mostrar ayuda
show_help() {
    echo "Script de escalado para Backend App en AKS"
    echo ""
    echo "Uso: $0 [OPCIÓN] [VALOR]"
    echo ""
    echo "Opciones:"
    echo "  -r, --replicas NÚMERO    Escalar a NÚMERO de réplicas"
    echo "  -h, --help              Mostrar esta ayuda"
    echo "  -s, --status            Mostrar estado actual"
    echo "  -a, --auto              Habilitar autoescalado"
    echo "  -d, --disable           Deshabilitar autoescalado"
    echo "  -m, --min NÚMERO        Establecer mínimo de réplicas"
    echo "  -x, --max NÚMERO        Establecer máximo de réplicas"
    echo "  -c, --cpu PORCENTAJE     Establecer umbral de CPU"
    echo "  -mem, --memory PORCENTAJE Establecer umbral de memoria"
    echo ""
    echo "Ejemplos:"
    echo "  $0 --replicas 5          # Escalar a 5 réplicas"
    echo "  $0 --status              # Ver estado actual"
    echo "  $0 --min 2 --max 20     # Configurar autoescalado"
    echo "  $0 --cpu 80 --memory 90 # Configurar umbrales"
}

# Verificar que kubectl esté configurado
check_kubectl() {
    if ! kubectl cluster-info &> /dev/null; then
        error "kubectl no está configurado o no puede conectar al clúster"
    fi
}

# Mostrar estado actual
show_status() {
    log "Estado actual de Backend App:"
    echo ""
    
    # Mostrar pods
    echo "=== PODS ==="
    kubectl get pods -n backend-app -l app=backend-app
    echo ""
    
    # Mostrar servicios
    echo "=== SERVICIOS ==="
    kubectl get svc -n backend-app -l app=backend-app
    echo ""
    
    # Mostrar HPA
    echo "=== HPA ==="
    kubectl get hpa -n backend-app
    echo ""
    
    # Mostrar VPA
    echo "=== VPA ==="
    kubectl get vpa -n backend-app
    echo ""
    
    # Mostrar métricas de recursos
    echo "=== MÉTRICAS DE RECURSOS ==="
    kubectl top pods -n backend-app 2>/dev/null || warning "No se pudieron obtener métricas de recursos"
    echo ""
    
    # Mostrar eventos recientes
    echo "=== EVENTOS RECIENTES ==="
    kubectl get events -n backend-app --sort-by='.lastTimestamp' --field-selector type!=Normal | tail -10
    echo ""
}

# Escalar manualmente
scale_manual() {
    local replicas=$1
    
    if ! [[ "$replicas" =~ ^[0-9]+$ ]]; then
        error "El número de réplicas debe ser un número entero"
    fi
    
    if [ $replicas -lt 0 ] || [ $replicas -gt 50 ]; then
        error "El número de réplicas debe estar entre 0 y 50"
    fi
    
    log "Escalando Backend App a $replicas réplicas..."
    
    kubectl scale deployment backend-app --replicas=$replicas -n backend-app
    
    # Esperar a que se complete el escalado
    kubectl rollout status deployment/backend-app -n backend-app --timeout=300s
    
    success "Backend App escalado a $replicas réplicas"
}

# Configurar autoescalado
configure_autoscaling() {
    local min_replicas=$1
    local max_replicas=$2
    local cpu_threshold=$3
    local memory_threshold=$4
    
    log "Configurando autoescalado..."
    
    # Verificar que los valores sean válidos
    if ! [[ "$min_replicas" =~ ^[0-9]+$ ]] || ! [[ "$max_replicas" =~ ^[0-9]+$ ]]; then
        error "Los valores de réplicas deben ser números enteros"
    fi
    
    if [ $min_replicas -lt 0 ] || [ $min_replicas -gt $max_replicas ]; then
        error "El mínimo de réplicas debe ser menor o igual al máximo"
    fi
    
    if [ $max_replicas -gt 50 ]; then
        error "El máximo de réplicas no puede ser mayor a 50"
    fi
    
    if ! [[ "$cpu_threshold" =~ ^[0-9]+$ ]] || ! [[ "$memory_threshold" =~ ^[0-9]+$ ]]; then
        error "Los umbrales deben ser números enteros"
    fi
    
    if [ $cpu_threshold -lt 1 ] || [ $cpu_threshold -gt 100 ]; then
        error "El umbral de CPU debe estar entre 1 y 100"
    fi
    
    if [ $memory_threshold -lt 1 ] || [ $memory_threshold -gt 100 ]; then
        error "El umbral de memoria debe estar entre 1 y 100"
    fi
    
    # Actualizar HPA
    kubectl patch hpa backend-app-hpa -n backend-app --type='merge' -p="{
        \"spec\": {
            \"minReplicas\": $min_replicas,
            \"maxReplicas\": $max_replicas,
            \"metrics\": [
                {
                    \"type\": \"Resource\",
                    \"resource\": {
                        \"name\": \"cpu\",
                        \"target\": {
                            \"type\": \"Utilization\",
                            \"averageUtilization\": $cpu_threshold
                        }
                    }
                },
                {
                    \"type\": \"Resource\",
                    \"resource\": {
                        \"name\": \"memory\",
                        \"target\": {
                            \"type\": \"Utilization\",
                            \"averageUtilization\": $memory_threshold
                        }
                    }
                }
            ]
        }
    }"
    
    success "Autoescalado configurado: min=$min_replicas, max=$max_replicas, CPU=$cpu_threshold%, memoria=$memory_threshold%"
}

# Habilitar autoescalado
enable_autoscaling() {
    log "Habilitando autoescalado..."
    
    kubectl patch hpa backend-app-hpa -n backend-app --type='merge' -p='{"spec":{"minReplicas":1,"maxReplicas":10}}'
    
    success "Autoescalado habilitado"
}

# Deshabilitar autoescalado
disable_autoscaling() {
    log "Deshabilitando autoescalado..."
    
    # Obtener el número actual de réplicas
    local current_replicas=$(kubectl get deployment backend-app -n backend-app -o jsonpath='{.spec.replicas}')
    
    # Establecer el HPA al número actual de réplicas
    kubectl patch hpa backend-app-hpa -n backend-app --type='merge' -p="{\"spec\":{\"minReplicas\":$current_replicas,\"maxReplicas\":$current_replicas}}"
    
    success "Autoescalado deshabilitado (réplicas fijas: $current_replicas)"
}

# Generar carga para probar autoescalado
generate_load() {
    log "Generando carga para probar autoescalado..."
    
    # Crear pod de generación de carga
    kubectl run load-generator --rm -i --tty --restart=Never --image=busybox -- /bin/sh -c "
        echo 'Generando carga en Backend App...'
        while true; do
            wget -q -O- http://backend-app.backend-app.svc.cluster.local:3000/health
            sleep 0.1
        done
    " &
    
    local load_pid=$!
    
    echo "Carga generada. Presiona Ctrl+C para detener..."
    
    # Capturar Ctrl+C
    trap "kill $load_pid 2>/dev/null; kubectl delete pod load-generator --ignore-not-found=true; exit 0" INT
    
    # Monitorear el escalado
    while true; do
        echo "=== Estado actual ==="
        kubectl get hpa -n backend-app
        kubectl get pods -n backend-app -l app=backend-app
        echo ""
        sleep 10
    done
}

# Función principal
main() {
    local action=""
    local replicas=""
    local min_replicas=""
    local max_replicas=""
    local cpu_threshold=""
    local memory_threshold=""
    
    # Parsear argumentos
    while [[ $# -gt 0 ]]; do
        case $1 in
            -r|--replicas)
                action="scale"
                replicas="$2"
                shift 2
                ;;
            -s|--status)
                action="status"
                shift
                ;;
            -a|--auto)
                action="enable_auto"
                shift
                ;;
            -d|--disable)
                action="disable_auto"
                shift
                ;;
            -m|--min)
                min_replicas="$2"
                shift 2
                ;;
            -x|--max)
                max_replicas="$2"
                shift 2
                ;;
            -c|--cpu)
                cpu_threshold="$2"
                shift 2
                ;;
            -mem|--memory)
                memory_threshold="$2"
                shift 2
                ;;
            -l|--load)
                action="load"
                shift
                ;;
            -h|--help)
                show_help
                exit 0
                ;;
            *)
                error "Opción desconocida: $1"
                ;;
        esac
    done
    
    # Verificar kubectl
    check_kubectl
    
    # Ejecutar acción
    case $action in
        "scale")
            if [ -z "$replicas" ]; then
                error "Debe especificar el número de réplicas"
            fi
            scale_manual "$replicas"
            ;;
        "status")
            show_status
            ;;
        "enable_auto")
            enable_autoscaling
            ;;
        "disable_auto")
            disable_autoscaling
            ;;
        "load")
            generate_load
            ;;
        "")
            # Si se especificaron min/max/cpu/memory, configurar autoescalado
            if [ -n "$min_replicas" ] || [ -n "$max_replicas" ] || [ -n "$cpu_threshold" ] || [ -n "$memory_threshold" ]; then
                # Usar valores por defecto si no se especificaron
                min_replicas=${min_replicas:-1}
                max_replicas=${max_replicas:-10}
                cpu_threshold=${cpu_threshold:-70}
                memory_threshold=${memory_threshold:-80}
                
                configure_autoscaling "$min_replicas" "$max_replicas" "$cpu_threshold" "$memory_threshold"
            else
                show_help
            fi
            ;;
        *)
            error "Acción desconocida: $action"
            ;;
    esac
}

# Ejecutar función principal
main "$@"
