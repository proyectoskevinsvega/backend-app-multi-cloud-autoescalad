package main

import (
	"log"
	"net/http"
	"os"
	"strconv"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/prometheus/client_golang/prometheus"
	"github.com/prometheus/client_golang/prometheus/promhttp"
)

// Métricas de Prometheus
var (
	httpRequestsTotal = prometheus.NewCounterVec(
		prometheus.CounterOpts{
			Name: "backend_app_http_requests_total",
			Help: "Total number of HTTP requests",
		},
		[]string{"method", "endpoint", "status"},
	)

	httpRequestDuration = prometheus.NewHistogramVec(
		prometheus.HistogramOpts{
			Name:    "backend_app_request_duration_seconds",
			Help:    "HTTP request duration in seconds",
			Buckets: prometheus.DefBuckets,
		},
		[]string{"method", "endpoint"},
	)

	activeConnections = prometheus.NewGauge(
		prometheus.GaugeOpts{
			Name: "backend_app_connections_active",
			Help: "Number of active connections",
		},
	)

	databaseQueryDuration = prometheus.NewHistogramVec(
		prometheus.HistogramOpts{
			Name:    "backend_app_database_query_duration_seconds",
			Help:    "Database query duration in seconds",
			Buckets: prometheus.DefBuckets,
		},
		[]string{"operation"},
	)

	redisOperationDuration = prometheus.NewHistogramVec(
		prometheus.HistogramOpts{
			Name:    "backend_app_redis_operation_duration_seconds",
			Help:    "Redis operation duration in seconds",
			Buckets: prometheus.DefBuckets,
		},
		[]string{"operation"},
	)
)

func init() {
	// Registrar métricas
	prometheus.MustRegister(httpRequestsTotal)
	prometheus.MustRegister(httpRequestDuration)
	prometheus.MustRegister(activeConnections)
	prometheus.MustRegister(databaseQueryDuration)
	prometheus.MustRegister(redisOperationDuration)
}

// Middleware para métricas
func metricsMiddleware() gin.HandlerFunc {
	return func(c *gin.Context) {
		start := time.Now()
		
		// Incrementar conexiones activas
		activeConnections.Inc()
		defer activeConnections.Dec()

		// Procesar request
		c.Next()

		// Registrar métricas
		duration := time.Since(start).Seconds()
		status := strconv.Itoa(c.Writer.Status())
		
		httpRequestsTotal.WithLabelValues(c.Request.Method, c.FullPath(), status).Inc()
		httpRequestDuration.WithLabelValues(c.Request.Method, c.FullPath()).Observe(duration)
	}
}

// Middleware para simular carga de trabajo
func workloadMiddleware() gin.HandlerFunc {
	return func(c *gin.Context) {
		// Simular procesamiento de base de datos
		start := time.Now()
		time.Sleep(time.Millisecond * 10) // Simular query de DB
		databaseQueryDuration.WithLabelValues("select").Observe(time.Since(start).Seconds())

		// Simular operación de Redis
		start = time.Now()
		time.Sleep(time.Millisecond * 5) // Simular operación de Redis
		redisOperationDuration.WithLabelValues("get").Observe(time.Since(start).Seconds())

		c.Next()
	}
}

// Handler para health check
func healthHandler(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{
		"status":    "healthy",
		"timestamp": time.Now().Unix(),
		"version":   "1.0.0",
		"service":   "backend-app",
	})
}

// Handler para endpoint principal
func helloHandler(c *gin.Context) {
	name := c.DefaultQuery("name", "World")
	
	// Simular carga variable basada en el parámetro
	if name == "heavy" {
		time.Sleep(time.Millisecond * 100) // Simular carga pesada
	}
	
	c.JSON(http.StatusOK, gin.H{
		"message":   "Hello " + name + "!",
		"timestamp": time.Now().Unix(),
		"service":   "backend-app",
		"version":   "1.0.0",
	})
}

// Handler para endpoint de carga
func loadHandler(c *gin.Context) {
	// Simular carga de trabajo
	time.Sleep(time.Millisecond * 50)
	
	c.JSON(http.StatusOK, gin.H{
		"message":   "Load test endpoint",
		"timestamp": time.Now().Unix(),
		"service":   "backend-app",
		"version":   "1.0.0",
	})
}

// Handler para endpoint de información del pod
func infoHandler(c *gin.Context) {
	hostname, _ := os.Hostname()
	
	c.JSON(http.StatusOK, gin.H{
		"hostname":  hostname,
		"timestamp": time.Now().Unix(),
		"service":   "backend-app",
		"version":   "1.0.0",
		"pod":       os.Getenv("HOSTNAME"),
	})
}

// Handler para endpoint de métricas de la aplicación
func appMetricsHandler(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{
		"active_connections": activeConnections,
		"timestamp":          time.Now().Unix(),
		"service":            "backend-app",
		"version":            "1.0.0",
	})
}

func main() {
	// Configurar Gin
	gin.SetMode(gin.ReleaseMode)
	r := gin.New()
	
	// Middleware
	r.Use(gin.Logger())
	r.Use(gin.Recovery())
	r.Use(metricsMiddleware())
	r.Use(workloadMiddleware())

	// Rutas
	r.GET("/health", healthHandler)
	r.GET("/", helloHandler)
	r.GET("/hello", helloHandler)
	r.GET("/load", loadHandler)
	r.GET("/info", infoHandler)
	r.GET("/app-metrics", appMetricsHandler)
	
	// Endpoint de métricas de Prometheus
	r.GET("/metrics", gin.WrapH(promhttp.Handler()))

	// Obtener puerto de las variables de entorno
	port := os.Getenv("PORT")
	if port == "" {
		port = "3000"
	}

	// Log de inicio
	log.Printf("Backend App iniciando en puerto %s", port)
	log.Printf("Health check: http://localhost:%s/health", port)
	log.Printf("Métricas: http://localhost:%s/metrics", port)
	log.Printf("Info del pod: http://localhost:%s/info", port)

	// Iniciar servidor
	if err := r.Run(":" + port); err != nil {
		log.Fatal("Error iniciando servidor:", err)
	}
}
