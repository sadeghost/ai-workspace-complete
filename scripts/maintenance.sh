#!/bin/bash

# Script de maintenance - AI Workspace
# Serveur Hetzner AX41-NVMe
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
BACKUP_DIR="/opt/ai-workspace-backup"
LOG_FILE="/var/log/ai-workspace-maintenance.log"

# Fonctions utilitaires
log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1" | tee -a "$LOG_FILE"
}

error() {
    echo -e "${RED}[ERREUR]${NC} $1" | tee -a "$LOG_FILE"
    exit 1
}

warning() {
    echo -e "${YELLOW}[ATTENTION]${NC} $1" | tee -a "$LOG_FILE"
}

info() {
    echo -e "${BLUE}[INFO]${NC} $1" | tee -a "$LOG_FILE"
}

# Affichage de l'aide
show_help() {
    echo "Script de maintenance AI Workspace"
    echo ""
    echo "Usage: $0 [OPTION]"
    echo ""
    echo "Options:"
    echo "  status      Afficher l'état des services"
    echo "  health      Vérification complète de santé"
    echo "  backup      Effectuer une sauvegarde complète"
    echo "  restore     Restaurer depuis une sauvegarde"
    echo "  update      Mettre à jour les services"
    echo "  cleanup     Nettoyer les ressources inutilisées"
    echo "  logs        Afficher les logs récents"
    echo "  restart     Redémarrer tous les services"
    echo "  monitor     Monitoring en temps réel"
    echo "  optimize    Optimiser les performances"
    echo "  security    Vérification de sécurité"
    echo "  help        Afficher cette aide"
    echo ""
}

# Vérification de l'état des services
check_status() {
    log "📊 Vérification de l'état des services..."
    
    cd "$DOCKER_DIR"
    
    echo ""
    echo "=== ÉTAT DES CONTENEURS ==="
    docker compose ps
    
    echo ""
    echo "=== UTILISATION DES RESSOURCES ==="
    docker stats --no-stream --format "table {{.Container}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}\t{{.NetIO}}\t{{.BlockIO}}"
    
    echo ""
    echo "=== VOLUMES DOCKER ==="
    docker volume ls | grep ai-workspace
    
    echo ""
    echo "=== ESPACE DISQUE ==="
    df -h /
    echo ""
    du -sh "$PROJECT_DIR"/{data,logs}
}

