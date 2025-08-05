#!/bin/bash

# Script de déploiement des services - AI Workspace
# Serveur Hetzner AX41-NVMe avec Docker Compose
# Auteur: Manus AI
# Version: 1.0

set -euo pipefail

# Couleurs pour l'affichage
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Variables
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
DOCKER_DIR="$PROJECT_DIR/docker"
ENV_FILE="$DOCKER_DIR/.env"
COMPOSE_FILE="$DOCKER_DIR/docker-compose.yml"

# Fonctions utilitaires
log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1"
}

error() {
    echo -e "${RED}[ERREUR]${NC} $1"
    exit 1
}

warning() {
    echo -e "${YELLOW}[ATTENTION]${NC} $1"
}

info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

# Vérification des prérequis
check_prerequisites() {
    log "🔍 Vérification des prérequis de déploiement..."
    
    # Vérification de Docker
    if ! command -v docker &> /dev/null; then
        error "Docker n'est pas installé. Exécutez d'abord install.sh"
    fi
    
    # Vérification de Docker Compose
    if ! docker compose version &> /dev/null; then
        error "Docker Compose n'est pas disponible"
    fi
    
    # Vérification des fichiers de configuration
    if [[ ! -f "$COMPOSE_FILE" ]]; then
        error "Fichier docker-compose.yml introuvable: $COMPOSE_FILE"
    fi
    
    # Vérification du fichier .env
    if [[ ! -f "$ENV_FILE" ]]; then
        warning "Fichier .env introuvable. Création à partir du template..."
        if [[ -f "$DOCKER_DIR/.env.example" ]]; then
            cp "$DOCKER_DIR/.env.example" "$ENV_FILE"
            warning "Veuillez configurer le fichier .env avant de continuer"
            warning "Éditez: $ENV_FILE"
            read -p "Appuyez sur Entrée après avoir configuré le fichier .env..."
        else
            error "Template .env.example introuvable"
        fi
    fi
    
    log "✅ Prérequis validés"
}

# Génération de mots de passe sécurisés
generate_passwords() {
    log "🔐 Génération de mots de passe sécurisés..."
    
    # Fonction pour générer un mot de passe
    generate_password() {
        openssl rand -base64 32 | tr -d "=+/" | cut -c1-25
    }
    
    # Vérification si les mots de passe existent déjà
    if grep -q "VotreMotDePasse" "$ENV_FILE"; then
        warning "Mots de passe par défaut détectés. Génération de nouveaux mots de passe..."
        
        # Sauvegarde du fichier original
        cp "$ENV_FILE" "$ENV_FILE.backup.$(date +%Y%m%d_%H%M%S)"
        
        # Génération et remplacement des mots de passe
        POSTGRES_PASS=$(generate_password)
        REDIS_PASS=$(generate_password)
        N8N_PASS=$(generate_password)
        N8N_ENCRYPTION=$(generate_password)
        JUPYTER_TOKEN=$(generate_password)
        API_SECRET=$(generate_password)
        GRAFANA_PASS=$(generate_password)
        
        sed -i "s/VotreMotDePassePostgreSQL_Securise_2025!/$POSTGRES_PASS/g" "$ENV_FILE"
        sed -i "s/VotreMotDePasseRedis_Securise_2025!/$REDIS_PASS/g" "$ENV_FILE"
        sed -i "s/VotreMotDePasseN8N_Securise_2025!/$N8N_PASS/g" "$ENV_FILE"
        sed -i "s/VotreCleDeChiffrementN8N_32chars!/$N8N_ENCRYPTION/g" "$ENV_FILE"
        sed -i "s/VotreTokenJupyter_Securise_2025!/$JUPYTER_TOKEN/g" "$ENV_FILE"
        sed -i "s/VotreCleSecreteAPI_Securise_2025!/$API_SECRET/g" "$ENV_FILE"
        sed -i "s/VotreMotDePasseGrafana_Securise_2025!/$GRAFANA_PASS/g" "$ENV_FILE"
        
        log "✅ Nouveaux mots de passe générés et configurés"
        info "Sauvegarde du fichier original: $ENV_FILE.backup.*"
    else
        log "✅ Mots de passe personnalisés détectés"
    fi
}

