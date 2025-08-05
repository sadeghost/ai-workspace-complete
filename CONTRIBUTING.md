# Guide de Contribution - AI Workspace

Merci de votre intérêt pour contribuer au projet AI Workspace ! Ce guide détaille les procédures pour contribuer efficacement au développement et à l'amélioration de l'écosystème.

## Types de contributions

### Rapports de bugs
- Utilisez les templates d'issues GitHub
- Incluez les logs pertinents et les étapes de reproduction
- Spécifiez votre environnement (OS, version Docker, etc.)

### Demandes de fonctionnalités
- Décrivez clairement le besoin métier
- Proposez une solution technique si possible
- Considérez l'impact sur l'architecture existante

### Améliorations de documentation
- Corrigez les erreurs et typos
- Ajoutez des exemples pratiques
- Améliorez la clarté des explications

### Contributions de code
- Suivez les standards de codage du projet
- Incluez des tests pour les nouvelles fonctionnalités
- Documentez les changements dans le CHANGELOG

## Processus de développement

### Configuration de l'environnement de développement

1. **Fork du repository**
```bash
git clone https://github.com/votre-username/ai-workspace.git
cd ai-workspace
```

2. **Configuration de l'environnement local**
```bash
cp docker/.env.example docker/.env.dev
# Configurez les variables pour le développement
```

3. **Démarrage en mode développement**
```bash
./scripts/deploy.sh
```

### Standards de codage

**Scripts Bash**
- Utilisez `set -euo pipefail` en début de script
- Documentez les fonctions complexes
- Utilisez des noms de variables explicites
- Validez les paramètres d'entrée

**Configuration Docker**
- Utilisez des images officielles quand possible
- Optimisez les layers pour réduire la taille
- Configurez des health checks appropriés
- Documentez les variables d'environnement

**Documentation**
- Utilisez Markdown avec une syntaxe cohérente
- Incluez des exemples pratiques
- Maintenez la table des matières à jour
- Vérifiez l'orthographe et la grammaire

### Processus de review

1. **Création d'une branche**
```bash
git checkout -b feature/nom-de-la-fonctionnalite
```

2. **Développement et tests**
- Implémentez la fonctionnalité
- Ajoutez ou mettez à jour les tests
- Vérifiez que tous les tests passent

3. **Commit et push**
```bash
git add .
git commit -m "feat: description claire de la fonctionnalité"
git push origin feature/nom-de-la-fonctionnalite
```

4. **Pull Request**
- Utilisez le template de PR fourni
- Décrivez les changements et leur impact
- Liez les issues pertinentes

## Guidelines spécifiques

### Workflows n8n
- Exportez les workflows en JSON
- Documentez les credentials nécessaires
- Incluez des exemples de données d'entrée
- Testez sur l'environnement de développement

### Scripts de maintenance
- Ajoutez des logs informatifs
- Implémentez une gestion d'erreurs robuste
- Testez sur différents scénarios
- Documentez les paramètres et options

### Configuration des services
- Commentez les paramètres non évidents
- Fournissez des valeurs par défaut sécurisées
- Documentez les impacts des modifications
- Testez les configurations sur l'environnement cible

## Tests et validation

### Tests automatisés
```bash
# Tests de déploiement
./scripts/deploy.sh --test-mode

# Tests de connectivité
./scripts/maintenance.sh health

# Tests de performance
./scripts/test-performance.sh
```

### Tests manuels
- Vérifiez l'interface utilisateur
- Testez les workflows d'exemple
- Validez les métriques de monitoring
- Confirmez la sécurité des configurations

### Validation de la documentation
- Suivez les guides d'installation
- Vérifiez les liens et références
- Testez les exemples de code
- Validez la cohérence terminologique

## Processus de release

### Versioning
Le projet suit le versioning sémantique (SemVer) :
- MAJOR : changements incompatibles
- MINOR : nouvelles fonctionnalités compatibles
- PATCH : corrections de bugs compatibles

### Changelog
Maintenez le CHANGELOG.md avec :
- Nouvelles fonctionnalités (Added)
- Modifications (Changed)
- Dépréciations (Deprecated)
- Suppressions (Removed)
- Corrections (Fixed)
- Sécurité (Security)

### Tags et releases
```bash
git tag -a v1.2.0 -m "Release version 1.2.0"
git push origin v1.2.0
```

## Communication

### Channels de communication
- **Issues GitHub** : bugs et demandes de fonctionnalités
- **Discussions GitHub** : questions générales et idées
- **Pull Requests** : reviews de code
- **Wiki** : documentation collaborative

### Code de conduite
- Respectez tous les contributeurs
- Fournissez des feedbacks constructifs
- Aidez les nouveaux contributeurs
- Maintenez un environnement inclusif

## Reconnaissance

### Contributeurs
Tous les contributeurs sont reconnus dans :
- Le fichier CONTRIBUTORS.md
- Les notes de release
- La documentation du projet

### Types de reconnaissance
- **Code** : développement de fonctionnalités
- **Documentation** : amélioration de la documentation
- **Tests** : amélioration de la couverture de tests
- **Design** : amélioration de l'UX/UI
- **Community** : aide à la communauté

## Ressources utiles

### Documentation technique
- [Architecture du système](docs/architecture.md)
- [Guide d'installation](docs/guide-installation.md)
- [Guide de maintenance](docs/guide-maintenance.md)

### Outils de développement
- Docker et Docker Compose
- Git et GitHub
- Éditeurs avec support Markdown
- Outils de test et validation

### Formation
- Documentation officielle des composants
- Tutoriels communautaires
- Exemples de workflows
- Sessions de formation en ligne

## Contact

Pour toute question sur les contributions :
- Ouvrez une issue GitHub
- Participez aux discussions
- Contactez les mainteneurs

Merci de contribuer à AI Workspace et d'aider à construire un écosystème d'automatisation IA robuste et accessible !

