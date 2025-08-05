"""
API Gateway personnalisé pour écosystème d'automatisation IA
Serveur Hetzner AX41-NVMe avec intégration n8n
Auteur: Manus AI
Version: 1.0
"""

import os
import logging
from datetime import datetime, timedelta
from typing import Optional, List, Dict, Any
import asyncio
import json

from fastapi import FastAPI, HTTPException, Depends, status, BackgroundTasks
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.trustedhost import TrustedHostMiddleware
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field
from pydantic_settings import BaseSettings
import uvicorn

# Imports pour les bases de données
import psycopg2
from sqlalchemy import create_engine, text
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker, Session
import redis.asyncio as redis

# Imports pour l'IA
import openai
from langchain.llms import OpenAI
from langchain.chains import LLMChain
from langchain.prompts import PromptTemplate

# Imports pour le monitoring
from prometheus_client import Counter, Histogram, generate_latest, CONTENT_TYPE_LATEST
import structlog

# Configuration
class Settings(BaseSettings):
    """Configuration de l'application"""
    
    # Base de données
    postgres_url: str = Field(..., env="POSTGRES_URL")
    redis_url: str = Field(..., env="REDIS_URL")
    
    # Sécurité
    api_secret_key: str = Field(..., env="API_SECRET_KEY")
    
    # IA
    openai_api_key: Optional[str] = Field(None, env="OPENAI_API_KEY")
    
    # Configuration
    environment: str = Field("production", env="ENVIRONMENT")
    debug: bool = Field(False, env="DEBUG_MODE")
    
    class Config:
        env_file = ".env"

settings = Settings()

# Configuration des logs
structlog.configure(
    processors=[
        structlog.stdlib.filter_by_level,
        structlog.stdlib.add_logger_name,
        structlog.stdlib.add_log_level,
        structlog.stdlib.PositionalArgumentsFormatter(),
        structlog.processors.TimeStamper(fmt="iso"),
        structlog.processors.StackInfoRenderer(),
        structlog.processors.format_exc_info,
        structlog.processors.UnicodeDecoder(),
        structlog.processors.JSONRenderer()
    ],
    context_class=dict,
    logger_factory=structlog.stdlib.LoggerFactory(),
    wrapper_class=structlog.stdlib.BoundLogger,
    cache_logger_on_first_use=True,
)

logger = structlog.get_logger()

# Métriques Prometheus
REQUEST_COUNT = Counter('api_requests_total', 'Total API requests', ['method', 'endpoint', 'status'])
REQUEST_DURATION = Histogram('api_request_duration_seconds', 'API request duration')

# Configuration FastAPI
app = FastAPI(
    title="AI Workspace API Gateway",
    description="API Gateway personnalisé pour écosystème d'automatisation IA",
    version="1.0.0",
    docs_url="/docs" if settings.debug else None,
    redoc_url="/redoc" if settings.debug else None,
)

# Middleware CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Middleware de sécurité
app.add_middleware(
    TrustedHostMiddleware,
    allowed_hosts=["*"] if settings.debug else ["localhost", "127.0.0.1", "api.votre-domaine.com"]
)

# Configuration des bases de données
engine = create_engine(settings.postgres_url, pool_pre_ping=True, pool_recycle=300)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

# Pool Redis
redis_pool = None

async def get_redis():
    """Obtenir une connexion Redis"""
    global redis_pool
    if redis_pool is None:
        redis_pool = redis.from_url(settings.redis_url, decode_responses=True)
    return redis_pool

def get_db():
    """Obtenir une session de base de données"""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

# Modèles Pydantic
class HealthResponse(BaseModel):
    """Réponse de santé de l'API"""
    status: str
    timestamp: datetime
    version: str
    services: Dict[str, str]

class AIRequest(BaseModel):
    """Requête IA générique"""
    prompt: str = Field(..., description="Prompt pour l'IA")
    model: str = Field("gpt-3.5-turbo", description="Modèle IA à utiliser")
    max_tokens: int = Field(1000, description="Nombre maximum de tokens")
    temperature: float = Field(0.7, description="Température de génération")

