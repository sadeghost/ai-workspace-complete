# Guide d'Installation Détaillé - AI Workspace

**Auteur :** Manus AI  
**Version :** 1.0  
**Date :** 8 avril 2025

## Introduction

Ce guide détaille l'installation complète de l'écosystème AI Workspace sur un serveur Hetzner AX41-NVMe. Chaque étape est expliquée en profondeur pour garantir une installation réussie et optimisée.

L'installation se déroule en plusieurs phases distinctes, chacune construisant sur la précédente pour créer un environnement robuste et sécurisé. La durée totale d'installation varie entre 30 minutes et 2 heures selon votre expérience et la vitesse de votre connexion Internet.

## Préparation du serveur

### Connexion initiale au serveur

Après avoir reçu les informations de connexion de Hetzner, connectez-vous à votre serveur via SSH. Utilisez une clé SSH plutôt qu'un mot de passe pour une sécurité renforcée.

```bash
ssh root@votre-ip-serveur
```

La première connexion peut déclencher un avertissement concernant l'authenticité de l'hôte. Vérifiez l'empreinte du serveur dans votre panel Hetzner avant d'accepter.

### Mise à jour initiale du système

Avant toute installation, assurez-vous que le système est à jour. Cette étape est cruciale pour la sécurité et la compatibilité des packages.

```bash
apt update && apt upgrade -y
```

Cette commande peut prendre plusieurs minutes selon le nombre de packages à mettre à jour. Un redémarrage peut être nécessaire si le kernel a été mis à jour.

### Configuration du nom d'hôte

Définissez un nom d'hôte significatif pour votre serveur :

```bash
hostnamectl set-hostname ai-workspace
echo "127.0.0.1 ai-workspace" >> /etc/hosts
```

### Configuration du fuseau horaire

Configurez le fuseau horaire approprié pour vos logs et planifications :

```bash
timedatectl set-timezone Europe/Paris
```

## Installation automatisée

### Téléchargement du projet

Clonez le repository AI Workspace dans le répertoire `/opt` pour une installation système :

```bash
cd /opt
git clone https://github.com/votre-repo/ai-workspace.git
cd ai-workspace
```

Si Git n'est pas installé, installez-le d'abord :

```bash
apt install git -y
```

### Exécution du script d'installation

Le script d'installation automatise la plupart des tâches de configuration système. Exécutez-le avec les privilèges root :

```bash
chmod +x scripts/install.sh
./scripts/install.sh
```

Le script effectue les opérations suivantes :

1. **Vérification des prérequis** : Validation de l'OS, de l'espace disque, et de la RAM
2. **Installation des dépendances** : Packages système essentiels
3. **Installation de Docker** : Version la plus récente avec optimisations
4. **Configuration du pare-feu** : Règles UFW sécurisées
5. **Configuration de Fail2Ban** : Protection contre les attaques par force brute
6. **Optimisations système** : Paramètres kernel pour les charges IA
7. **Structure de dossiers** : Création de l'arborescence complète
8. **Configuration SSL** : Préparation pour Let's Encrypt
9. **Sauvegardes automatiques** : Configuration des tâches cron

### Surveillance de l'installation

Pendant l'installation, surveillez les logs pour détecter d'éventuelles erreurs :

```bash
tail -f /var/log/ai-workspace-install.log
```

L'installation réussie se termine par un message de confirmation et des instructions pour les étapes suivantes.

## Configuration des variables d'environnement

### Copie du template

Copiez le fichier template des variables d'environnement :

```bash
cd /opt/ai-workspace/docker
cp .env.example .env
```

### Configuration des paramètres critiques

Éditez le fichier `.env` avec votre éditeur préféré :

```bash
nano .env
```

#### Configuration des domaines

Remplacez les domaines d'exemple par vos domaines réels :

```env
DOMAIN_NAME=votre-domaine.com
N8N_HOST=n8n.votre-domaine.com
GRAFANA_HOST=grafana.votre-domaine.com
JUPYTER_HOST=jupyter.votre-domaine.com
API_HOST=api.votre-domaine.com
```

#### Configuration des mots de passe

Générez des mots de passe forts pour tous les services. Utilisez un gestionnaire de mots de passe ou la commande suivante :

```bash
openssl rand -base64 32
```

Remplacez tous les mots de passe par défaut :

```env
POSTGRES_PASSWORD=VotreMotDePassePostgreSQL_Securise_2025!
REDIS_PASSWORD=VotreMotDePasseRedis_Securise_2025!
N8N_PASSWORD=VotreMotDePasseN8N_Securise_2025!
N8N_ENCRYPTION_KEY=VotreCleDeChiffrementN8N_32chars!
JUPYTER_TOKEN=VotreTokenJupyter_Securise_2025!
API_SECRET_KEY=VotreCleSecreteAPI_Securise_2025!
GRAFANA_PASSWORD=VotreMotDePasseGrafana_Securise_2025!
```