# Validation de la configuration
validate_configuration() {
    log "✅ Validation de la configuration..."
    
    # Source du fichier .env
    source "$ENV_FILE"
    
    # Vérification des variables critiques
    required_vars=(
        "POSTGRES_PASSWORD"
        "REDIS_PASSWORD"
        "N8N_PASSWORD"
        "N8N_ENCRYPTION_KEY"
        "JUPYTER_TOKEN"
        "API_SECRET_KEY"
        "GRAFANA_PASSWORD"
    )
    
    for var in "${required_vars[@]}"; do
        if [[ -z "${!var:-}" ]]; then
            error "Variable d'environnement manquante: $var"
        fi
    done
    
    # Vérification de la longueur des clés de sécurité
    if [[ ${#N8N_ENCRYPTION_KEY} -lt 16 ]]; then
        error "N8N_ENCRYPTION_KEY doit contenir au moins 16 caractères"
    fi
    
    if [[ ${#API_SECRET_KEY} -lt 16 ]]; then
        error "API_SECRET_KEY doit contenir au moins 16 caractères"
    fi
    
    log "✅ Configuration validée"
}

# Préparation des volumes et permissions
prepare_volumes() {
    log "📁 Préparation des volumes et permissions..."
    
    # Création des dossiers de données s'ils n'existent pas
    mkdir -p "$PROJECT_DIR/data"/{n8n,postgres,redis,uploads,jupyter}
    mkdir -p "$PROJECT_DIR/logs"/{nginx,postgres,redis,n8n,jupyter,api,grafana,prometheus,portainer}
    
    # Permissions spécifiques pour les services
    sudo chown -R 1000:1000 "$PROJECT_DIR/data/n8n"
    sudo chown -R 999:999 "$PROJECT_DIR/data/postgres"
    sudo chown -R 999:999 "$PROJECT_DIR/data/redis"
    sudo chown -R 1000:1000 "$PROJECT_DIR/data/jupyter"
    
    # Permissions pour les logs
    sudo chmod -R 755 "$PROJECT_DIR/logs"
    
    log "✅ Volumes et permissions préparés"
}

# Construction des images personnalisées
build_custom_images() {
    log "🔨 Construction des images personnalisées..."
    
    cd "$DOCKER_DIR"
    
    # Construction de l'API Gateway
    if [[ -f "../config/apis/Dockerfile" ]]; then
        log "Construction de l'image API Gateway..."
        docker build -t ai-workspace/api-gateway:latest ../config/apis/
    fi
    
    log "✅ Images personnalisées construites"
}

# Déploiement des services
deploy_services() {
    log "🚀 Déploiement des services..."
    
    cd "$DOCKER_DIR"
    
    # Arrêt des services existants
    if docker compose ps -q &> /dev/null; then
        log "Arrêt des services existants..."
        docker compose down
    fi
    
    # Nettoyage des images orphelines
    docker image prune -f
    
    # Démarrage des services de base en premier
    log "Démarrage des services de base (PostgreSQL, Redis)..."
    docker compose up -d postgres redis
    
    # Attente que les services de base soient prêts
    log "Attente de la disponibilité des services de base..."
    sleep 30
    
    # Vérification de la santé des services de base
    for i in {1..30}; do
        if docker compose exec postgres pg_isready -U "${POSTGRES_USER:-ai_admin}" &> /dev/null; then
            log "✅ PostgreSQL prêt"
            break
        fi
        if [[ $i -eq 30 ]]; then
            error "PostgreSQL n'est pas prêt après 5 minutes"
        fi
        sleep 10
    done
    
    for i in {1..30}; do
        if docker compose exec redis redis-cli ping &> /dev/null; then
            log "✅ Redis prêt"
            break
        fi
        if [[ $i -eq 30 ]]; then
            error "Redis n'est pas prêt après 5 minutes"
        fi
        sleep 10
    done
    
    # Démarrage des services applicatifs
    log "Démarrage des services applicatifs..."
    docker compose up -d n8n jupyter api_gateway
    
    # Attente des services applicatifs
    sleep 20
    
    # Démarrage des services de monitoring
    log "Démarrage des services de monitoring..."
    docker compose up -d prometheus grafana portainer
    
    # Attente des services de monitoring
    sleep 15
    
    # Démarrage des exporters de métriques
    log "Démarrage des exporters de métriques..."
    docker compose up -d node_exporter cadvisor
    
    # Démarrage final de Nginx
    log "Démarrage du reverse proxy Nginx..."
    docker compose up -d nginx
    
    log "✅ Tous les services déployés"
}

# Vérification de l'état des services
check_services_health() {
    log "🏥 Vérification de l'état des services..."
    
    cd "$DOCKER_DIR"
    
    # Attente que tous les services soient prêts
    sleep 30
    
    # Liste des services à vérifier
    services=(
        "postgres:5432"
        "redis:6379"
        "n8n:5678"
        "jupyter:8888"
        "grafana:3000"
        "prometheus:9090"
        "portainer:9000"
    )
    
    all_healthy=true
    
    for service in "${services[@]}"; do
        service_name="${service%:*}"
        service_port="${service#*:}"
        
        if docker compose ps "$service_name" | grep -q "Up"; then
            log "✅ $service_name: En cours d'exécution"
        else
            error "❌ $service_name: Arrêté ou en erreur"
            all_healthy=false
        fi
    done
    
    if $all_healthy; then
        log "✅ Tous les services sont en cours d'exécution"
    else
        warning "Certains services présentent des problèmes"
    fi
    
    # Affichage de l'état détaillé
    info "État détaillé des conteneurs:"
    docker compose ps
}

# Configuration post-déploiement
post_deployment_config() {
    log "⚙️ Configuration post-déploiement..."
    
    # Attente supplémentaire pour s'assurer que tous les services sont prêts
    sleep 60
    
    # Configuration de la base de données n8n si nécessaire
    log "Vérification de la base de données n8n..."
    cd "$DOCKER_DIR"
    
    # Création des extensions PostgreSQL si nécessaire
    docker compose exec postgres psql -U "${POSTGRES_USER:-ai_admin}" -d "${POSTGRES_DB:-ai_workspace}" -c "CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\";" || true
    docker compose exec postgres psql -U "${POSTGRES_USER:-ai_admin}" -d "${POSTGRES_DB:-ai_workspace}" -c "CREATE EXTENSION IF NOT EXISTS \"pg_stat_statements\";" || true
    
    log "✅ Configuration post-déploiement terminée"
}

# Affichage des informations d'accès
display_access_info() {
    log "📋 Informations d'accès aux services"
    
    source "$ENV_FILE"
    
    echo ""
    echo "=== SERVICES DÉPLOYÉS ==="
    echo ""
    echo "🔧 n8n (Automatisation):"
    echo "   URL: http://localhost:5678"
    echo "   Utilisateur: ${N8N_USER:-admin}"
    echo "   Mot de passe: [Voir fichier .env]"
    echo ""
    echo "📊 Grafana (Monitoring):"
    echo "   URL: http://localhost:3000"
    echo "   Utilisateur: ${GRAFANA_USER:-admin}"
    echo "   Mot de passe: [Voir fichier .env]"
    echo ""
    echo "🐍 Jupyter Lab (Développement):"
    echo "   URL: http://localhost:8888"
    echo "   Token: [Voir fichier .env]"
    echo ""
    echo "🐳 Portainer (Gestion Docker):"
    echo "   URL: http://localhost:9000"
    echo ""
    echo "📈 Prometheus (Métriques):"
    echo "   URL: http://localhost:9090"
    echo ""
    echo "🗄️ PostgreSQL:"
    echo "   Host: localhost:5432"
    echo "   Base: ${POSTGRES_DB:-ai_workspace}"
    echo "   Utilisateur: ${POSTGRES_USER:-ai_admin}"
    echo ""
    echo "⚡ Redis:"
    echo "   Host: localhost:6379"
    echo ""
    echo "=== FICHIERS IMPORTANTS ==="
    echo "Configuration: $ENV_FILE"
    echo "Logs: $PROJECT_DIR/logs/"
    echo "Données: $PROJECT_DIR/data/"
    echo ""
    echo "=== COMMANDES UTILES ==="
    echo "Voir les logs: docker compose logs -f [service]"
    echo "Redémarrer un service: docker compose restart [service]"
    echo "Arrêter tous les services: docker compose down"
    echo "Mise à jour: docker compose pull && docker compose up -d"
    echo ""
}

# Fonction principale
main() {
    log "🚀 Début du déploiement AI Workspace"
    
    check_prerequisites
    generate_passwords
    validate_configuration
    prepare_volumes
    build_custom_images
    deploy_services
    check_services_health
    post_deployment_config
    display_access_info
    
    log "✅ Déploiement terminé avec succès!"
    log ""
    log "🎉 Votre écosystème d'automatisation IA est maintenant opérationnel!"
    log "📖 Consultez la documentation pour configurer vos premiers workflows"
}

# Gestion des erreurs
trap 'error "Erreur lors du déploiement à la ligne $LINENO"' ERR

# Exécution du script principal
main "$@"