class AIResponse(BaseModel):
    """Réponse IA générique"""
    response: str
    model: str
    tokens_used: int
    processing_time: float

class WorkflowTrigger(BaseModel):
    """Déclencheur de workflow n8n"""
    workflow_id: str = Field(..., description="ID du workflow n8n")
    data: Dict[str, Any] = Field({}, description="Données à envoyer au workflow")

class DataQuery(BaseModel):
    """Requête de données"""
    query: str = Field(..., description="Requête SQL ou NoSQL")
    parameters: Dict[str, Any] = Field({}, description="Paramètres de la requête")

# Sécurité
security = HTTPBearer()

async def verify_token(credentials: HTTPAuthorizationCredentials = Depends(security)):
    """Vérifier le token d'authentification"""
    if credentials.credentials != settings.api_secret_key:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token d'authentification invalide"
        )
    return credentials.credentials

# Middleware de métriques
@app.middleware("http")
async def metrics_middleware(request, call_next):
    """Middleware pour collecter les métriques"""
    start_time = datetime.now()
    
    response = await call_next(request)
    
    duration = (datetime.now() - start_time).total_seconds()
    REQUEST_DURATION.observe(duration)
    REQUEST_COUNT.labels(
        method=request.method,
        endpoint=request.url.path,
        status=response.status_code
    ).inc()
    
    return response

# Routes de base
@app.get("/health", response_model=HealthResponse)
async def health_check():
    """Vérification de santé de l'API"""
    services = {}
    
    # Test PostgreSQL
    try:
        db = next(get_db())
        db.execute(text("SELECT 1"))
        services["postgresql"] = "healthy"
    except Exception as e:
        services["postgresql"] = f"unhealthy: {str(e)}"
    
    # Test Redis
    try:
        redis_client = await get_redis()
        await redis_client.ping()
        services["redis"] = "healthy"
    except Exception as e:
        services["redis"] = f"unhealthy: {str(e)}"
    
    # Test OpenAI (si configuré)
    if settings.openai_api_key:
        try:
            openai.api_key = settings.openai_api_key
            # Test simple sans consommer de tokens
            services["openai"] = "configured"
        except Exception as e:
            services["openai"] = f"error: {str(e)}"
    else:
        services["openai"] = "not_configured"
    
    return HealthResponse(
        status="healthy" if all("healthy" in status for status in services.values()) else "degraded",
        timestamp=datetime.now(),
        version="1.0.0",
        services=services
    )

@app.get("/metrics")
async def metrics():
    """Endpoint pour les métriques Prometheus"""
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)

# Routes IA
@app.post("/api/ai/generate", response_model=AIResponse)
async def generate_ai_response(
    request: AIRequest,
    token: str = Depends(verify_token)
):
    """Générer une réponse IA"""
    if not settings.openai_api_key:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Service IA non configuré"
        )
    
    start_time = datetime.now()
    
    try:
        openai.api_key = settings.openai_api_key
        
        response = await openai.ChatCompletion.acreate(
            model=request.model,
            messages=[{"role": "user", "content": request.prompt}],
            max_tokens=request.max_tokens,
            temperature=request.temperature
        )
        
        processing_time = (datetime.now() - start_time).total_seconds()
        
        return AIResponse(
            response=response.choices[0].message.content,
            model=request.model,
            tokens_used=response.usage.total_tokens,
            processing_time=processing_time
        )
        
    except Exception as e:
        logger.error("Erreur génération IA", error=str(e))
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Erreur lors de la génération IA: {str(e)}"
        )

# Routes de données
@app.post("/api/data/query")
async def execute_query(
    request: DataQuery,
    token: str = Depends(verify_token),
    db: Session = Depends(get_db)
):
    """Exécuter une requête de données"""
    try:
        # Validation basique de sécurité
        forbidden_keywords = ["DROP", "DELETE", "UPDATE", "INSERT", "ALTER", "CREATE"]
        if any(keyword in request.query.upper() for keyword in forbidden_keywords):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Requête non autorisée"
            )
        
        result = db.execute(text(request.query), request.parameters)
        
        # Conversion du résultat en format JSON
        if result.returns_rows:
            columns = result.keys()
            rows = result.fetchall()
            data = [dict(zip(columns, row)) for row in rows]
        else:
            data = {"affected_rows": result.rowcount}
        
        return {"success": True, "data": data}
        
    except Exception as e:
        logger.error("Erreur requête données", error=str(e))
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Erreur lors de l'exécution de la requête: {str(e)}"
        )