#### Configuration des APIs externes

Si vous utilisez des services IA externes, configurez les clés API :

```env
OPENAI_API_KEY=sk-votre-cle-openai-ici
```

#### Configuration des notifications

Pour recevoir des alertes par email ou Slack :

```env
LETSENCRYPT_EMAIL=votre-email@domaine.com
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/votre/webhook/url
SMTP_HOST=smtp.votre-provider.com
SMTP_USER=votre-email@domaine.com
SMTP_PASSWORD=VotreMotDePasseEmail
```

### Validation de la configuration

Vérifiez que toutes les variables critiques sont définies :

```bash
grep -E "(PASSWORD|TOKEN|KEY)" .env | grep -v "Votre"
```

Cette commande ne doit retourner aucune ligne contenant "Votre", indiquant que tous les mots de passe par défaut ont été remplacés.

## Déploiement des services

### Exécution du script de déploiement

Une fois la configuration terminée, déployez tous les services :

```bash
cd /opt/ai-workspace
./scripts/deploy.sh
```

Le script de déploiement effectue les opérations suivantes :

1. **Validation de la configuration** : Vérification des variables d'environnement
2. **Génération de mots de passe** : Création automatique si nécessaire
3. **Préparation des volumes** : Configuration des permissions
4. **Construction des images** : Build des images personnalisées
5. **Déploiement séquentiel** : Démarrage ordonné des services
6. **Vérification de santé** : Tests de connectivité
7. **Configuration post-déploiement** : Initialisation des bases de données

### Surveillance du déploiement

Surveillez le déploiement en temps réel :

```bash
docker compose logs -f
```

Ou pour un service spécifique :

```bash
docker compose logs -f postgres
```

### Vérification de l'état des services

Après le déploiement, vérifiez que tous les services sont opérationnels :

```bash
docker compose ps
```

Tous les services doivent afficher le statut "Up" ou "Up (healthy)".

## Configuration SSL/HTTPS

### Installation des certificats Let's Encrypt

Pour un environnement de production, configurez SSL avec Let's Encrypt :

```bash
# Arrêt temporaire de Nginx
docker compose stop nginx

# Génération des certificats
certbot certonly --standalone -d votre-domaine.com -d n8n.votre-domaine.com -d grafana.votre-domaine.com -d jupyter.votre-domaine.com -d api.votre-domaine.com

# Copie des certificats dans le projet
cp /etc/letsencrypt/live/votre-domaine.com/fullchain.pem /opt/ai-workspace/config/ssl/
cp /etc/letsencrypt/live/votre-domaine.com/privkey.pem /opt/ai-workspace/config/ssl/

# Redémarrage de Nginx
docker compose start nginx
```

### Configuration du renouvellement automatique

Le renouvellement automatique est déjà configuré par le script d'installation. Vérifiez la tâche cron :

```bash
crontab -l | grep certbot
```

### Test des certificats

Vérifiez que SSL fonctionne correctement :

```bash
curl -I https://votre-domaine.com
```

La réponse doit inclure des headers SSL valides.

## Configuration DNS

### Enregistrements A requis

Configurez les enregistrements DNS suivants chez votre registrar :

```
votre-domaine.com        A    IP-DE-VOTRE-SERVEUR
n8n.votre-domaine.com    A    IP-DE-VOTRE-SERVEUR
grafana.votre-domaine.com A   IP-DE-VOTRE-SERVEUR
jupyter.votre-domaine.com A   IP-DE-VOTRE-SERVEUR
api.votre-domaine.com    A    IP-DE-VOTRE-SERVEUR
```

### Vérification de la propagation DNS

Vérifiez que les DNS sont correctement propagés :

```bash
nslookup n8n.votre-domaine.com
dig +short grafana.votre-domaine.com
```

La propagation DNS peut prendre jusqu'à 48 heures selon votre registrar.

## Premier accès aux services

### n8n - Orchestrateur d'automatisation

Accédez à n8n via https://n8n.votre-domaine.com ou http://IP-SERVEUR:5678

1. Connectez-vous avec les identifiants configurés dans `.env`
2. Configurez votre profil utilisateur
3. Importez les workflows d'exemple depuis `/opt/ai-workspace/config/n8n/workflows/`
4. Testez la connectivité avec l'API Gateway

### Grafana - Monitoring

Accédez à Grafana via https://grafana.votre-domaine.com ou http://IP-SERVEUR:3000

1. Connectez-vous avec admin / mot-de-passe-configuré
2. Vérifiez que les sources de données Prometheus sont connectées
3. Importez les dashboards depuis `/opt/ai-workspace/config/monitoring/grafana/dashboards/`
4. Configurez les notifications d'alerte

