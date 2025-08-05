# AI Workspace - Écosystème d'Automatisation IA

**Auteur :** Manus AI  
**Version :** 1.0  
**Date :** 8 avril 2025  
**Serveur cible :** Hetzner AX41-NVMe

## Vue d'ensemble

AI Workspace est un écosystème complet d'automatisation IA conçu spécifiquement pour le serveur Hetzner AX41-NVMe. Cette solution intègre n8n comme orchestrateur central, supporté par une infrastructure robuste comprenant PostgreSQL, Redis, des APIs personnalisées, et un système de monitoring avancé avec Prometheus et Grafana.

L'architecture containerisée avec Docker garantit une scalabilité optimale, une maintenance simplifiée, et une isolation sécurisée des services. Chaque composant a été soigneusement optimisé pour exploiter pleinement les ressources du serveur Hetzner : 64 Go de RAM, processeur AMD Ryzen 7 3700X, et stockage NVMe haute performance.

## Caractéristiques principales

### Architecture modulaire
L'écosystème repose sur une architecture en couches permettant une évolutivité horizontale et verticale. La séparation claire entre infrastructure, services métier, et présentation facilite la maintenance et les mises à jour.

### Automatisation intelligente
n8n agit comme cerveau central, orchestrant des workflows complexes d'automatisation IA. L'intégration native avec OpenAI, Anthropic, et d'autres services IA permet de créer des automatisations sophistiquées sans développement complexe.

### Performance optimisée
Chaque service est configuré pour exploiter au maximum les ressources matérielles disponibles. PostgreSQL utilise 16 Go de shared_buffers, Redis alloue 4 Go pour le cache, et les optimisations système maximisent les performances des SSD NVMe.

### Monitoring proactif
Prometheus collecte plus de 100 métriques différentes, tandis que Grafana visualise les données en temps réel. Les alertes automatiques détectent les anomalies avant qu'elles n'impactent les utilisateurs.

### Sécurité renforcée
L'isolation réseau Docker, le chiffrement TLS, l'authentification multi-facteurs, et Fail2Ban protègent l'écosystème contre les menaces internes et externes.

## Prérequis système

### Matériel recommandé
- **Processeur :** AMD Ryzen 7 3700X (8 cœurs / 16 threads) minimum
- **RAM :** 64 Go DDR4 ECC
- **Stockage :** 2 x NVMe SSD 512 Go en RAID 1 ou 1 x NVMe SSD 1 To
- **Réseau :** 1 Gbit/s dédié

### Système d'exploitation
- Ubuntu 22.04 LTS ou Debian 11/12
- Accès root ou sudo
- Connexion Internet stable

### Connaissances requises
- Administration système Linux de base
- Concepts Docker et containerisation
- Notions de bases de données relationnelles
- Compréhension des APIs REST

## Installation rapide

Pour une installation automatisée complète, exécutez les commandes suivantes en tant que root :

```bash
# Téléchargement du projet
git clone https://github.com/votre-repo/ai-workspace.git
cd ai-workspace

# Installation du système
sudo ./scripts/install.sh

# Configuration des variables d'environnement
cp docker/.env.example docker/.env
nano docker/.env  # Configurez vos paramètres

# Déploiement des services
./scripts/deploy.sh
```

L'installation complète prend environ 30 minutes selon la vitesse de votre connexion Internet. Une fois terminée, tous les services seront accessibles via leurs URLs respectives.

## Structure du projet

```
ai-workspace/
├── docker/                    # Configuration Docker Compose
│   ├── docker-compose.yml    # Orchestration des services
│   ├── .env.example          # Template des variables d'environnement
│   └── .env                  # Variables d'environnement (à créer)
├── config/                   # Configurations des services
│   ├── nginx/               # Configuration reverse proxy
│   ├── postgres/            # Configuration base de données
│   ├── redis/               # Configuration cache
│   ├── apis/                # API Gateway personnalisé
│   ├── n8n/                 # Workflows et configurations n8n
│   └── monitoring/          # Prometheus et Grafana
├── scripts/                 # Scripts d'automatisation
│   ├── install.sh          # Installation système
│   ├── deploy.sh           # Déploiement services
│   ├── maintenance.sh      # Maintenance et monitoring
│   └── backup.sh           # Sauvegardes automatiques
├── data/                   # Données persistantes (créé automatiquement)
├── logs/                   # Logs des services (créé automatiquement)
└── docs/                   # Documentation détaillée
```

## Services inclus

### n8n - Orchestrateur d'automatisation
- **Port :** 5678
- **URL :** http://localhost:5678
- **Fonction :** Création et exécution de workflows d'automatisation IA
- **Ressources :** 8 Go RAM, 4 cœurs CPU

### PostgreSQL - Base de données principale
- **Port :** 5432
- **Fonction :** Stockage des données critiques et métadonnées
- **Ressources :** 16 Go RAM, 4 cœurs CPU
- **Optimisations :** Configuration spécifique pour charges IA

