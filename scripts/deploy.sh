#!/bin/bash

# Script de despliegue para Backend App en AKS
# Este script automatiza el despliegue completo de tu aplicación backend con autoescalado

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

# Verificar prerequisitos
check_prerequisites() {
    log "Verificando prerequisitos..."
    
    # Verificar Azure CLI
    if ! command -v az &> /dev/null; then
        error "Azure CLI no está instalado. Instálalo desde: https://docs.microsoft.com/en-us/cli/azure/install-azure-cli"
    fi
    
    # Verificar kubectl
    if ! command -v kubectl &> /dev/null; then
        error "kubectl no está instalado. Instálalo desde: https://kubernetes.io/docs/tasks/tools/"
    fi
    
    # Verificar Helm
    if ! command -v helm &> /dev/null; then
        error "Helm no está instalado. Instálalo desde: https://helm.sh/docs/intro/install/"
    fi
    
    # Verificar Terraform
    if ! command -v terraform &> /dev/null; then
        error "Terraform no está instalado. Instálalo desde: https://www.terraform.io/downloads.html"
    fi
    
    success "Todos los prerequisitos están instalados"
}

# Verificar login de Azure
check_azure_login() {
    log "Verificando login de Azure..."
    
    if ! az account show &> /dev/null; then
        error "No estás logueado en Azure. Ejecuta 'az login' primero"
    fi
    
    local subscription_id=$(az account show --query id -o tsv)
    local subscription_name=$(az account show --query name -o tsv)
    
    log "Subscription ID: $subscription_id"
    log "Subscription Name: $subscription_name"
    
    success "Login de Azure verificado"
}

# Desplegar infraestructura con Terraform
deploy_infrastructure() {
    log "Desplegando infraestructura con Terraform..."
    
    cd infra
    
    # Inicializar Terraform
    log "Inicializando Terraform..."
    terraform init
    
    # Validar configuración
    log "Validando configuración de Terraform..."
    terraform validate
    
    # Plan de despliegue
    log "Creando plan de despliegue..."
    terraform plan -out=tfplan
    
    # Aplicar plan
    log "Aplicando plan de despliegue..."
    terraform apply -auto-approve tfplan
    
    # Obtener outputs
    log "Obteniendo outputs de Terraform..."
    export AKS_CLUSTER_NAME=$(terraform output -raw aks_cluster_name)
    export RESOURCE_GROUP_NAME=$(terraform output -raw resource_group_name)
    export AKS_CLUSTER_FQDN=$(terraform output -raw aks_cluster_fqdn)
    
    cd ..
    
    success "Infraestructura desplegada correctamente"
}

# Configurar kubectl
configure_kubectl() {
    log "Configurando kubectl..."
    
    az aks get-credentials --resource-group $RESOURCE_GROUP_NAME --name $AKS_CLUSTER_NAME --overwrite-existing
    
    # Verificar conexión
    kubectl cluster-info
    
    success "kubectl configurado correctamente"
}

# Instalar Helm charts
install_helm_charts() {
    log "Instalando Helm charts..."
    
    # Agregar repositorios necesarios
    helm repo add bitnami https://charts.bitnami.com/bitnami
    helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
    helm repo add grafana https://grafana.github.io/helm-charts
    helm repo update
    
    # Crear namespace
    kubectl apply -f k8s/namespace.yaml
    
    # Aplicar manifiestos de Kubernetes
    log "Aplicando manifiestos de Kubernetes..."
    kubectl apply -f k8s/serviceaccount.yaml
    kubectl apply -f k8s/secret.yaml
    kubectl apply -f k8s/configmap.yaml
    kubectl apply -f k8s/deployment.yaml
    kubectl apply -f k8s/service.yaml
    kubectl apply -f k8s/ingress.yaml
    kubectl apply -f k8s/networkpolicy.yaml
    kubectl apply -f k8s/pdb.yaml
    kubectl apply -f k8s/cronjob.yaml
    
    # Aplicar HPA y VPA
    kubectl apply -f k8s/hpa.yaml
    kubectl apply -f k8s/vpa.yaml
    
    success "Helm charts instalados correctamente"
}