### Jupyter Lab - Développement

Accédez à Jupyter via https://jupyter.votre-domaine.com ou http://IP-SERVEUR:8888

1. Utilisez le token configuré dans `.env`
2. Créez un nouveau notebook Python
3. Testez l'importation des bibliothèques IA (TensorFlow, PyTorch, etc.)
4. Vérifiez la connectivité avec PostgreSQL et Redis

### Portainer - Gestion Docker

Accédez à Portainer via http://IP-SERVEUR:9000

1. Créez un compte administrateur lors du premier accès
2. Connectez-vous à l'environnement Docker local
3. Explorez les conteneurs, volumes, et réseaux
4. Configurez les notifications et alertes

## Optimisations post-installation

### Optimisation des performances

Exécutez le script d'optimisation :

```bash
./scripts/maintenance.sh optimize
```

### Configuration du monitoring avancé

Activez la collecte de métriques supplémentaires :

```bash
# Activation des métriques n8n
docker compose exec n8n npm install prom-client

# Configuration des exporters additionnels
docker compose up -d postgres_exporter redis_exporter nginx_exporter
```

### Configuration des sauvegardes externes

Pour une sécurité maximale, configurez des sauvegardes vers un stockage externe :

```bash
# Installation de rclone pour le cloud storage
curl https://rclone.org/install.sh | sudo bash

# Configuration d'un provider cloud
rclone config

# Modification du script de sauvegarde
nano /opt/ai-workspace/scripts/backup.sh
```

## Dépannage de l'installation

### Problèmes courants

**Docker ne démarre pas :**
```bash
systemctl status docker
journalctl -u docker.service
```

**Services qui échouent au démarrage :**
```bash
docker compose logs [service]
docker compose restart [service]
```

**Problèmes de permissions :**
```bash
chown -R 1000:1000 /opt/ai-workspace/data/n8n
chown -R 999:999 /opt/ai-workspace/data/postgres
```

**Problèmes de connectivité réseau :**
```bash
docker network ls
docker network inspect ai-workspace_frontend
```

### Logs de débogage

Activez les logs de débogage pour un diagnostic approfondi :

```bash
# Modification du niveau de log
sed -i 's/LOG_LEVEL=info/LOG_LEVEL=debug/' /opt/ai-workspace/docker/.env

# Redémarrage des services
docker compose restart
```

### Réinstallation complète

En cas de problème majeur, réinitialisez complètement l'installation :

```bash
# Arrêt et suppression de tous les conteneurs
docker compose down -v

# Suppression des volumes
docker volume prune -f

# Suppression des images
docker image prune -a -f

# Relancement de l'installation
./scripts/deploy.sh
```

## Validation de l'installation

### Tests de connectivité

Vérifiez que tous les services communiquent correctement :

```bash
# Test PostgreSQL
docker compose exec postgres psql -U ai_admin -d ai_workspace -c "SELECT version();"

# Test Redis
docker compose exec redis redis-cli ping

# Test API Gateway
curl -H "Authorization: Bearer $(grep API_SECRET_KEY .env | cut -d'=' -f2)" http://localhost:8000/health

# Test n8n
curl http://localhost:5678/healthz
```

### Tests de performance

Exécutez des tests de charge basiques :

```bash
# Test de charge API
ab -n 1000 -c 10 http://localhost:8000/health

# Test de performance base de données
docker compose exec postgres pgbench -i -s 10 ai_workspace
docker compose exec postgres pgbench -c 10 -j 2 -t 1000 ai_workspace
```

### Vérification de la sécurité

Validez la configuration de sécurité :

```bash
# Vérification du pare-feu
ufw status verbose

# Vérification de Fail2Ban
fail2ban-client status

# Test des certificats SSL
openssl s_client -connect votre-domaine.com:443 -servername votre-domaine.com
```

## Conclusion

L'installation d'AI Workspace est maintenant terminée. Votre écosystème d'automatisation IA est opérationnel et prêt à traiter des workflows complexes. Consultez la documentation des workflows pour commencer à créer vos premières automatisations.

Pour toute question ou problème, consultez la section dépannage ou contactez le support technique. N'oubliez pas de configurer des sauvegardes régulières et de surveiller les performances via Grafana.

## Prochaines étapes

1. **Configuration des workflows** : Importez et adaptez les workflows d'exemple
2. **Intégration des APIs** : Connectez vos services externes
3. **Monitoring personnalisé** : Créez des dashboards spécifiques à vos besoins
4. **Optimisation continue** : Surveillez les performances et ajustez les configurations
5. **Formation équipe** : Formez votre équipe à l'utilisation de n8n et des outils de monitoring

---

**Support technique :** Pour toute assistance, consultez la documentation complète ou ouvrez un ticket sur le repository GitHub du projet.

