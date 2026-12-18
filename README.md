# Vegito Pictures · Immich

Sauvegarder les photos et vidéos des téléphones sur le SSD du lab ou sur un partage NFS dédié. Le serveur, l’indexation et la base tournent sur **pc-vanves**. Le Mac ne stocke aucune photothèque pour cette installation.

Ce dépôt installe une instance neuve d’[Immich v4.0.0](https://github.com/immich-app/immich/releases/tag/v4.0.0). Le serveur reprend l’image officielle avec un contrôle du stockage avant chaque démarrage. Les autres services utilisent les images du [Compose amont de cette version](https://github.com/immich-app/immich/blob/v4.0.0/docker/docker-compose.yml).

| Service | Stockage | Accès |
|---|---|---|
| immich-server | SSD ou NAS sur `/data`, cache local sur `/cache` | Port 2283 sur la boucle locale par défaut |
| immich-machine-learning | Modèles en cache local, CPU | Réseau Docker |
| database | PostgreSQL 19 + VectorChord, volume local `postgres-data` | Réseau interne |
| redis | Valkey 9, volume local | Réseau interne |

**Adresse principale** — utiliser `https://pictures.vegito.app` sur le web et les mobiles. L’alias facultatif `https://photos.davidberichon.fr` dessert la même instance. Pour séparer des photos familiales de données professionnelles avec deux administrations indépendantes, prévoir deux déploiements, deux bases et deux exports dédiés.

## 1. Préparer le lab

Utiliser le moteur Docker Linux de pc-vanves, avec Compose v2 récent ou v5, Bash, Make, OpenSSL, jq, Buildx et, pour la variante hôte, `nfs-common`. Prévoir au moins 6 Go de RAM, de préférence 8 Go ou plus. Vérifier que le répertoire de données Docker réside sur le SSD local, même si le dépôt est sur NFS. [Prérequis Immich](https://docs.immich.app/install/requirements/).

```bash
docker context show
docker info --format '{{.Name}} {{.DockerRootDir}}'
make test
make local
```

**Premier démarrage sur SSD** — dans un clone neuf sur un disque local, `make local` initialise les fichiers, construit l’image maison `vegito-pictures:server-local` avec Bake sur la plateforme courante, contrôle le stockage et démarre Compose. Poursuivre à la section 3 pour créer le compte administrateur. Les lancements suivants peuvent utiliser `make up PICTURES_RELEASE=local` sans reconstruire. L’option `local` choisit l’image et respecte le stockage déjà configuré dans `.env`.

La photothèque réside dans **`./.containers/data`** sur l’hôte Docker, montée sur `/data`. Bake construit une image réutilisable. Compose détermine le chemin au démarrage. Ni les photos ni `.env` ne sont envoyés à BuildKit ou suivis par Git. Ne pas nettoyer `.containers` comme un cache. PostgreSQL conserve son volume Docker local indépendant. Choisir un clone sur le vrai SSD de l’hôte, et non le workspace distant monté en NFS. Le contrôle vérifie le système de fichiers, pas le type de disque physique.

| Première initialisation | Emplacement des médias |
|---|---|
| `make init` ou `make init STORAGE=ssd` | `./.containers/data`, création du marqueur sur un nouveau dossier uniquement |
| `make init STORAGE=bind` | Partage NFS déjà monté sur `/mnt/immich` par Linux |
| `make init STORAGE=nfs` | Volume NFS monté par Docker |

L’initialisation génère un secret PostgreSQL aléatoire dans `.env` en mode 0600. Elle préserve un fichier existant, même si on change `STORAGE`. Conserver une copie sécurisée du secret et ne jamais régénérer le fichier pour basculer une base en service. Les anciens `.env` sans `PHOTO_STORAGE_MODE` conservent le contrôle NFS. Pour déplacer une bibliothèque, sauvegarder, arrêter les écritures, copier les médias et fichiers cachés, vérifier les copies puis adapter ensemble le mode, le chemin, le marqueur et `COMPOSE_FILE`. Garder la base associée aux originaux.

## 2. Déclarer le partage photo facultatif

Pour un démarrage directement sur NAS, exécuter `make init STORAGE=bind` ou `make init STORAGE=nfs` **avant** tout `make local`. Dans ces deux modes, vérifier `PHOTO_STORAGE_MODE=nfs` et `PHOTO_STORAGE_ID=vegito-pictures-vanves` dans `.env`.

Dans DSM, créer un dossier partagé réservé à Immich. Accorder l’accès NFS en lecture/écriture au seul hôte Docker et vérifier le chemin d’export, la version NFS et les droits des UID/GID après traduction par le NAS. Le chemin `/volume1/photos` et `nas.vanves` sont des exemples. Vérifier que le volume dispose de place pour les originaux, miniatures, transcodages et sauvegardes. Une bibliothèque existante s’importe séparément.

Créer **à la racine du partage NAS** un fichier ordinaire nommé `.vegito-pictures` contenant une ligne `vegito-pictures-vanves`. Cette valeur correspond à `PHOTO_STORAGE_ID`. Le marqueur identifie le partage, il ne sert pas de secret. Ne jamais le créer dans un répertoire local de secours.

### A. Montage sur le lab, recommandé

Sur pc-vanves, après adaptation du chemin et de la version NFS, pour un premier montage sur un point vide et inutilisé :

```bash
sudo mkdir -p /mnt/immich
sudo mount -t nfs -o vers=4.1,rw,hard,tcp nas.vanves:/volume1/photos /mnt/immich
findmnt --mountpoint /mnt/immich -o TARGET,SOURCE,FSTYPE,OPTIONS
```

Pour créer le marqueur depuis le lab, après vérification de la source indiquée par `findmnt`, avec un compte autorisé sur le NAS :

```bash
findmnt -rn --mountpoint /mnt/immich -t nfs,nfs4 >/dev/null &&
  (set -C; printf '%s\n' vegito-pictures-vanves > /mnt/immich/.vegito-pictures)
```

Exemple de ligne persistante pour `/etc/fstab`, à adapter si le NAS nécessite NFSv3 ou un autre chemin. Vérifier la disponibilité de WireGuard et du DNS avant le premier accès.

```fstab
nas.vanves:/volume1/photos /mnt/immich nfs rw,hard,tcp,vers=4.1,_netdev,nofail,x-systemd.automount 0 0
```

Conserver `COMPOSE_FILE=docker-compose.yml` et `UPLOAD_LOCATION=/mnt/immich` dans `.env`. Le bind interdit la création automatique du répertoire.

### B. Montage NFS géré par Docker

Créer le même marqueur directement côté NAS. Remplacer les lignes correspondantes dans `.env`, en gardant **une seule** définition active de `COMPOSE_FILE`.

```dotenv
COMPOSE_FILE=docker-compose.yml:docker-compose.nfs.yml
NAS_ADDRESS=nas.vanves
NAS_EXPORT=/volume1/photos
NFS_VERSION=4.1
```

Le pilote local Docker monte le partage dans un volume nommé `nas-photos` avec `nocopy`. Le démon doit résoudre le nom du NAS et joindre NFS. Si nécessaire, utiliser son IP privée stable. Les paramètres d’un volume Docker existant persistent après modification du fichier. Pour changer d’export, arrêter les écritures, sauvegarder, vérifier le nouveau partage et utiliser un nouveau nom de volume NFS. Conserver le nom du projet pour retrouver la base.

**Les deux modes NAS exigent du NFS.** Au démarrage, le script vérifie le système de fichiers de `/data`, le marqueur et la création puis la suppression d’un fichier temporaire. Si le NAS devient indisponible après le démarrage, un montage `hard` peut bloquer les accès. Rétablir le réseau et le NAS avant de redémarrer. Ne jamais désactiver les contrôles de montage internes d’Immich.

## 3. Premier démarrage privé

Si la pile est déjà lancée via `make local`, passer directement à `make ps` et au contrôle HTTP. Sinon, après initialisation, choisir un chemin de livraison.

- **Avant la première CI**, exécuter `make images VERSION=latest` sur le moteur du lab. Cela charge l’image du serveur pour la plateforme locale. Conserver `PICTURES_RELEASE=latest` et sauter `make pull`. Compose récupère les dépendances manquantes.
- **Après publication**, fixer `PICTURES_RELEASE` dans `.env` à la version Vegito publiée, par exemple `v0.0.1`. Exécuter `make pull`. Ne pas confondre ce tag avec la version amont d’Immich.

```bash
make config
make up
make ps
curl -fsS http://127.0.0.1:2283/api/server/ping
```

`make up` fait d’abord tourner `make check-storage` dans un conteneur éphémère, puis attend les services. Le précontrôle utilise l’image du serveur. L’attente initiale peut nécessiter plus de temps si des modèles sont téléchargés. Consulter `make logs`. `make down` conserve les volumes. Ne pas utiliser `down -v` ni purger les volumes Docker inutilisés de ce moteur sans avoir protégé la base.

Depuis le Mac, ouvrir un tunnel en adaptant l’alias SSH :

```bash
ssh -N -L 12283:127.0.0.1:2283 pc-vanves
```

Ouvrir [la page initiale](http://127.0.0.1:12283), créer immédiatement le premier administrateur, puis un compte utilisateur par personne. N’ouvrir l’accès distant qu’après cette étape. Effectuer un premier envoi de test.

## 4. DNS, WireGuard et Caddy

| Nom | Destination DNS | Rôle |
|---|---|---|
| `pictures.vegito.app` | IP de l’ingress Caddy | URL principale, web et mobiles |
| `photos.davidberichon.fr` | Même ingress | Alias facultatif |

1. Commencer en accès privé. Dans AdGuard Home, créer une réécriture pour chaque nom retenu vers l’IP privée de l’ingress joignable par WireGuard. Vérifier la règle générique `*.vegito.app` déjà en place. Ne pas pointer les noms vers le NAS. Voir [les modèles de zone](deploy/dns.example).
2. Si Caddy tourne dans un autre conteneur ou sur une autre machine, sa boucle locale est distincte. Remplacer `IMMICH_BIND_IP=127.0.0.1` par l’adresse privée précise de pc-vanves que résout `host-lab.vegito.internal` depuis Caddy. Filtrer le port Docker 2283 pour n’autoriser que le proxy sur cette interface. Relancer `make up`. Si Caddy tourne directement sur le même hôte, conserver la boucle locale et utiliser `127.0.0.1:2283` comme upstream.
3. Intégrer [le bloc edge](deploy/Caddyfile.edge) au template Caddy existant. Ajouter l’alias uniquement si son DNS est prêt, puis valider la configuration complète puis la recharger. Pour des noms privés, utiliser un certificat valide obtenu par DNS-01 ou les certificats déjà distribués par l’ingress. Un certificat `*.vegito.app` ne couvre pas `photos.davidberichon.fr`. Avec deux certificats manuels, séparer les blocs et fournir à chacun sa directive `tls`.
4. Si un accès Internet est souhaité, publier les enregistrements A vers l’IP publique de l’ingress et les AAAA seulement si IPv6 fonctionne de bout en bout. Exposer HTTPS sur le proxy. Garder NFS, 2283, PostgreSQL, Valkey et le moteur ML privés. Pour un accès VPN seul, aucune publication A/AAAA publique n’est nécessaire.
5. Conserver la racine du domaine, les en-têtes transférés, les WebSockets et `/.well-known/immich`. Éviter les redirections de connexion intermédiaires devant l’API mobile. Configurer l’URL externe principale dans Immich pour les liens partagés. Tester une vidéo volumineuse sur chaque chemin réseau.

```bash
for host in pictures.vegito.app; do  # ajouter photos.davidberichon.fr si activé
  curl -fsS "https://$host/api/server/ping"
  curl -fsS "https://$host/.well-known/immich"
done
```

[Documentation du reverse proxy](https://docs.immich.app/administration/reverse-proxy/) · [Accès distant](https://docs.immich.app/guides/remote-access/)

## 5. Remplacer Photos iCloud ou la sauvegarde Google Photos

L’appareil photo natif continue à prendre les clichés. Immich devient la galerie consultable et la destination de sauvegarde. Il ne remplace ni la sauvegarde complète d’un iPhone, ni l’intégration système de Photos. Les albums remontent du téléphone vers le serveur. Conserver les anciens services pendant la migration.

### iPhone et iCloud

1. Installer [Immich pour iOS](https://get.immich.app/), saisir `https://pictures.vegito.app` sans suffixe `/api` et se connecter avec son compte personnel.
2. Accorder l’accès complet aux photos et l’actualisation en arrière-plan. Dans Sauvegarde, sélectionner un petit album, activer la sauvegarde et contrôler le résultat depuis le navigateur d’un autre appareil.
3. Étendre à toutes les photos et vidéos voulues. Garder le téléphone en charge, en Wi-Fi, avec le VPN actif si nécessaire. Pour un gros premier transfert, laisser Immich au premier plan. iOS décide des créneaux d’arrière-plan.
4. Avec le stockage optimisé, Immich peut rapatrier les originaux iCloud en cache temporaire. Vérifier l’espace disponible. Pour une photothèque importante, archiver les originaux sur un disque externe depuis Photos sur Mac, puis importer les éléments manquants via l’interface web. Vérifier les Live Photos, albums partagés, dates et versions retouchées.
5. Après la validation et la seconde copie décrites plus bas, suivre [la procédure Apple](https://support.apple.com/fr-fr/102179) pour désactiver uniquement **Synchroniser cet iPhone** dans Réglages → compte Apple → iCloud → Photos. Conserver les originaux si l’espace le permet. Ne pas demander la suppression de la photothèque iCloud.

**Attention** — tant que Photos iCloud synchronise l’appareil, une suppression locale ou la fonction « Libérer de l’espace » peut également supprimer les photos dans iCloud et sur les autres appareils.

### Android et Google Photos

1. Installer [Immich pour Android](https://get.immich.app/), saisir la même URL, autoriser les photos et vidéos, puis sélectionner `Camera` ou `DCIM/Camera` et les autres albums souhaités. Vérifier notamment les captures d’écran et les dossiers de messagerie.
2. Activer la sauvegarde automatique sur Wi-Fi. Si Android suspend les transferts, vérifier les restrictions de batterie et de données en arrière-plan. Contrôler une nouvelle photo après verrouillage et reconnexion.
3. Les médias déjà supprimés du téléphone mais présents dans Google Photos nécessitent un export. Utiliser [Google Takeout](https://takeout.google.com/) pour Google Photos. Conserver les archives et les fichiers JSON associés. Tester un sous-ensemble via l’interface web ou, pour exploiter les métadonnées Takeout, avec [immich-go](https://github.com/simulot/immich-go), outil communautaire dont la compatibilité avec la version serveur est à vérifier. Ne jamais décompresser directement dans `/data`.
4. Après validation, dans Google Photos → profil → Paramètres de Google Photos → Sauvegarde, désactiver la sauvegarde sur chaque appareil concerné. Garder la copie distante pendant la période de contrôle.

[Guide de sauvegarde mobile](https://docs.immich.app/features/mobile-backup/) · [Gestion des suppressions](https://docs.immich.app/features/mobile-app/) · [Exporter avec Google](https://support.google.com/photos/answer/3024190?hl=fr)

## 6. Vérifier les copies et restaurer

Avant de couper le cloud, contrôler depuis le web le plus ancien cliché, une photo récente, les vidéos longues, les dates, les lieux, les albums et les erreurs d’envoi. Télécharger plusieurs originaux, comparer leur empreinte SHA-256 à celle de la source et vérifier la lecture hors ligne. Les doublons et Live Photos peuvent modifier les compteurs.

Le SSD ou le NAS est le stockage principal. Prévoir une deuxième copie indépendante et une copie hors site, par exemple sur le NAS PDC via une sauvegarde chiffrée et versionnée. Protéger ensemble **le contenu complet de `/data` et la base PostgreSQL**. Conserver la version du dépôt, les références des images et le secret dans un coffre distinct.

Exemple de fenêtre de maintenance, avec un répertoire de sauvegarde préexistant et vérifié sur un autre support :

```bash
docker compose stop immich-server
make backup-db BACKUP_DIR=/mnt/backup-immich
# Copier .containers/data ou prendre un snapshot du partage NAS,
# fichiers cachés compris, avant de rétablir les écritures.
make up
```

Le script produit un dump SQL compressé, vérifie le flux gzip et refuse d’écraser un fichier existant. Il ne copie pas les photos. En cas d’échec, vérifier le NAS et relancer `make up` dès que possible. Ne pas sauvegarder les fichiers bruts d’un PostgreSQL en activité par simple copie.

**Exercice de restauration** sur un hôte ou projet isolé, jamais sur la base de production :

1. Utiliser les mêmes versions, un autre nom de projet, un port distinct et une copie isolée de la sauvegarde des médias sur SSD ou NFS. Changer le marqueur et la valeur `PHOTO_STORAGE_ID` du clone. Vérifier les chemins et les volumes.
2. Sur un nouveau volume PostgreSQL vide, démarrer uniquement `docker compose up -d --wait database`. Avant le premier démarrage du serveur, suivre la [procédure SQL de restauration de la version installée](https://docs.immich.app/administration/backup-and-restore/), avec `docker compose exec -T database`, utilisateur `postgres` et base `immich`. Utiliser le dump correspondant au snapshot et le traitement de `search_path` indiqué par la documentation.
3. Exécuter `make up`, vérifier les comptes, les albums et les originaux téléchargés. Consigner la date du test avant toute réduction des anciennes sauvegardes.

## 7. Build DockerSphere et CI

Le workflow [application-main-release.yml](.github/workflows/application-main-release.yml) reprend les cinq jobs des dépôts Android et AI Nestor. En amont, `release-baseline` vérifie la présence d’un tag de version dans l’historique. Sur un dépôt sans version, il crée uniquement le tag léger `v0.0.0` sur le commit racine. Cela permet à `git describe --tags --abbrev=0 HEAD^` de trouver un prédécesseur dès la première publication. Ce tag technique ne publie aucune image. Un push sur `main` appelle les workflows de `vegito-app/local@v1.45.0`. Après `version-changelog`, les jobs `version-metadata` et `build` s’exécutent en parallèle. `release` consolide les résultats puis `finalize` termine la version. Aucun déploiement automatique du lab.

Configurer les droits du dépôt sur les workflows partagés, le runner et ses outils DockerSphere, l’environnement `dev`, l’identité GCP/WIF, le bucket `vegito-app-dev-github-actions-ci-artifacts` et les identifiants de registry comme pour Android. Le runner doit disposer de `docker-registry-login` et `docker-buildx-setup`. Le répertoire des outils est surchargeable via `VEGITO_DOCKER_HELPER_INSTALL_DIR`.

```bash
make test
docker buildx bake -f docker-bake.hcl --print
make plan-ci VERSION=v0.0.1
make docker-tags-md-ci VERSION=v0.0.1
```

| Cible | Effet |
|---|---|
| `make images` | Build local et chargement de la seule plateforme courante |
| `make docker-login` puis `make docker-buildx-setup` | Outils partagés du runner |
| `make images-ci VERSION=v0.0.1` | Publication multiarchitecture amd64/arm64 des deux tags |
| `make docker-tags-md-ci VERSION=v0.0.1` | Liste Markdown versionnée, graphes optionnels via `docker-bake-release-md` |

Le groupe `vegito-pictures-ci` publie `registry-public.vegito.app/vegito-app/vegito-pictures:server-v0.0.1` et `server-latest` pour cette version d’exemple. Les variables `VEGITO_DOCKER_PUBLIC_REPOSITORY` et `VEGITO_DOCKER_CACHE_REPOSITORY` remplacent les préfixes. Le cache de registry est activé par `USE_REGISTRY_CACHE=true`. Seule la cible latest écrit le cache partagé. `ENABLE_LOCAL_CACHE=false` évite un export disque supplémentaire, mais BuildKit conserve son cache interne.

Le plan Bake transmet l’image amont comme contexte externe. Le helper commun lit directement le JSON de Bake. Aucun filtre `docker-release-graph.jq` à maintenir ici. Le rendu Markdown simple avec jq reste disponible hors runner.

Pour monter de version, lire les notes de migration, sauvegarder, actualiser conjointement le Dockerfile, le contexte Bake et l’image ML, puis comparer PostgreSQL et Valkey au Compose de la nouvelle release. Le changement de version majeure PostgreSQL demande une migration dédiée. Valider sur une restauration isolée avant la production.

## Licence

Les scripts, fichiers de configuration et documents propres à cette intégration sont distribués sous [licence MIT](LICENSE). Immich conserve sa [licence GNU AGPL v3](https://github.com/immich-app/immich/blob/v4.0.0/LICENSE). L’image conserve la licence amont et embarque la MIT sous `/opt/vegito/LICENSE`. Pour une redistribution, maintenir accessibles les [sources correspondantes d’Immich](https://github.com/immich-app/immich/tree/v4.0.0), celles de l’intégration et les notices des composants distribués.
