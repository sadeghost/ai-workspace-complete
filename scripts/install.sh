#!/bin/bash

# Script d'installation automatisé - Serveur Hetzner AX41-NVMe
# Écosystème d'automatisation IA avec Docker, n8n, et services associés
# Auteur: Manus AI
# Version: 1.0

set -euo pipefail

# Couleurs pour l'affichage
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Variables globales
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
LOG_FILE="/var/log/ai-workspace-install.log"
BACKUP_DIR="/opt/ai-workspace-backup"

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

# Vérification des prérequis
check_prerequisites() {
    log "🔍 Vérification des prérequis..."
    
    # Vérification du système d'exploitation
    if [[ ! -f /etc/os-release ]]; then
        error "Impossible de détecter le système d'exploitation"
    fi
    
    source /etc/os-release
    if [[ "$ID" != "ubuntu" ]] && [[ "$ID" != "debian" ]]; then
        error "Ce script nécessite Ubuntu ou Debian"
    fi
    
    # Vérification des privilèges root
    if [[ $EUID -ne 0 ]]; then
        error "Ce script doit être exécuté avec les privilèges root (sudo)"
    fi
    
    # Vérification de l'espace disque (minimum 100 Go)
    available_space=$(df / | awk 'NR==2 {print $4}')
    if [[ $available_space -lt 104857600 ]]; then  # 100 Go en Ko
        error "Espace disque insuffisant. Minimum requis: 100 Go"
    fi
    
    # Vérification de la RAM (minimum 32 Go)
    total_ram=$(free -m | awk 'NR==2{print $2}')
    if [[ $total_ram -lt 32768 ]]; then  # 32 Go en Mo
        warning "RAM insuffisante détectée. Recommandé: 64 Go, détecté: ${total_ram}Mo"
    fi
    
    log "✅ Prérequis validés"
}

# Mise à jour du système
update_system() {
    log "🔄 Mise à jour du système..."
    
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -y
    apt-get upgrade -y
    apt-get autoremove -y
    apt-get autoclean
    
    log "✅ Système mis à jour"
}

# Installation des dépendances
install_dependencies() {
    log "📦 Installation des dépendances..."
    
    # Paquets essentiels
    apt-get install -y \
        curl \
        wget \
        git \
        unzip \
        software-properties-common \
        apt-transport-https \
        ca-certificates \
        gnupg \
        lsb-release \
        htop \
        iotop \
        nethogs \
        tree \
        vim \
        nano \
        fail2ban \
        ufw \
        logrotate \
        cron \
        rsync \
        jq \
        python3 \
        python3-pip
    
    log "✅ Dépendances installées"
}

# Installation de Docker
install_docker() {
    log "🐳 Installation de Docker..."
    
    # Suppression des anciennes versions
    apt-get remove -y docker docker-engine docker.io containerd runc 2>/dev/null || true
    
    # Ajout du dépôt Docker
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null
    
    # Installation
    apt-get update -y
    apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    
    # Configuration Docker pour optimiser les performances
    mkdir -p /etc/docker
    cat > /etc/docker/daemon.json << EOF
{
    "log-driver": "json-file",
    "log-opts": {
        "max-size": "10m",
        "max-file": "3"
    },
    "storage-driver": "overlay2",
    "storage-opts": [
        "overlay2.override_kernel_check=true"
    ],
    "default-ulimits": {
        "nofile": {
            "Name": "nofile",
            "Hard": 64000,
            "Soft": 64000
        }
    },
    "max-concurrent-downloads": 10,
    "max-concurrent-uploads": 5
}
EOF
    
    # Démarrage et activation
    systemctl enable docker
    systemctl start docker
    
    # Ajout de l'utilisateur au groupe docker
    if [[ -n "${SUDO_USER:-}" ]]; then
        usermod -aG docker "$SUDO_USER"
    fi
    
    # Vérification
    docker --version
    docker compose version
    
    log "✅ Docker installé et configuré"
}

# Configuration du pare-feu
configure_firewall() {
    log "🔥 Configuration du pare-feu..."
    
    # Réinitialisation UFW
    ufw --force reset
    
    # Règles par défaut
    ufw default deny incoming
    ufw default allow outgoing
    
    # SSH (port 22)
    ufw allow ssh
    
    # HTTP et HTTPS
    ufw allow 80/tcp
    ufw allow 443/tcp
    
    # Ports spécifiques pour les services (accès local uniquement)
    ufw allow from 127.0.0.1 to any port 5432  # PostgreSQL
    ufw allow from 127.0.0.1 to any port 6379  # Redis
    ufw allow from 127.0.0.1 to any port 9090  # Prometheus
    
    # Activation
    ufw --force enable
    
    log "✅ Pare-feu configuré"
}