# Routes de cache
@app.get("/api/cache/{key}")
async def get_cache(key: str, token: str = Depends(verify_token)):
    """Récupérer une valeur du cache"""
    try:
        redis_client = await get_redis()
        value = await redis_client.get(key)
        
        if value is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Clé non trouvée dans le cache"
            )
        
        return {"key": key, "value": json.loads(value)}
        
    except json.JSONDecodeError:
        return {"key": key, "value": value}
    except Exception as e:
        logger.error("Erreur cache", error=str(e))
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Erreur lors de l'accès au cache: {str(e)}"
        )

@app.post("/api/cache/{key}")
async def set_cache(
    key: str,
    value: Dict[str, Any],
    ttl: int = 3600,
    token: str = Depends(verify_token)
):
    """Définir une valeur dans le cache"""
    try:
        redis_client = await get_redis()
        await redis_client.setex(key, ttl, json.dumps(value))
        
        return {"success": True, "key": key, "ttl": ttl}
        
    except Exception as e:
        logger.error("Erreur cache", error=str(e))
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Erreur lors de la mise en cache: {str(e)}"
        )

# Routes utilitaires
@app.post("/api/utils/webhook")
async def webhook_handler(data: Dict[str, Any]):
    """Gestionnaire de webhook générique"""
    logger.info("Webhook reçu", data=data)
    
    # Traitement du webhook selon le type
    webhook_type = data.get("type", "unknown")
    
    if webhook_type == "n8n_workflow":
        # Traitement spécifique pour n8n
        return {"status": "processed", "type": "n8n_workflow"}
    
    return {"status": "received", "type": webhook_type}

@app.get("/api/utils/system-info")
async def system_info(token: str = Depends(verify_token)):
    """Informations système"""
    import psutil
    import platform
    
    return {
        "platform": platform.platform(),
        "cpu_count": psutil.cpu_count(),
        "memory": {
            "total": psutil.virtual_memory().total,
            "available": psutil.virtual_memory().available,
            "percent": psutil.virtual_memory().percent
        },
        "disk": {
            "total": psutil.disk_usage('/').total,
            "free": psutil.disk_usage('/').free,
            "percent": psutil.disk_usage('/').percent
        }
    }

# Gestionnaire d'erreurs global
@app.exception_handler(Exception)
async def global_exception_handler(request, exc):
    """Gestionnaire d'erreurs global"""
    logger.error("Erreur non gérée", error=str(exc), path=request.url.path)
    
    return JSONResponse(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        content={
            "error": "Erreur interne du serveur",
            "detail": str(exc) if settings.debug else "Une erreur inattendue s'est produite"
        }
    )

# Événements de démarrage et d'arrêt
@app.on_event("startup")
async def startup_event():
    """Événements de démarrage"""
    logger.info("Démarrage de l'API Gateway AI Workspace")
    
    # Test des connexions
    try:
        # Test PostgreSQL
        db = next(get_db())
        db.execute(text("SELECT 1"))
        logger.info("Connexion PostgreSQL établie")
        
        # Test Redis
        redis_client = await get_redis()
        await redis_client.ping()
        logger.info("Connexion Redis établie")
        
    except Exception as e:
        logger.error("Erreur lors de l'initialisation", error=str(e))

@app.on_event("shutdown")
async def shutdown_event():
    """Événements d'arrêt"""
    logger.info("Arrêt de l'API Gateway AI Workspace")
    
    # Fermeture des connexions
    if redis_pool:
        await redis_pool.close()

if __name__ == "__main__":
    uvicorn.run(
        "main:app",
        host="0.0.0.0",
        port=8000,
        workers=4,
        log_level="info" if not settings.debug else "debug",
        reload=settings.debug
    )

