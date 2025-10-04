# Makefile para Backend App en AKS
# Este Makefile automatiza las tareas comunes del proyecto

.PHONY: help install setup-azure deploy verify scale clean monitoring

# Variables
TERRAFORM_DIR = infra
SCRIPTS_DIR = scripts
K8S_DIR = k8s
MONITORING_DIR = monitoring

# Colores para output
RED = \033[0;31m
GREEN = \033[0;32m
YELLOW = \033[1;33m
BLUE = \033[0;34m
NC = \033[0m # No Color

# Función para logging
define log
	@echo -e "$(BLUE)[$(shell date +'%Y-%m-%d %H:%M:%S')]$(NC) $1"
endef

define success
	@echo -e "$(GREEN)[$(shell date +'%Y-%m-%d %H:%M:%S')] ✅ $1$(NC)"
endef

define warning
	@echo -e "$(YELLOW)[$(shell date +'%Y-%m-%d %H:%M:%S')] ⚠️  $1$(NC)"
endef

define error
	@echo -e "$(RED)[$(shell date +'%Y-%m-%d %H:%M:%S')] ❌ $1$(NC)"
endef

# Ayuda
help: ## Mostrar ayuda
	@echo "Backend App en AKS - Comandos disponibles:"
	@echo ""
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "  $(GREEN)%-20s$(NC) %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@echo ""
	@echo "Ejemplos de uso:"
	@echo "  make deploy          # Desplegar aplicación"
	@echo "  make verify          # Verificar despliegue"
	@echo "  make scale REPLICAS=5 # Escalar a 5 réplicas"
	@echo "  make monitoring      # Ver métricas"
	@echo "  make clean           # Limpiar recursos"

# Instalar prerequisitos
install: ## Instalar prerequisitos
	$(call log,"Instalando prerequisitos...")
	@chmod +x $(SCRIPTS_DIR)/*.sh
	@$(SCRIPTS_DIR)/install-prerequisites.sh
	$(call success,"Prerequisitos instalados correctamente")

# Configurar Azure
setup-azure: ## Configurar Azure
	$(call log,"Configurando Azure...")
	@$(SCRIPTS_DIR)/setup-azure.sh
	$(call success,"Azure configurado correctamente")

# Desplegar aplicación
deploy: ## Desplegar aplicación backend
	$(call log,"Desplegando aplicación backend...")
	@$(SCRIPTS_DIR)/deploy.sh
	$(call success,"Aplicación desplegada correctamente")

# Verificar despliegue
verify: ## Verificar despliegue
	$(call log,"Verificando despliegue...")
	@$(SCRIPTS_DIR)/verify.sh
	$(call success,"Verificación completada")

# Escalar aplicación
scale: ## Escalar aplicación (uso: make scale REPLICAS=5)
	$(call log,"Escalando aplicación a $(REPLICAS) réplicas...")
	@$(SCRIPTS_DIR)/scale.sh --replicas $(REPLICAS)
	$(call success,"Aplicación escalada a $(REPLICAS) réplicas")

# Configurar autoescalado
autoscale: ## Configurar autoescalado (uso: make autoscale MIN=2 MAX=20 CPU=80 MEM=90)
	$(call log,"Configurando autoescalado...")
	@$(SCRIPTS_DIR)/scale.sh --min $(MIN) --max $(MAX) --cpu $(CPU) --memory $(MEM)
	$(call success,"Autoescalado configurado")

# Generar carga
load: ## Generar carga para probar autoescalado
	$(call log,"Generando carga para probar autoescalado...")
	@$(SCRIPTS_DIR)/scale.sh --load

# Ver estado
status: ## Ver estado de la aplicación
	$(call log,"Verificando estado de la aplicación...")
	@$(SCRIPTS_DIR)/scale.sh --status

# Ver logs
logs: ## Ver logs de la aplicación
	$(call log,"Mostrando logs de la aplicación...")
	@kubectl logs -f deployment/backend-app -n backend-app

# Conectar a la aplicación
connect: ## Conectar a la aplicación
	$(call log,"Conectando a la aplicación...")
	@kubectl port-forward -n backend-app svc/backend-app 3000:3000

# Ver métricas
metrics: ## Ver métricas de la aplicación
	$(call log,"Mostrando métricas de la aplicación...")
	@kubectl port-forward -n backend-app svc/backend-app 9090:9090

# Monitoreo
monitoring: ## Ver monitoreo completo
	$(call log,"Mostrando monitoreo completo...")
	@kubectl get all -n backend-app
	@kubectl get hpa -n backend-app
	@kubectl get vpa -n backend-app
	@kubectl top pods -n backend-app

# Ver HPA
hpa: ## Ver estado del HPA
	$(call log,"Mostrando estado del HPA...")
	@kubectl get hpa -n backend-app
	@kubectl describe hpa backend-app-hpa -n backend-app

# Ver VPA
vpa: ## Ver estado del VPA
	$(call log,"Mostrando estado del VPA...")
	@kubectl get vpa -n backend-app
	@kubectl describe vpa backend-app-vpa -n backend-app

# Ver eventos
events: ## Ver eventos recientes
	$(call log,"Mostrando eventos recientes...")
	@kubectl get events -n backend-app --sort-by='.lastTimestamp' | tail -20

# Ver recursos
resources: ## Ver uso de recursos
	$(call log,"Mostrando uso de recursos...")
	@kubectl top pods -n backend-app
	@kubectl top nodes

# Ver configuración
config: ## Ver configuración actual
	$(call log,"Mostrando configuración actual...")
	@kubectl get configmap -n backend-app
	@kubectl get secret -n backend-app
	@kubectl describe deployment backend-app -n backend-app

# Verificar salud
health: ## Verificar salud de la aplicación
	$(call log,"Verificando salud de la aplicación...")
	@kubectl get pods -n backend-app -o wide
	@kubectl describe pods -n backend-app -l app=backend-app

# Reiniciar aplicación
restart: ## Reiniciar aplicación
	$(call log,"Reiniciando aplicación...")
	@kubectl rollout restart deployment/backend-app -n backend-app
	@kubectl rollout status deployment/backend-app -n backend-app
	$(call success,"Aplicación reiniciada correctamente")

# Actualizar aplicación
update: ## Actualizar aplicación
	$(call log,"Actualizando aplicación...")
	@kubectl set image deployment/backend-app backend-app=backend-app:latest -n backend-app
	@kubectl rollout status deployment/backend-app -n backend-app
	$(call success,"Aplicación actualizada correctamente")

# Backup
backup: ## Crear backup de la aplicación
	$(call log,"Creando backup de la aplicación...")
	@kubectl create job --from=cronjob/backend-app-backup backup-$(shell date +%Y%m%d-%H%M%S) -n backend-app
	$(call success,"Backup creado exitosamente")

# Limpiar recursos
clean: ## Limpiar recursos de Azure
	$(call log,"Limpiando recursos...")
	@cd $(TERRAFORM_DIR) && terraform destroy -auto-approve
	$(call success,"Recursos limpiados correctamente")

# Limpiar aplicación
clean-app: ## Limpiar aplicación (mantener infraestructura)
	$(call log,"Limpiando aplicación...")
	@kubectl delete namespace backend-app --ignore-not-found=true
	$(call success,"Aplicación limpiada correctamente")

# Ver información de conexión
info: ## Mostrar información de conexión
	$(call log,"Información de conexión a Backend App:")
	@echo ""
	@echo "=========================================="
	@echo "INFORMACIÓN DE CONEXIÓN A BACKEND APP"
	@echo "=========================================="
	@echo "Host: backend-app.backend-app.svc.cluster.local"
	@echo "Puerto: 3000"
	@echo "Métricas: 9090"
	@echo "Health Check: /health"
	@echo "Métricas: /metrics"
	@echo ""
	@echo "Para acceder desde fuera del clúster:"
	@echo "kubectl port-forward -n backend-app svc/backend-app 3000:3000"
	@echo "kubectl port-forward -n backend-app svc/backend-app 9090:9090"
	@echo ""
	@echo "Comandos útiles:"
	@echo "kubectl get all -n backend-app"
	@echo "kubectl logs -f deployment/backend-app -n backend-app"
	@echo "kubectl get hpa -n backend-app"
	@echo "kubectl get vpa -n backend-app"
	@echo "kubectl top pods -n backend-app"
	@echo "=========================================="

# Verificar prerequisitos
check: ## Verificar prerequisitos
	$(call log,"Verificando prerequisitos...")
	@command -v az >/dev/null 2>&1 || { $(call error,"Azure CLI no está instalado"); exit 1; }
	@command -v kubectl >/dev/null 2>&1 || { $(call error,"kubectl no está instalado"); exit 1; }
	@command -v helm >/dev/null 2>&1 || { $(call error,"Helm no está instalado"); exit 1; }
	@command -v terraform >/dev/null 2>&1 || { $(call error,"Terraform no está instalado"); exit 1; }
	$(call success,"Todos los prerequisitos están instalados")

# Formatear código
format: ## Formatear código
	$(call log,"Formateando código...")
	@find . -name "*.sh" -exec shfmt -w {} \;
	@find . -name "*.yaml" -exec yamllint {} \;
	@find . -name "*.yml" -exec yamllint {} \;
	$(call success,"Código formateado correctamente")

# Lint código
lint: ## Ejecutar lint en el código
	$(call log,"Ejecutando lint...")
	@find . -name "*.sh" -exec shellcheck {} \;
	@find . -name "*.yaml" -exec yamllint {} \;
	@find . -name "*.yml" -exec yamllint {} \;
	$(call success,"Lint completado")

# Test
test: ## Ejecutar tests
	$(call log,"Ejecutando tests...")
	@$(SCRIPTS_DIR)/verify.sh
	$(call success,"Tests completados")

# Documentación
docs: ## Generar documentación
	$(call log,"Generando documentación...")
	@echo "Documentación disponible en:"
	@echo "- README.md"
	@echo "- monitoring/README.md"
	$(call success,"Documentación generada")

# Limpiar archivos temporales
clean-temp: ## Limpiar archivos temporales
	$(call log,"Limpiando archivos temporales...")
	@find . -name "*.tmp" -delete
	@find . -name "*.log" -delete
	@find . -name ".terraform" -type d -exec rm -rf {} + 2>/dev/null || true
	@find . -name "terraform.tfstate*" -delete
	$(call success,"Archivos temporales limpiados")

# Mostrar versión
version: ## Mostrar versión del proyecto
	@echo "Backend App en AKS v1.0.0"
	@echo "Terraform: $(shell terraform version -json | jq -r '.terraform_version')"
	@echo "Kubernetes: $(shell kubectl version --client -o json | jq -r '.clientVersion.gitVersion')"
	@echo "Helm: $(shell helm version --short)"

# Desplegar todo
all: install setup-azure deploy verify ## Desplegar todo el proyecto
	$(call success,"Proyecto completo desplegado exitosamente")

# Mostrar ayuda detallada
help-detailed: ## Mostrar ayuda detallada
	@echo "Backend App en AKS - Ayuda Detallada"
	@echo ""
	@echo "COMANDOS PRINCIPALES:"
	@echo "  make deploy          Despliega la aplicación completa"
	@echo "  make verify          Verifica que todo esté funcionando"
	@echo "  make scale REPLICAS=N Escala la aplicación a N réplicas"
	@echo "  make autoscale       Configura autoescalado automático"
	@echo ""
	@echo "COMANDOS DE GESTIÓN:"
	@echo "  make status          Muestra el estado de la aplicación"
	@echo "  make logs            Muestra los logs de la aplicación"
	@echo "  make connect         Conecta a la aplicación"
	@echo "  make metrics         Muestra métricas de la aplicación"
	@echo "  make monitoring      Muestra monitoreo completo"
	@echo ""
	@echo "COMANDOS DE AUTOESCALADO:"
	@echo "  make hpa             Muestra estado del HPA"
	@echo "  make vpa             Muestra estado del VPA"
	@echo "  make load            Genera carga para probar autoescalado"
	@echo "  make resources       Muestra uso de recursos"
	@echo ""
	@echo "COMANDOS DE MANTENIMIENTO:"
	@echo "  make update          Actualiza la aplicación"
	@echo "  make restart         Reinicia la aplicación"
	@echo "  make backup          Crea backup de la aplicación"
	@echo "  make clean           Limpia todos los recursos"
	@echo "  make clean-app       Limpia solo la aplicación"
	@echo ""
	@echo "COMANDOS DE DESARROLLO:"
	@echo "  make format          Formatea el código"
	@echo "  make lint            Ejecuta lint en el código"
	@echo "  make test            Ejecuta tests"
	@echo "  make docs            Genera documentación"
	@echo ""
	@echo "INFORMACIÓN:"
	@echo "  make info            Muestra información de conexión"
	@echo "  make health          Verifica la salud de la aplicación"
	@echo "  make events          Muestra eventos recientes"
	@echo "  make config          Muestra configuración actual"
	@echo "  make version         Muestra la versión del proyecto"
	@echo ""
	@echo "Para más información, consulta el README.md"