# Instalar métricas server
install_metrics_server() {
    log "Instalando metrics server..."
    
    kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
    
    # Esperar a que esté listo
    kubectl wait --for=condition=available --timeout=300s deployment/metrics-server -n kube-system
    
    success "Metrics server instalado correctamente"
}

# Instalar VPA
install_vpa() {
    log "Instalando Vertical Pod Autoscaler..."
    
    # Crear namespace para VPA
    kubectl create namespace vpa-system --dry-run=client -o yaml | kubectl apply -f -
    
    # Instalar VPA
    kubectl apply -f https://github.com/kubernetes/autoscaler/releases/latest/download/vertical-pod-autoscaler.yaml
    
    success "VPA instalado correctamente"
}

# Verificar despliegue
verify_deployment() {
    log "Verificando despliegue..."
    
    # Verificar pods
    log "Verificando pods de la aplicación..."
    kubectl get pods -n backend-app
    
    # Verificar servicios
    log "Verificando servicios..."
    kubectl get svc -n backend-app
    
    # Verificar HPA
    log "Verificando HorizontalPodAutoscaler..."
    kubectl get hpa -n backend-app
    
    # Verificar VPA
    log "Verificando VerticalPodAutoscaler..."
    kubectl get vpa -n backend-app
    
    # Verificar logs
    log "Verificando logs de la aplicación..."
    kubectl logs -n backend-app -l app=backend-app --tail=20
    
    success "Despliegue verificado correctamente"
}

# Probar autoescalado
test_autoscaling() {
    log "Probando autoescalado..."
    
    # Crear pod de prueba para generar carga
    kubectl run load-generator --rm -i --tty --restart=Never --image=busybox -- /bin/sh -c "
        while true; do
            wget -q -O- http://backend-app.backend-app.svc.cluster.local:3000/health
            sleep 1
        done
    " &
    
    # Esperar un poco para que se genere carga
    sleep 30
    
    # Verificar que el HPA esté funcionando
    kubectl get hpa -n backend-app
    
    # Limpiar pod de prueba
    kubectl delete pod load-generator --ignore-not-found=true
    
    success "Prueba de autoescalado completada"
}

# Obtener información de conexión
get_connection_info() {
    log "Obteniendo información de conexión..."
    
    # Obtener información del servicio
    local service_name=$(kubectl get svc -n backend-app -l app=backend-app -o jsonpath='{.items[0].metadata.name}')
    local service_ip=$(kubectl get svc -n backend-app -l app=backend-app -o jsonpath='{.items[0].spec.clusterIP}')
    local service_port=$(kubectl get svc -n backend-app -l app=backend-app -o jsonpath='{.items[0].spec.ports[0].port}')
    
    echo ""
    echo "=========================================="
    echo "INFORMACIÓN DE CONEXIÓN A BACKEND APP"
    echo "=========================================="
    echo "Host: $service_name.backend-app.svc.cluster.local"
    echo "IP: $service_ip"
    echo "Puerto: $service_port"
    echo "Health Check: http://$service_name.backend-app.svc.cluster.local:$service_port/health"
    echo "Métricas: http://$service_name.backend-app.svc.cluster.local:9090/metrics"
    echo ""
    echo "Para acceder desde fuera del clúster:"
    echo "kubectl port-forward -n backend-app svc/$service_name 3000:3000"
    echo "kubectl port-forward -n backend-app svc/$service_name 9090:9090"
    echo ""
    echo "Comandos útiles:"
    echo "kubectl get all -n backend-app"
    echo "kubectl logs -f deployment/backend-app -n backend-app"
    echo "kubectl get hpa -n backend-app"
    echo "kubectl get vpa -n backend-app"
    echo "kubectl top pods -n backend-app"
    echo "=========================================="
}

# Función principal
main() {
    log "Iniciando despliegue de Backend App en AKS..."
    
    check_prerequisites
    check_azure_login
    deploy_infrastructure
    configure_kubectl
    install_metrics_server
    install_vpa
    install_helm_charts
    verify_deployment
    test_autoscaling
    get_connection_info
    
    success "Despliegue de Backend App completado exitosamente!"
    log "Tu aplicación está lista y se escalará automáticamente según la carga"
    log "Puedes verificar el estado con: kubectl get all -n backend-app"
}

# Ejecutar función principal
main "$@"
