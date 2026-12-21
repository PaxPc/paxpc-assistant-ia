# Assistant IA local — installeur

Un assistant IA qui tourne **entièrement sur votre PC** : vous lui écrivez, vous lui montrez une photo, vous
lui dictez une question au micro ou vous lui parlez comme au téléphone. Il peut aussi chercher sur le web.
Rien n'est envoyé à un service d'IA en ligne.

L'installeur est **un seul petit fichier** (`installer-assistant-ia.run`, 71 ko). Il télécharge ensuite chaque
modèle et chaque logiciel **depuis sa source d'origine** (Hugging Face, GitHub, PyPI, archive Ubuntu). Chaque
fichier a une version figée et est vérifié par son empreinte SHA-256.

## Ce qu'il vous faut

| | |
|---|---|
| Système | **Ubuntu 26.04** (version Bureau) |
| Carte graphique | **AMD Radeon AI PRO R9700, 32 Go** (obligatoire : l'installeur s'arrête sans elle) |
| Mémoire vive | 16 Go au minimum, 32 Go recommandés |
| Place sur le disque | **80 Go libres** dans votre dossier personnel (et 6 Go sur le disque système) |
| À télécharger | modèles d'IA : **35,8 Go** (mesuré) ; environnements Python ≈ 10 Go et logiciels Ubuntu en plus (estimation) |
| Durée | **54 min** de téléchargement des modèles + **26 min 38 s** d'installation (mesures, voir ci-dessous) |
| Micro | facultatif (dictée et appel vocal) |

### Durées mesurées

- Téléchargement réel des modèles d'IA (35,8 Go, cache vide) : **54 min 25 s** (3 265 s, soit environ 11 Mo/s).
- Installation complète sur un Ubuntu 26.04 neuf, modèles déjà en cache : **26 min 38 s** (logiciels,
  compilation pour la carte, environnements Python, essai final).
- Ces deux mesures ont été faites séparément. Sur votre PC, l'installeur mesure votre débit et **annonce la
  taille à télécharger, la place nécessaire et une durée estimée avant de commencer**.

## Installer

1. Téléchargez l'installeur (lien permanent vers la dernière version) :
   https://github.com/PaxPc/paxpc-assistant-ia/releases/latest/download/installer-assistant-ia.run
   (Facultatif : vérifiez son empreinte avec le fichier `SHA256SUMS` : `sha256sum -c SHA256SUMS`.)
2. Ouvrez **Fichiers** → **Téléchargements**. Faites un **clic droit** sur le fichier → **Propriétés**, activez
   **« Exécutable comme programme »**, puis fermez la fenêtre. Ubuntu exige cette étape pour tout fichier
   téléchargé.
