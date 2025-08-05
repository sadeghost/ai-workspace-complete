# Dockerfile pour API Gateway personnalisé - Automatisation IA
FROM python:3.11-slim

# Métadonnées
LABEL maintainer="Manus AI"
LABEL description="API Gateway personnalisé pour écosystème d'automatisation IA"
LABEL version="1.0"

# Variables d'environnement
ENV PYTHONUNBUFFERED=1
ENV PYTHONDONTWRITEBYTECODE=1
ENV PIP_NO_CACHE_DIR=1
ENV PIP_DISABLE_PIP_VERSION_CHECK=1

# Création de l'utilisateur non-root
RUN groupadd -r apiuser && useradd -r -g apiuser apiuser

# Installation des dépendances système
RUN apt-get update && apt-get install -y \
    gcc \
    g++ \
    libpq-dev \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Création des dossiers de travail
WORKDIR /app
RUN mkdir -p /app/{logs,uploads,temp} && \
    chown -R apiuser:apiuser /app

# Installation des dépendances Python
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copie du code source
COPY --chown=apiuser:apiuser . .

# Permissions
RUN chmod +x /app/start.sh

# Exposition du port
EXPOSE 8000

# Utilisateur non-root
USER apiuser

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:8000/health || exit 1

# Commande de démarrage
CMD ["/app/start.sh"]