# Configuration de Fail2Ban
configure_fail2ban() {
    log "🛡️ Configuration de Fail2Ban..."
    
    # Configuration SSH
    cat > /etc/fail2ban/jail.local << EOF
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 3
backend = systemd

[sshd]
enabled = true
port = ssh
filter = sshd
logpath = /var/log/auth.log
maxretry = 3
bantime = 3600

[nginx-http-auth]
enabled = true
filter = nginx-http-auth
port = http,https
logpath = /opt/ai-workspace/logs/nginx/*error.log
maxretry = 3
bantime = 3600
EOF
    
    systemctl enable fail2ban
    systemctl restart fail2ban
    
    log "✅ Fail2Ban configuré"
}

# Optimisation du système pour les charges IA
optimize_system() {
    log "⚡ Optimisation du système pour les charges IA..."
    
    # Optimisations kernel
    cat >> /etc/sysctl.conf << EOF

# Optimisations pour écosystème IA
# Mémoire virtuelle
vm.swappiness = 10
vm.dirty_ratio = 15
vm.dirty_background_ratio = 5
vm.vfs_cache_pressure = 50

# Réseau
net.core.rmem_max = 134217728
net.core.wmem_max = 134217728
net.ipv4.tcp_rmem = 4096 87380 134217728
net.ipv4.tcp_wmem = 4096 65536 134217728
net.ipv4.tcp_congestion_control = bbr
net.core.default_qdisc = fq

# Système de fichiers
fs.file-max = 2097152
fs.inotify.max_user_watches = 524288

# Sécurité
kernel.dmesg_restrict = 1
net.ipv4.conf.all.log_martians = 1
net.ipv4.conf.default.log_martians = 1
EOF
    
    # Application des paramètres
    sysctl -p
    
    # Limites utilisateur
    cat >> /etc/security/limits.conf << EOF

# Limites pour écosystème IA
* soft nofile 65536
* hard nofile 65536
* soft nproc 32768
* hard nproc 32768
EOF
    
    log "✅ Système optimisé"
}

# Création de la structure de dossiers
create_directory_structure() {
    log "📁 Création de la structure de dossiers..."
    
    # Dossier principal
    mkdir -p /opt/ai-workspace
    
    # Copie des fichiers de configuration
    cp -r "$PROJECT_DIR"/* /opt/ai-workspace/
    
    # Permissions
    chown -R root:docker /opt/ai-workspace
    chmod -R 755 /opt/ai-workspace
    chmod +x /opt/ai-workspace/scripts/*.sh
    
    # Dossiers de données avec permissions spéciales
    mkdir -p /opt/ai-workspace/data/{n8n,postgres,redis,uploads,jupyter}
    chown -R 1000:1000 /opt/ai-workspace/data/n8n
    chown -R 999:999 /opt/ai-workspace/data/postgres
    chown -R 999:999 /opt/ai-workspace/data/redis
    
    # Dossiers de logs
    mkdir -p /opt/ai-workspace/logs/{nginx,postgres,redis,n8n,jupyter,api,grafana,prometheus,portainer}
    chmod -R 755 /opt/ai-workspace/logs
    
    # Dossier de sauvegarde
    mkdir -p "$BACKUP_DIR"
    chmod 700 "$BACKUP_DIR"
    
    log "✅ Structure de dossiers créée"
}

# Configuration des certificats SSL
setup_ssl() {
    log "🔐 Configuration des certificats SSL..."
    
    # Installation de Certbot
    apt-get install -y certbot python3-certbot-nginx
    
    # Création du dossier SSL
    mkdir -p /opt/ai-workspace/config/ssl
    
    # Script de renouvellement automatique
    cat > /opt/ai-workspace/scripts/renew-ssl.sh << 'EOF'
#!/bin/bash
certbot renew --quiet --nginx
docker compose -f /opt/ai-workspace/docker/docker-compose.yml restart nginx
EOF
    
    chmod +x /opt/ai-workspace/scripts/renew-ssl.sh
    
    # Tâche cron pour le renouvellement
    echo "0 3 * * * root /opt/ai-workspace/scripts/renew-ssl.sh" >> /etc/crontab
    
    log "✅ Configuration SSL préparée"
}

# Configuration des sauvegardes automatiques
setup_backups() {
    log "💾 Configuration des sauvegardes automatiques..."
    
    # Script de sauvegarde
    cat > /opt/ai-workspace/scripts/backup.sh << 'EOF'
#!/bin/bash

# Script de sauvegarde automatique
BACKUP_DIR="/opt/ai-workspace-backup"
DATE=$(date +%Y%m%d_%H%M%S)
RETENTION_DAYS=30

# Création du dossier de sauvegarde
mkdir -p "$BACKUP_DIR/$DATE"

# Sauvegarde des volumes Docker
docker run --rm -v ai-workspace_postgres_data:/data -v "$BACKUP_DIR/$DATE":/backup alpine tar czf /backup/postgres_data.tar.gz -C /data .
docker run --rm -v ai-workspace_n8n_data:/data -v "$BACKUP_DIR/$DATE":/backup alpine tar czf /backup/n8n_data.tar.gz -C /data .
docker run --rm -v ai-workspace_redis_data:/data -v "$BACKUP_DIR/$DATE":/backup alpine tar czf /backup/redis_data.tar.gz -C /data .

# Sauvegarde de la configuration
tar czf "$BACKUP_DIR/$DATE/config.tar.gz" -C /opt/ai-workspace config

# Dump PostgreSQL
docker exec ai_postgres pg_dumpall -U ai_admin > "$BACKUP_DIR/$DATE/postgres_dump.sql"

# Nettoyage des anciennes sauvegardes
find "$BACKUP_DIR" -type d -mtime +$RETENTION_DAYS -exec rm -rf {} +

echo "Sauvegarde terminée: $BACKUP_DIR/$DATE"
EOF
    
    chmod +x /opt/ai-workspace/scripts/backup.sh
    
    # Tâche cron pour les sauvegardes quotidiennes
    echo "0 2 * * * root /opt/ai-workspace/scripts/backup.sh" >> /etc/crontab
    
    log "✅ Sauvegardes automatiques configurées"
}

# Configuration du monitoring système
setup_monitoring() {
    log "📊 Configuration du monitoring système..."
    
    # Installation de htop, iotop, etc. (déjà fait dans install_dependencies)
    
    # Script de monitoring personnalisé
    cat > /opt/ai-workspace/scripts/monitor.sh << 'EOF'
#!/bin/bash

# Script de monitoring système
echo "=== Monitoring Système AI Workspace ==="
echo "Date: $(date)"
echo ""

echo "=== Utilisation CPU ==="
top -bn1 | grep "Cpu(s)" | awk '{print $2 $3 $4 $5 $6 $7 $8}'

echo ""
echo "=== Utilisation Mémoire ==="
free -h

echo ""
echo "=== Utilisation Disque ==="
df -h /

echo ""
echo "=== Services Docker ==="
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo ""
echo "=== Logs récents ==="
tail -n 5 /var/log/ai-workspace-install.log
EOF
    
    chmod +x /opt/ai-workspace/scripts/monitor.sh
    
    log "✅ Monitoring système configuré"
}

# Fonction principale
main() {
    log "🚀 Début de l'installation de l'écosystème AI Workspace"
    log "Serveur cible: Hetzner AX41-NVMe"
    
    check_prerequisites
    update_system
    install_dependencies
    install_docker
    configure_firewall
    configure_fail2ban
    optimize_system
    create_directory_structure
    setup_ssl
    setup_backups
    setup_monitoring
    
    log "✅ Installation terminée avec succès!"
    log ""
    log "📋 Prochaines étapes:"
    log "1. Configurez le fichier .env dans /opt/ai-workspace/docker/"
    log "2. Exécutez: cd /opt/ai-workspace/docker && docker compose up -d"
    log "3. Configurez vos domaines et certificats SSL"
    log "4. Accédez aux services via les URLs configurées"
    log ""
    log "📖 Consultez la documentation complète pour plus de détails"
    
    # Redémarrage recommandé
    warning "Un redémarrage du serveur est recommandé pour appliquer toutes les optimisations"
    read -p "Voulez-vous redémarrer maintenant? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        log "🔄 Redémarrage du serveur..."
        reboot
    fi
}

# Gestion des erreurs
trap 'error "Erreur lors de l'\''installation à la ligne $LINENO"' ERR

# Exécution du script principal
main "$@"