3. **Clic droit** sur le fichier → **« Exécuter comme un programme »**. Une fenêtre de terminal s'ouvre.
4. Répondez aux questions, toutes posées **au début** :
   - votre prénom (l'assistant vous appellera ainsi ; vous pouvez laisser vide) ;
   - un e-mail et un mot de passe pour le **compte de l'assistant**. Ce compte reste sur votre PC, ce n'est pas
     un compte en ligne et aucun message n'est envoyé à cet e-mail. Notez-les bien ;
   - le mot de passe de votre session Ubuntu (rien ne s'affiche pendant la frappe, c'est normal).
5. Laissez l'ordinateur travailler. À la fin, l'installeur propose (facultatif) de configurer l'accès depuis
   votre téléphone avec Tailscale. Vous pourrez le faire plus tard depuis le menu
   « Assistant IA — téléphone ».

Autre méthode, identique : ouvrez un **Terminal** et tapez `bash ~/Téléchargements/installer-assistant-ia.run`.

**Coupure Internet, PC éteint, fenêtre fermée ?** Relancez de la même façon : l'installation reprend là où elle
s'était arrêtée, sans retélécharger ce qui est déjà là.

## Utiliser

- Double-cliquez sur **« Démarrer l'assistant »** (bureau). Au premier double-clic, choisissez
  **« Autoriser le lancement »** si Ubuntu le demande. L'assistant s'ouvre dans le navigateur : connectez-vous
  avec l'e-mail et le mot de passe choisis à l'installation.
- Écrivez, joignez une photo, dictez (icône micro) ou lancez un appel vocal (icône de casque).
- **« Arrêter l'assistant »** libère la carte graphique (pour jouer, monter une vidéo…).

## Désinstaller

Menu des applications → **« Désinstaller l'assistant IA »**. Vos conversations sont d'abord sauvegardées dans
`Documents`. Le désinstalleur propose aussi de retirer les logiciels système ajoutés par l'installation, et
Tailscale s'il a été installé par l'assistant.

## Dépannage

| Problème | Solution |
|---|---|
| Double-cliquer le fichier `.run` l'ouvre dans l'éditeur de texte | Normal sur Ubuntu 26.04 : utilisez le clic droit → **« Exécuter comme un programme »** (étapes 2 et 3). |
| « Exécuter comme un programme » n'apparaît pas | L'étape 2 (Propriétés → « Exécutable comme programme ») n'a pas été faite. |
| « R9700 introuvable » ou « Mémoire vidéo insuffisante » | La carte R9700 32 Go est obligatoire. Vérifiez qu'elle est bien branchée et reconnue (`lspci | grep -i vga`). |
| « Espace disque insuffisant » | Libérez de la place (80 Go dans votre dossier personnel) puis relancez. |
| L'installation s'est arrêtée (coupure, erreur) | Lisez le message affiché, puis relancez l'installeur : il reprend où il en était. Journal détaillé : `~/assistant-ia/.installeur/journal.txt` (dossier caché : Ctrl+H pour l'afficher). |
| L'icône ne fait rien la première fois | Clic droit sur l'icône → **« Autoriser le lancement »**. |
| Mot de passe du compte de l'assistant oublié | Il n'est écrit nulle part. Désinstallez (vos conversations sont gardées dans Documents) puis réinstallez. |
| L'assistant est lent ou ne répond pas | Fermez les jeux et logiciels qui utilisent la carte, puis « Arrêter l'assistant » et « Démarrer l'assistant ». |

## Contenu du dépôt

| Dossier | Rôle |
|---|---|
| `installeur/entete.sh` | Le script d'installation (vérifications, questions, téléchargements, compilation, icônes). |
| `installeur/telechargements.txt` | Liste des modèles téléchargés : adresse d'origine, taille, empreinte SHA-256. |
| `installeur/paquets-apt.txt` | Paquets Ubuntu installés (archive officielle). |
| `installeur/fabriquer.sh` | Assemble le fichier `.run` (en-tête + archive). |
| `paquet/assistant/` | Scripts et réglages de l'assistant, copiés tels quels dans le fichier `.run` publié. |
| `paquet/ajouts/` | Scripts propres à l'installeur (création du compte, téléphone, désinstalleur). |
| `paquet/verrous/` | Versions Python exactes installées (Open WebUI, voix, recherche). |

Le contenu de `paquet/assistant/` est préparé à partir de l'assistant de l'auteur par un script privé (qui
remplace ses chemins personnels) ; ce script n'est pas publié. `paquet/assistant/` est exactement ce que
contient le fichier `.run` de la release.

## Licences

Le code de ce dépôt est sous licence **MIT** (fichier `LICENSE`). Les modèles et logiciels téléchargés gardent
leur propre licence : voir **`LICENCES.md`**, qui contient aussi la mention obligatoire de la voix SIWIS.

L'interface est **Open WebUI**, un projet open source indépendant, utilisé tel quel. Tailscale est un service
indépendant, facultatif, utilisé avec votre propre compte. Aucun des deux n'est partenaire de ce projet.