### Redis - Cache et sessions
- **Port :** 6379
- **Fonction :** Cache haute performance et gestion des sessions
- **Ressources :** 4 Go RAM, 2 cœurs CPU

### API Gateway - Services personnalisés
- **Port :** 8000
- **URL :** http://localhost:8000
- **Fonction :** APIs personnalisées pour intégrations IA
- **Ressources :** 4 Go RAM, 2 cœurs CPU

### Jupyter Lab - Développement Python
- **Port :** 8888
- **URL :** http://localhost:8888
- **Fonction :** Environnement de développement interactif
- **Ressources :** 8 Go RAM, 4 cœurs CPU

### Grafana - Visualisation
- **Port :** 3000
- **URL :** http://localhost:3000
- **Fonction :** Dashboards et visualisation des métriques
- **Ressources :** 2 Go RAM, 1 cœur CPU

### Prometheus - Monitoring
- **Port :** 9090
- **URL :** http://localhost:9090
- **Fonction :** Collecte et stockage des métriques
- **Ressources :** 4 Go RAM, 2 cœurs CPU

### Portainer - Gestion Docker
- **Port :** 9000
- **URL :** http://localhost:9000
- **Fonction :** Interface de gestion des conteneurs Docker
- **Ressources :** 1 Go RAM, 1 cœur CPU

## Accès aux services

Après l'installation, les services sont accessibles via les URLs suivantes :

| Service | URL | Authentification |
|---------|-----|------------------|
| n8n | http://localhost:5678 | Voir .env (N8N_USER/N8N_PASSWORD) |
| Grafana | http://localhost:3000 | Voir .env (GRAFANA_USER/GRAFANA_PASSWORD) |
| Jupyter Lab | http://localhost:8888 | Token dans .env (JUPYTER_TOKEN) |
| Portainer | http://localhost:9000 | Configuration lors du premier accès |
| API Gateway | http://localhost:8000 | Bearer token (API_SECRET_KEY) |
| Prometheus | http://localhost:9090 | Accès libre (réseau interne) |

## Configuration SSL/HTTPS

Pour un environnement de production, configurez SSL/HTTPS avec Let's Encrypt :

```bash
# Installation de Certbot (déjà inclus dans install.sh)
sudo apt install certbot python3-certbot-nginx

# Génération des certificats
sudo certbot --nginx -d votre-domaine.com -d n8n.votre-domaine.com

# Renouvellement automatique (déjà configuré)
sudo crontab -l | grep certbot
```

## Maintenance et monitoring

### Commandes de maintenance courantes

```bash
# Vérification de l'état des services
./scripts/maintenance.sh status

# Vérification de santé complète
./scripts/maintenance.sh health

# Sauvegarde complète
./scripts/maintenance.sh backup

# Mise à jour des services
./scripts/maintenance.sh update

# Nettoyage du système
./scripts/maintenance.sh cleanup

# Monitoring en temps réel
./scripts/maintenance.sh monitor
```

### Sauvegardes automatiques

Les sauvegardes sont automatiquement programmées quotidiennement à 2h00 du matin. Elles incluent :

- Volumes Docker de tous les services
- Dump complet de PostgreSQL
- Configurations système
- Logs récents

Les sauvegardes sont conservées 30 jours et stockées dans `/opt/ai-workspace-backup/`.

### Alertes et notifications

Le système de monitoring génère des alertes automatiques pour :

- Arrêt de services critiques
- Utilisation excessive des ressources (CPU > 80%, RAM > 85%, Disque > 85%)
- Erreurs applicatives fréquentes
- Tentatives d'accès non autorisées
- Échecs de workflows n8n

## Dépannage

### Problèmes courants

**Services qui ne démarrent pas :**
```bash
# Vérification des logs
docker compose logs [nom_du_service]

# Redémarrage d'un service spécifique
docker compose restart [nom_du_service]
```

**Problèmes de performance :**
```bash
# Monitoring des ressources
./scripts/maintenance.sh monitor

# Optimisation du système
./scripts/maintenance.sh optimize
```

**Problèmes de connectivité :**
```bash
# Vérification des réseaux Docker
docker network ls
docker network inspect ai-workspace_frontend

# Test de connectivité entre services
docker compose exec n8n ping postgres
```

## Support et communauté

- **Documentation complète :** Consultez le dossier `docs/` pour des guides détaillés
- **Issues GitHub :** Signalez les bugs et demandes de fonctionnalités
- **Discussions :** Participez aux discussions communautaires
- **Wiki :** Consultez le wiki pour des tutoriels avancés

## Licence

Ce projet est distribué sous licence MIT. Voir le fichier `LICENSE` pour plus de détails.

## Contribution

Les contributions sont les bienvenues ! Consultez `CONTRIBUTING.md` pour les guidelines de contribution.

---

**Note :** Cette documentation est en constante évolution. Consultez régulièrement les mises à jour pour bénéficier des dernières améliorations et fonctionnalités.