# Vérification complète de santé
health_check() {
    log "🏥 Vérification complète de santé du système..."
    
    cd "$DOCKER_DIR"
    
    # Vérification des services Docker
    services=("postgres" "redis" "n8n" "jupyter" "grafana" "prometheus" "portainer" "nginx")
    failed_services=()
    
    for service in "${services[@]}"; do
        if docker compose ps "$service" | grep -q "Up"; then
            log "✅ $service: Opérationnel"
        else
            warning "❌ $service: Problème détecté"
            failed_services+=("$service")
        fi
    done
    
    # Vérification de la connectivité des bases de données
    log "Vérification de PostgreSQL..."
    if docker compose exec postgres pg_isready -U ai_admin &> /dev/null; then
        log "✅ PostgreSQL: Connectivité OK"
    else
        warning "❌ PostgreSQL: Problème de connectivité"
    fi
    
    log "Vérification de Redis..."
    if docker compose exec redis redis-cli ping &> /dev/null; then
        log "✅ Redis: Connectivité OK"
    else
        warning "❌ Redis: Problème de connectivité"
    fi
    
    # Vérification de l'espace disque
    disk_usage=$(df / | awk 'NR==2 {print $5}' | sed 's/%//')
    if [[ $disk_usage -gt 85 ]]; then
        warning "⚠️ Espace disque critique: ${disk_usage}%"
    else
        log "✅ Espace disque: ${disk_usage}% utilisé"
    fi
    
    # Vérification de la mémoire
    mem_usage=$(free | awk 'NR==2{printf "%.0f", $3*100/$2}')
    if [[ $mem_usage -gt 90 ]]; then
        warning "⚠️ Utilisation mémoire élevée: ${mem_usage}%"
    else
        log "✅ Utilisation mémoire: ${mem_usage}%"
    fi
    
    # Résumé
    if [[ ${#failed_services[@]} -eq 0 ]]; then
        log "✅ Tous les services sont opérationnels"
    else
        warning "Services en échec: ${failed_services[*]}"
    fi
}

# Sauvegarde complète
backup_system() {
    log "💾 Début de la sauvegarde complète..."
    
    DATE=$(date +%Y%m%d_%H%M%S)
    BACKUP_PATH="$BACKUP_DIR/$DATE"
    
    mkdir -p "$BACKUP_PATH"
    
    cd "$DOCKER_DIR"
    
    # Sauvegarde des volumes Docker
    log "Sauvegarde des volumes Docker..."
    docker run --rm -v ai-workspace_postgres_data:/data -v "$BACKUP_PATH":/backup alpine tar czf /backup/postgres_data.tar.gz -C /data .
    docker run --rm -v ai-workspace_n8n_data:/data -v "$BACKUP_PATH":/backup alpine tar czf /backup/n8n_data.tar.gz -C /data .
    docker run --rm -v ai-workspace_redis_data:/data -v "$BACKUP_PATH":/backup alpine tar czf /backup/redis_data.tar.gz -C /data .
    docker run --rm -v ai-workspace_jupyter_data:/data -v "$BACKUP_PATH":/backup alpine tar czf /backup/jupyter_data.tar.gz -C /data .
    docker run --rm -v ai-workspace_grafana_data:/data -v "$BACKUP_PATH":/backup alpine tar czf /backup/grafana_data.tar.gz -C /data .
    docker run --rm -v ai-workspace_prometheus_data:/data -v "$BACKUP_PATH":/backup alpine tar czf /backup/prometheus_data.tar.gz -C /data .
    
    # Dump PostgreSQL
    log "Dump de la base de données PostgreSQL..."
    docker compose exec postgres pg_dumpall -U ai_admin > "$BACKUP_PATH/postgres_dump.sql"
    
    # Sauvegarde de la configuration
    log "Sauvegarde de la configuration..."
    tar czf "$BACKUP_PATH/config.tar.gz" -C "$PROJECT_DIR" config docker
    
    # Sauvegarde des logs récents
    log "Sauvegarde des logs récents..."
    tar czf "$BACKUP_PATH/logs.tar.gz" -C "$PROJECT_DIR" logs
    
    # Création d'un fichier de métadonnées
    cat > "$BACKUP_PATH/metadata.txt" << EOF
Sauvegarde AI Workspace
Date: $(date)
Serveur: $(hostname)
Version Docker: $(docker --version)
Services sauvegardés: postgres, redis, n8n, jupyter, grafana, prometheus
Taille totale: $(du -sh "$BACKUP_PATH" | cut -f1)
EOF
    
    # Nettoyage des anciennes sauvegardes (garde les 30 dernières)
    log "Nettoyage des anciennes sauvegardes..."
    find "$BACKUP_DIR" -type d -name "20*" | sort | head -n -30 | xargs rm -rf
    
    log "✅ Sauvegarde terminée: $BACKUP_PATH"
    log "Taille: $(du -sh "$BACKUP_PATH" | cut -f1)"
}

# Restauration depuis une sauvegarde
restore_system() {
    log "🔄 Restauration du système..."
    
    # Liste des sauvegardes disponibles
    echo "Sauvegardes disponibles:"
    ls -la "$BACKUP_DIR" | grep "^d" | grep "20" | awk '{print $9}' | sort -r | head -10
    
    read -p "Entrez le nom de la sauvegarde à restaurer (YYYYMMDD_HHMMSS): " backup_name
    
    RESTORE_PATH="$BACKUP_DIR/$backup_name"
    
    if [[ ! -d "$RESTORE_PATH" ]]; then
        error "Sauvegarde introuvable: $RESTORE_PATH"
    fi
    
    warning "⚠️ Cette opération va écraser les données actuelles!"
    read -p "Êtes-vous sûr de vouloir continuer? (yes/no): " confirm
    
    if [[ "$confirm" != "yes" ]]; then
        log "Restauration annulée"
        exit 0
    fi
    
    cd "$DOCKER_DIR"
    
    # Arrêt des services
    log "Arrêt des services..."
    docker compose down
    
    # Restauration des volumes
    log "Restauration des volumes..."
    docker run --rm -v ai-workspace_postgres_data:/data -v "$RESTORE_PATH":/backup alpine tar xzf /backup/postgres_data.tar.gz -C /data
    docker run --rm -v ai-workspace_n8n_data:/data -v "$RESTORE_PATH":/backup alpine tar xzf /backup/n8n_data.tar.gz -C /data
    docker run --rm -v ai-workspace_redis_data:/data -v "$RESTORE_PATH":/backup alpine tar xzf /backup/redis_data.tar.gz -C /data
    
    # Restauration de la configuration
    if [[ -f "$RESTORE_PATH/config.tar.gz" ]]; then
        log "Restauration de la configuration..."
        tar xzf "$RESTORE_PATH/config.tar.gz" -C "$PROJECT_DIR"
    fi
    
    # Redémarrage des services
    log "Redémarrage des services..."
    docker compose up -d
    
    log "✅ Restauration terminée"
}

# Mise à jour des services
update_services() {
    log "🔄 Mise à jour des services..."
    
    cd "$DOCKER_DIR"
    
    # Sauvegarde avant mise à jour
    log "Sauvegarde de sécurité avant mise à jour..."
    backup_system
    
    # Téléchargement des nouvelles images
    log "Téléchargement des nouvelles images..."
    docker compose pull
    
    # Redémarrage avec les nouvelles images
    log "Redémarrage avec les nouvelles images..."
    docker compose up -d
    
    # Nettoyage des anciennes images
    log "Nettoyage des anciennes images..."
    docker image prune -f
    
    log "✅ Mise à jour terminée"
}

# Nettoyage du système
cleanup_system() {
    log "🧹 Nettoyage du système..."
    
    # Nettoyage Docker
    log "Nettoyage des ressources Docker inutilisées..."
    docker system prune -f
    docker volume prune -f
    docker network prune -f
    
    # Nettoyage des logs anciens
    log "Nettoyage des logs anciens..."
    find "$PROJECT_DIR/logs" -name "*.log" -mtime +30 -delete
    find /var/log -name "*.log.*" -mtime +30 -delete 2>/dev/null || true
    
    # Nettoyage des fichiers temporaires
    log "Nettoyage des fichiers temporaires..."
    find /tmp -type f -mtime +7 -delete 2>/dev/null || true
    
    # Nettoyage APT
    log "Nettoyage des paquets APT..."
    apt-get autoremove -y
    apt-get autoclean
    
    log "✅ Nettoyage terminé"
}

# Affichage des logs récents
show_logs() {
    log "📋 Affichage des logs récents..."
    
    cd "$DOCKER_DIR"
    
    echo "=== LOGS DES SERVICES (50 dernières lignes) ==="
    docker compose logs --tail=50
    
    echo ""
    echo "=== LOGS SYSTÈME ==="
    tail -n 20 /var/log/syslog
    
    echo ""
    echo "=== LOGS MAINTENANCE ==="
    tail -n 20 "$LOG_FILE"
}

# Redémarrage des services
restart_services() {
    log "🔄 Redémarrage des services..."
    
    cd "$DOCKER_DIR"
    
    # Redémarrage gracieux
    docker compose restart
    
    # Vérification de l'état après redémarrage
    sleep 30
    health_check
    
    log "✅ Redémarrage terminé"
}

# Monitoring en temps réel
monitor_system() {
    log "📊 Monitoring en temps réel (Ctrl+C pour arrêter)..."
    
    cd "$DOCKER_DIR"
    
    while true; do
        clear
        echo "=== AI WORKSPACE MONITORING ==="
        echo "Dernière mise à jour: $(date)"
        echo ""
        
        echo "=== SERVICES ==="
        docker compose ps
        echo ""
        
        echo "=== RESSOURCES ==="
        docker stats --no-stream --format "table {{.Container}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}"
        echo ""
        
        echo "=== SYSTÈME ==="
        echo "CPU: $(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | sed 's/%us,//')"
        echo "RAM: $(free -h | awk 'NR==2{printf "Utilisé: %s/%s (%.0f%%)", $3,$2,$3*100/$2}')"
        echo "Disque: $(df -h / | awk 'NR==2{printf "%s/%s (%s)", $3,$2,$5}')"
        echo ""
        
        sleep 5
    done
}

# Optimisation des performances
optimize_system() {
    log "⚡ Optimisation des performances..."
    
    cd "$DOCKER_DIR"
    
    # Optimisation PostgreSQL
    log "Optimisation PostgreSQL..."
    docker compose exec postgres psql -U ai_admin -d ai_workspace -c "VACUUM ANALYZE;"
    docker compose exec postgres psql -U ai_admin -d ai_workspace -c "REINDEX DATABASE ai_workspace;"
    
    # Nettoyage Redis
    log "Optimisation Redis..."
    docker compose exec redis redis-cli FLUSHDB
    
    # Optimisation des logs
    log "Rotation des logs..."
    logrotate -f /etc/logrotate.conf
    
    # Optimisation du système de fichiers
    log "Optimisation du système de fichiers..."
    sync
    echo 3 > /proc/sys/vm/drop_caches
    
    log "✅ Optimisation terminée"
}

# Vérification de sécurité
security_check() {
    log "🔒 Vérification de sécurité..."
    
    # Vérification des mots de passe par défaut
    if grep -q "VotreMotDePasse" "$DOCKER_DIR/.env" 2>/dev/null; then
        warning "⚠️ Mots de passe par défaut détectés dans .env"
    else
        log "✅ Mots de passe personnalisés configurés"
    fi
    
    # Vérification des permissions
    log "Vérification des permissions des fichiers..."
    find "$PROJECT_DIR" -name "*.sh" -not -perm -u+x -exec chmod +x {} \;
    
    # Vérification du pare-feu
    if ufw status | grep -q "Status: active"; then
        log "✅ Pare-feu UFW actif"
    else
        warning "⚠️ Pare-feu UFW inactif"
    fi
    
    # Vérification de Fail2Ban
    if systemctl is-active --quiet fail2ban; then
        log "✅ Fail2Ban actif"
    else
        warning "⚠️ Fail2Ban inactif"
    fi
    
    # Vérification des certificats SSL
    if [[ -d "$PROJECT_DIR/config/ssl" ]]; then
        log "✅ Dossier SSL configuré"
    else
        warning "⚠️ Configuration SSL manquante"
    fi
    
    log "✅ Vérification de sécurité terminée"
}

# Fonction principale
main() {
    case "${1:-help}" in
        status)
            check_status
            ;;
        health)
            health_check
            ;;
        backup)
            backup_system
            ;;
        restore)
            restore_system
            ;;
        update)
            update_services
            ;;
        cleanup)
            cleanup_system
            ;;
        logs)
            show_logs
            ;;
        restart)
            restart_services
            ;;
        monitor)
            monitor_system
            ;;
        optimize)
            optimize_system
            ;;
        security)
            security_check
            ;;
        help|*)
            show_help
            ;;
    esac
}

# Exécution du script principal
main "$@"

