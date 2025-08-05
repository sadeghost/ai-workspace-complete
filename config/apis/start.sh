#!/bin/bash

# Script de démarrage API Gateway - Automatisation IA
# Optimisé pour serveur Hetzner AX41-NVMe

set -e

echo "🚀 Démarrage de l'API Gateway d'automatisation IA..."

# Vérification des variables d'environnement
if [ -z "$POSTGRES_URL" ]; then
    echo "❌ Erreur: POSTGRES_URL non définie"
    exit 1
fi

if [ -z "$REDIS_URL" ]; then
    echo "❌ Erreur: REDIS_URL non définie"
    exit 1
fi

# Attente de la disponibilité des services
echo "⏳ Attente de PostgreSQL..."
while ! python -c "
import psycopg2
import os
try:
    conn = psycopg2.connect(os.environ['POSTGRES_URL'])
    conn.close()
    print('PostgreSQL disponible')
except:
    exit(1)
" 2>/dev/null; do
    sleep 2
done

echo "⏳ Attente de Redis..."
while ! python -c "
import redis
import os
try:
    r = redis.from_url(os.environ['REDIS_URL'])
    r.ping()
    print('Redis disponible')
except:
    exit(1)
" 2>/dev/null; do
    sleep 2
done

# Migration de la base de données
echo "🔄 Migration de la base de données..."
alembic upgrade head

# Démarrage de l'API avec Uvicorn
echo "✅ Démarrage de l'API Gateway..."
exec uvicorn main:app \
    --host 0.0.0.0 \
    --port 8000 \
    --workers 4 \
    --worker-class uvicorn.workers.UvicornWorker \
    --access-log \
    --log-level info \
    --reload-dir /app \
    --no-reload

