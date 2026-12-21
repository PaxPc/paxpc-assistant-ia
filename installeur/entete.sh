#!/usr/bin/env bash
# =====================================================================================================
#  Assistant IA local — installeur
#  Pour : Ubuntu 26.04 + carte AMD Radeon AI PRO R9700 (32 Go)
#  Lancer avec :   bash installer-assistant-ia.run
#  Tout se fait sur votre PC : le modèle, la dictée et la voix tournent sur votre carte graphique. Seules les
#  recherches web sortent sur Internet. Questions posées au début (prénom, e-mail et mot de passe du compte, mot de
#  passe de l'ordinateur), puis plus rien jusqu'à la fin. On peut relancer l'installeur : il reprend où il s'est arrêté.
# =====================================================================================================
set -uo pipefail
VERSION_INSTALLEUR="@VERSION@"
DEST="${ASSISTANT_DEST:-$HOME/assistant-ia}"
SOI="$(readlink -f "$0")"
export DEBIAN_FRONTEND=noninteractive USER="${USER:-$(id -un)}"
LLAMA_COMMIT=c4b6890f8ae6051f1e6be32637de1319fc58fb61
LLAMA_SHA=dce19d85f88755e2d5b193ecaf4b0571486569867d0469a3744ccb9a22847198
WHISPER_COMMIT=231638a0717b7822784297e5980965ffcec05810
SEARXNG_COMMIT=f1f69fe65001de5f02b325c04257c223351b4a12
UV_VERSION=0.13.17; PYTHON_VERSION=3.12.16
PAQUETS_APT=(@PAQUETS_APT@)
PYTHON_GO=10      # paquets Python téléchargés (Open WebUI, PyTorch ROCm pour la voix, SearXNG), mesuré sur machine vierge
ESPACE_GO=@ESPACE_GO@
PORTS=(8480 8481 8482 8483 8484)

# ---------- affichage ----------------------------------------------------------------------------------
if [[ -t 1 ]]; then V=$'\e[32m'; R_=$'\e[31m'; J=$'\e[33m'; B=$'\e[36m'; G=$'\e[1m'; N=$'\e[0m'; else V= R_= J= B= G= N=; fi
ETAPE=0; NB_ETAPES=9
etape() { ETAPE=$((ETAPE+1)); echo; echo "${G}${B}━━ Étape $ETAPE/$NB_ETAPES : $* ━━${N}"; echo "=== étape $ETAPE : $*" >&3; }
ok()    { echo "${V}✔ $*${N}"; }
info()  { echo "  $*"; }
alerte(){ echo "${J}⚠ $*${N}"; }
echec() { echo; echo "${R_}${G}✖ $1${N}"; shift; for l in "$@"; do echo "${R_}  $l${N}"; done
          echo; echo "  Rien n'est perdu : corrigez le problème puis relancez l'installeur, il reprendra où il s'est arrêté."
          echo "  Journal détaillé : $JOURNAL"; exit 1; }
octets_go() { awk -v o="$1" 'BEGIN{printf "%.1f", o/1e9}' | tr . ,; }
taille() { if (( $1 >= 1000000000 )); then echo "$(octets_go "$1") Go"; elif (( $1 >= 1000000 )); then echo "$(( $1/1000000 )) Mo"; else echo "$(( ($1+999)/1000 )) ko"; fi; }

[[ $EUID -eq 0 ]] && { echo "Ne lancez pas l'installeur avec sudo : lancez-le normalement (bash $(basename "$SOI"))."; exit 1; }
mkdir -p "$DEST/.installeur" 2>/dev/null || { echo "Impossible de créer $DEST"; exit 1; }
JOURNAL="$DEST/.installeur/journal.txt"
exec 3>>"$JOURNAL"; echo "=== $(date '+%F %T') installeur $VERSION_INSTALLEUR ===" >&3
journal() { "$@" >&3 2>&1; }
T_DEBUT=$(date +%s)
export XDG_CACHE_HOME="$DEST/.cache" MIOPEN_USER_DB_PATH="$DEST/.cache/miopen-db" MIOPEN_CUSTOM_CACHE_DIR="$DEST/.cache/miopen"
[[ -f $DEST/.installeur/caches-avant.txt ]] || for d in .cache/comgr .cache/miopen .config/miopen .triton .cache/torch .cache/Microsoft; do [[ -e $HOME/$d ]] && echo "$d"; done > "$DEST/.installeur/caches-avant.txt"

# archive intégrée (scripts de l'assistant, liste des téléchargements, versions Python figées)
TMPX=$(mktemp -d); trap 'rm -rf "$TMPX"' EXIT
LIGNE=$(awk '/^__ARCHIVE_ASSISTANT__$/{print NR+1; exit}' "$SOI")
tail -n +"$LIGNE" "$SOI" | tar -xz -C "$TMPX" || { echo "Le fichier de l'installeur est abîmé (archive illisible) : retéléchargez-le."; exit 1; }
mapfile -t FICHIERS < <(grep -v '^#' "$TMPX/installeur/telechargements.txt" | grep .)

echo "${G}Assistant IA local — installation (version $VERSION_INSTALLEUR)${N}"
echo "Dossier d'installation : $DEST"

# =====================================================================================================
etape "vérification de l'ordinateur"
. /etc/os-release 2>/dev/null
if [[ ${ID:-} == ubuntu && ${VERSION_ID:-} == 26.04 ]]; then ok "Ubuntu 26.04 détecté."
else
  alerte "Ce système est « ${PRETTY_NAME:-inconnu} ». L'assistant n'a été testé que sur Ubuntu 26.04."
  [[ ${ASSISTANT_FORCER:-} == 1 ]] || echec "Installation arrêtée : système non pris en charge." "Pour essayer quand même : ASSISTANT_FORCER=1 bash $(basename "$SOI")"
fi
[[ $(uname -m) == x86_64 ]] || echec "Processeur non pris en charge ($(uname -m)) : il faut un PC x86_64."
CARTE=""
for d in /sys/bus/pci/devices/*; do
  [[ $(cat "$d/vendor" 2>/dev/null) == 0x1002 && $(cat "$d/device" 2>/dev/null) == 0x7551 ]] && CARTE=$d && break
done
[[ -n $CARTE ]] || echec "Carte graphique AMD Radeon AI PRO R9700 introuvable." \
  "Cartes détectées : $(lspci 2>/dev/null | grep -iE 'vga|display|3d' | cut -d: -f3- | paste -sd';')" \
  "L'assistant a besoin de cette carte (32 Go de mémoire vidéo)."
ok "Carte AMD Radeon AI PRO R9700 détectée ($(basename "$CARTE"))."
[[ -r $CARTE/mem_info_vram_total ]] || echec "Le pilote AMD (amdgpu) ne gère pas la carte." "Vérifiez qu'Ubuntu est à jour, puis redémarrez l'ordinateur."
VRAM=$(cat "$CARTE/mem_info_vram_total")
(( VRAM >= 30000000000 )) || echec "Mémoire vidéo insuffisante : $(( VRAM / 1073741824 )) Go (il faut la version 32 Go de la carte)."
ok "Mémoire vidéo : $(( (VRAM + 536870912) / 1073741824 )) Go."
MEM_KO=$(awk '/MemTotal/{print $2}' /proc/meminfo)
(( MEM_KO >= 15000000 )) || echec "Mémoire vive insuffisante : $((MEM_KO/1000000)) Go (16 Go au minimum, 32 Go recommandés)."
(( MEM_KO >= 30000000 )) || alerte "Mémoire vive : $((MEM_KO/1000000)) Go. 32 Go sont recommandés."
for p in "${PORTS[@]}"; do
  if ss -Hltn "sport = :$p" 2>/dev/null | grep -q . && ! systemctl --user is-active -q assistant-webui 2>/dev/null; then
    echec "Le port $p est déjà utilisé par un autre programme." "L'assistant utilise les ports 8480 à 8484 : fermez le programme qui l'occupe puis relancez."
  fi
done
# ce qui reste à télécharger
RESTE=0; TOTAL_MODELES=0
for l in "${FICHIERS[@]}"; do IFS='|' read -r c t s u <<<"$l"; TOTAL_MODELES=$((TOTAL_MODELES+t))
  if [[ -f $DEST/$c && $(stat -c %s "$DEST/$c") == "$t" ]]; then :; elif [[ -f $DEST/$c.part ]]; then RESTE=$((RESTE+t-$(stat -c %s "$DEST/$c.part"))); else RESTE=$((RESTE+t)); fi
done
[[ -x $DEST/voix/venv/bin/python && -x $DEST/webui/venv/bin/open-webui ]] || RESTE=$((RESTE + PYTHON_GO*1000000000))
LIBRE=$(df -B1 --output=avail "$DEST" | tail -1)
DEJA=$(du -sb "$DEST" 2>/dev/null | cut -f1)
BESOIN=$(( ESPACE_GO*1000000000 - DEJA )); (( BESOIN < 0 )) && BESOIN=0
(( LIBRE >= BESOIN )) || echec "Espace disque insuffisant : $(octets_go "$LIBRE") Go libres, il en faut $(octets_go "$BESOIN") Go." \
  "Libérez de la place (Corbeille, Téléchargements…) puis relancez."
ok "Espace disque : $(octets_go "$LIBRE") Go libres (besoin : $(octets_go "$BESOIN") Go)."
LIBRE_RACINE=$(df -B1 --output=avail / | tail -1)
(( LIBRE_RACINE >= 6000000000 )) || echec "Espace insuffisant sur le disque système : $(octets_go "$LIBRE_RACINE") Go libres, il en faut 6 Go."
# débit mesuré (8 s sur un fichier de Hugging Face) -> durée estimée
# (curl n'est pas installé sur un Ubuntu 26.04 vierge : wget, présent d'office, sert à la mesure)
DEBIT=$(( $(timeout 9 wget -q --no-hsts -O - "https://huggingface.co/ggerganov/whisper.cpp/resolve/5359861c739e955e79d9a303bcbc70fb988958b1/ggml-large-v3-turbo.bin" 2>/dev/null | head -c 400000000 | wc -c) / 8 ))
[[ ${DEBIT:-0} -gt 0 ]] || echec "Pas d'accès à Internet (huggingface.co injoignable)." "Vérifiez la connexion puis relancez."
DUREE_DL=$(( RESTE / DEBIT )); DUREE_TOT=$(( DUREE_DL + 30*60 ))
ok "Connexion Internet : $(( DEBIT/1000000 )) Mo/s mesurés."
echo
echo "${G}  À télécharger : $(octets_go "$RESTE") Go   •   Espace disque requis : $(octets_go "$BESOIN") Go   •   Durée estimée : $(( DUREE_TOT/3600 )) h $(( DUREE_TOT%3600/60 )) min${N}"
info "(téléchargement ≈ $(( DUREE_DL/60 )) min à ce débit, puis ≈ 30 min de compilation et d'installation)"

# =====================================================================================================
etape "vos informations (posées maintenant, puis l'installation se fait seule)"
PRENOM=""
if [[ ! -f $DEST/.installeur/compte-cree ]]; then
  info "L'assistant vous tutoie et vous appelle par votre prénom (laisser vide : il ne vous nommera pas)."
  read -rp "  Votre prénom : " PRENOM < /dev/tty
  PRENOM=$(printf '%s' "$PRENOM" | tr -cd "[:alpha:] '-" | cut -c1-30)
  echo
  info "Compte de l'assistant : il protège l'accès à vos conversations (sur ce PC et depuis votre téléphone)."
  info "Ce n'est pas un compte en ligne : il reste sur ce PC. Notez bien l'e-mail et le mot de passe choisis."
  while :; do
    read -rp "  E-mail (sert d'identifiant, aucun message n'y est envoyé) : " EMAIL < /dev/tty
    [[ $EMAIL =~ ^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$ ]] && break
    echo "  Adresse invalide (exemple : prenom@exemple.fr)."
  done
  while :; do
    IFS= read -rsp "  Mot de passe du compte (8 caractères au moins) : " MDP_COMPTE < /dev/tty; echo
    (( ${#MDP_COMPTE} >= 8 )) || { echo "  Trop court."; continue; }
    IFS= read -rsp "  Retapez-le : " MDP2 < /dev/tty; echo
    [[ $MDP_COMPTE == "$MDP2" ]] && { MDP2=; break; }
    echo "  Les deux saisies diffèrent, recommencez."
  done
  ok "Compte noté (il sera créé à la fin ; le mot de passe n'est écrit nulle part)."
else
  ok "Compte déjà créé lors d'une installation précédente."
fi
info "Installation des logiciels : Ubuntu demande maintenant le mot de passe de votre session (rien ne s'affiche, c'est normal)."
mot_de_passe() {   # sudo-rs (Ubuntu 26.04) n'affiche ses invites qu'en anglais : demandé ici en français
  sudo -n true 2>/dev/null && return 0
  local mdp i
  for i in 1 2 3; do
    IFS= read -rsp "  Mot de passe de l'ordinateur ($USER) : " mdp < /dev/tty || return 1; echo
    printf '%s\n' "$mdp" | sudo -S -p "" -v 2>/dev/null && { mdp=; return 0; }
    (( i < 3 )) && echo "  Mot de passe incorrect, réessayez."
  done
  mdp=; return 1
}
mot_de_passe || echec "Mot de passe refusé : l'installation des logiciels est impossible sans lui."
( while true; do sleep 50; sudo -n true 2>/dev/null || exit; kill -0 $$ 2>/dev/null || exit; done ) & GARDE_SUDO=$!
trap 'kill $GARDE_SUDO 2>/dev/null; rm -rf "$TMPX"' EXIT
ok "C'est tout pour les questions. Vous pouvez laisser l'ordinateur travailler."

# =====================================================================================================
etape "logiciels système (ROCm, compilateur, outils) et réglage mémoire"
dpkg-query -W -f='${Package}\n' 2>/dev/null | sort > "$DEST/.installeur/paquets-avant.txt"
info "Mise à jour de la liste des logiciels…"
journal sudo apt-get update || echec "La mise à jour de la liste des logiciels a échoué (apt-get update)."
info "Installation de ${#PAQUETS_APT[@]} paquets (ROCm, compilateur, Python, ffmpeg…). 5 à 15 minutes."
journal sudo apt-get install -y --no-install-recommends -o Dpkg::Use-Pty=0 "${PAQUETS_APT[@]}" </dev/null \
  || echec "L'installation des paquets a échoué." "Fermez « Logiciels » ou toute mise à jour en cours, puis relancez." "Détail : fin du journal $JOURNAL"
dpkg-query -W -f='${Package}\n' | sort | comm -13 "$DEST/.installeur/paquets-avant.txt" - >> "$DEST/.installeur/paquets-ajoutes.txt"
sort -u -o "$DEST/.installeur/paquets-ajoutes.txt" "$DEST/.installeur/paquets-ajoutes.txt"
ok "Logiciels installés."
for g in render video; do
  id -nG "$USER" | tr ' ' '\n' | grep -qx $g || { journal sudo usermod -aG $g "$USER" && echo $g >> "$DEST/.installeur/groupes-ajoutes.txt"; }
done
# Réglage mémoire du noyau (le même que sur le PC de référence) : le compactage proactif de la mémoire déplace des pages
# que la carte utilise, ce qui a contribué aux blocages de la R9700 observés le 18/12/2026. Annulé par la désinstallation.
if [[ ! -f /etc/sysctl.d/90-assistant-ia.conf ]]; then
  cat /proc/sys/vm/compaction_proactiveness > "$DEST/.installeur/compaction-avant.txt"
  printf '%s\n' "# Assistant IA local (R9700) : pas de compactage proactif de la mémoire. Retiré par la désinstallation." \
    "vm.compaction_proactiveness = 0" | journal sudo tee /etc/sysctl.d/90-assistant-ia.conf
fi
journal sudo sysctl -q -w vm.compaction_proactiveness=0
ok "Réglage mémoire appliqué (vm.compaction_proactiveness = 0)."
if ! [[ -r /dev/kfd && -w /dev/kfd ]]; then
  alerte "Accès à la carte pour le calcul (/dev/kfd) pas encore actif : il le sera après redémarrage de l'ordinateur."
  KFD_A_REDEMARRER=1
fi

# =====================================================================================================
etape "copie de l'assistant"
cp -a "$TMPX/assistant/." "$DEST/" || echec "Copie impossible dans $DEST."
cp "$TMPX/installeur/desinstaller" "$DEST/desinstaller" || echec "Copie du désinstalleur impossible."
chmod +x "$DEST"/bin/* "$DEST/desinstaller"
PRENOM_FICHIER="$DEST/.installeur/prenom"; [[ -n $PRENOM || ! -f $PRENOM_FICHIER ]] && printf '%s' "$PRENOM" > "$PRENOM_FICHIER"
P=$(cat "$PRENOM_FICHIER"); NOM_CONSIGNE="${P:-l’utilisateur}"
grep -rlI '@DEST@' "$DEST" --exclude-dir=.installeur --exclude-dir=modeles --exclude-dir=venv 2>/dev/null | xargs -r sed -i "s#@DEST@#$DEST#g"
grep -rlI '@PRENOM@' "$DEST/bin" 2>/dev/null | xargs -r sed -i "s#@PRENOM@#${NOM_CONSIGNE//#/}#g"
mkdir -p "$DEST"/{logs,secrets,dictee/travail,moteur,modeles/qwen4,modeles/vision,modeles/whisper,webui/data}
chmod 700 "$DEST/secrets"
for s in cle-modele searxng-secret webui-secret-key; do
  [[ -s $DEST/secrets/$s ]] || ( umask 077; head -c 32 /dev/urandom | base64 | tr -d '/+=\n' > "$DEST/secrets/$s" )
done
ok "Assistant copié dans $DEST."

# =====================================================================================================
etape "téléchargement des modèles d'IA ($(octets_go "$TOTAL_MODELES") Go, reprise automatique en cas de coupure)"
barre() { # fichier.part taille_totale pid
  local p=$1 tot=$2 pid=$3 t0 o0 o pct n v reste
  t0=$(date +%s); o0=$(stat -c %s "$p" 2>/dev/null || echo 0)
  while kill -0 "$pid" 2>/dev/null; do
    o=$(stat -c %s "$p" 2>/dev/null || echo 0); pct=$(( o*100/tot )); n=$(( pct*30/100 ))
    v=$(( (o-o0) / ( $(date +%s)-t0+1 ) ))
    if (( v > 0 )); then reste=$(( (tot-o)/v )); reste="$((reste/60)) min $((reste%60)) s"; else reste="…"; fi
    [[ -t 1 ]] && printf '\r  [%-30s] %3d %%  %s / %s Go  %s Mo/s  reste %s   ' "$(printf '%*s' $n '' | tr ' ' '#')" $pct \
      "$(octets_go "$o")" "$(octets_go "$tot")" "$(( v/1000000 ))" "$reste"
    sleep 1
  done; [[ -t 1 ]] && echo
}
telecharger() { # chemin taille sha url
  local c="$DEST/$1" t=$2 s=$3 u=$4 nom; nom=$(basename "$1"); mkdir -p "$(dirname "$c")"
  if [[ -f $c && $(stat -c %s "$c") == "$t" ]]; then
    if [[ $(cat "$c.verifie" 2>/dev/null) == "$s $(stat -c %Y "$c")" ]]; then ok "$nom déjà présent et vérifié."; return 0; fi
    info "Vérification de l'intégrité de $nom (déjà présent)…"
    if [[ $(sha256sum "$c" | cut -d' ' -f1) == "$s" ]]; then echo "$s $(stat -c %Y "$c")" > "$c.verifie"; ok "$nom déjà présent et vérifié."; return 0; fi
    alerte "$nom est présent mais abîmé (empreinte incorrecte) : il est supprimé et retéléchargé."; rm -f "$c" "$c.verifie"
  fi
  info "$nom ($(taille "$t")) depuis $(echo "$u" | cut -d/ -f3-5)"
  local essai rc pid
  for essai in $(seq 1 30); do
    curl -sL --fail -C - --connect-timeout 30 --speed-limit 20000 --speed-time 60 -o "$c.part" "$u" 2>>"$JOURNAL" & pid=$!
    barre "$c.part" "$t" $pid; wait $pid; rc=$?
    [[ -f $c.part && $(stat -c %s "$c.part") -ge $t ]] && break
    [[ $rc == 22 || $rc == 33 ]] && [[ -f $c.part && $(stat -c %s "$c.part") -gt $t ]] && rm -f "$c.part"
    alerte "Connexion interrompue (code $rc). Nouvelle tentative $essai/30 dans 10 s… (la partie déjà téléchargée est gardée)"
    sleep 10
  done
  [[ -f $c.part && $(stat -c %s "$c.part") == "$t" ]] || echec "Téléchargement de $nom impossible après 30 tentatives." "Relancez l'installeur plus tard : il reprendra où il s'est arrêté."
  info "Vérification de l'intégrité de $nom…"
  [[ $(sha256sum "$c.part" | cut -d' ' -f1) == "$s" ]] || { rm -f "$c.part"; echec "Le fichier $nom est abîmé (empreinte incorrecte) : il a été supprimé." "Relancez l'installeur pour le retélécharger."; }
  mv "$c.part" "$c"; echo "$s $(stat -c %Y "$c")" > "$c.verifie"; ok "$nom téléchargé et vérifié."
}
for l in "${FICHIERS[@]}"; do IFS='|' read -r c t s u <<<"$l"; telecharger "$c" "$t" "$s" "$u"; done
# caches Hugging Face (lecture hors ligne) : révision désignée par refs/main
mkdir -p "$DEST/voix/modeles/hf/hub/models--hexgrad--Kokoro-82M/refs" "$DEST/modeles/hf/hub/models--sentence-transformers--paraphrase-multilingual-MiniLM-L12-v2/refs"
printf f3ff3571791e39611d31c381e3a41a3af07b4987 > "$DEST/voix/modeles/hf/hub/models--hexgrad--Kokoro-82M/refs/main"
printf e8f8c211226b894fcb81acc59f3b34ba3efd5f42 > "$DEST/modeles/hf/hub/models--sentence-transformers--paraphrase-multilingual-MiniLM-L12-v2/refs/main"
find "$DEST/modeles" "$DEST/voix/modeles" -name '*.verifie' -path '*/hf/*' -delete   # rien d'étranger dans les caches HF

# =====================================================================================================
etape "compilation du moteur d'IA pour la R9700 (llama.cpp et whisper.cpp, 10 à 25 minutes)"
SRC="$DEST/.installeur/sources"; mkdir -p "$SRC"
export HIPCXX="$(hipconfig -l 2>/dev/null)/clang" HIP_PATH="$(hipconfig -R 2>/dev/null)"
compiler() { # nom commit sha|- url cible options cible_cmake
  local nom=$1 commit=$2 sha=$3 url=$4 cible=$5 opts=$6 tgt=$7
  if [[ -f $DEST/$cible/.commit && $(cat "$DEST/$cible/.commit") == "$commit" && -x $DEST/$cible/$tgt ]]; then ok "$nom déjà compilé."; return; fi
  info "Téléchargement des sources de $nom (commit ${commit:0:7})…"
  journal curl -sL --fail --retry 5 -o "$SRC/$nom.tar.gz" "$url" || echec "Téléchargement des sources de $nom impossible."
  if [[ $sha != - && $(sha256sum "$SRC/$nom.tar.gz" | cut -d' ' -f1) != "$sha" ]]; then
    echo "empreinte des sources de $nom : $(sha256sum "$SRC/$nom.tar.gz")" >&3
    alerte "L'archive des sources de $nom diffère de l'empreinte attendue (GitHub peut la régénérer) : le commit ${commit:0:7} est quand même celui demandé."
  fi
  rm -rf "$SRC/$nom"; mkdir -p "$SRC/$nom"; tar -xzf "$SRC/$nom.tar.gz" -C "$SRC/$nom" --strip-components=1 || echec "Archive des sources de $nom abîmée."
  info "Compilation de $nom (le ventilateur du processeur peut accélérer, c'est normal)…"
  journal cmake -S "$SRC/$nom" -B "$SRC/$nom/build" -DGGML_HIP=ON -DGPU_TARGETS=gfx1201 -DCMAKE_BUILD_TYPE=Release $opts \
    || echec "Préparation de la compilation de $nom impossible (cmake)." "Détail : $JOURNAL"
  journal cmake --build "$SRC/$nom/build" -j"$(nproc)" --target "$tgt" || echec "Compilation de $nom impossible." "Détail : $JOURNAL"
  rm -rf "${DEST:?}/$cible"; mkdir -p "$DEST/$cible"
  cp -a "$SRC/$nom/build/bin/$tgt" "$DEST/$cible/"
  find "$SRC/$nom/build" -name '*.so*' -exec cp -a {} "$DEST/$cible/" \;
  echo "$commit" > "$DEST/$cible/.commit"; rm -rf "$SRC/$nom" "$SRC/$nom.tar.gz"
  ok "$nom compilé."
}
compiler llama.cpp $LLAMA_COMMIT $LLAMA_SHA "https://github.com/ggml-org/llama.cpp/archive/$LLAMA_COMMIT.tar.gz" moteur/llama \
  "-DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF -DLLAMA_USE_PREBUILT_UI=OFF" llama-server
compiler whisper.cpp $WHISPER_COMMIT - "https://github.com/ggml-org/whisper.cpp/archive/$WHISPER_COMMIT.tar.gz" dictee/whispercpp \
  "-DWHISPER_BUILD_TESTS=OFF" whisper-server

# =====================================================================================================
etape "environnements Python : Open WebUI, voix, recherche web (≈ $PYTHON_GO Go à télécharger)"
export UV_PYTHON_INSTALL_DIR="$DEST/outils/python" UV_CACHE_DIR="$DEST/.installeur/cache-uv" UV_PYTHON_PREFERENCE=only-managed UV_HTTP_TIMEOUT=300
UV="$DEST/outils/venv-uv/bin/uv"
if [[ ! -x $UV ]]; then
  journal python3 -m venv "$DEST/outils/venv-uv" && journal "$DEST/outils/venv-uv/bin/pip" install -q --disable-pip-version-check "uv==$UV_VERSION" \
    || echec "Installation de l'outil Python « uv » impossible." "Détail : $JOURNAL"
fi
journal "$UV" python install "$PYTHON_VERSION" || echec "Installation de Python $PYTHON_VERSION impossible." "Détail : $JOURNAL"
venv() { # nom fichier_verrou [options uv]
  local nom=$1 verrou=$2; shift 2
  if [[ -f $DEST/$nom/venv/.complet && $(cat "$DEST/$nom/venv/.complet") == "$(sha256sum < "$verrou" | cut -c1-16)" ]]; then ok "Environnement « $nom » déjà prêt."; return; fi
  [[ -x $DEST/$nom/venv/bin/python ]] || journal "$UV" venv -q -p "$PYTHON_VERSION" "$DEST/$nom/venv" || echec "Création de l'environnement Python « $nom » impossible."
  local essai
  for essai in 1 2 3; do
    VIRTUAL_ENV="$DEST/$nom/venv" journal "$UV" pip install --no-progress "$@" -r "$verrou" && { sha256sum < "$verrou" | cut -c1-16 > "$DEST/$nom/venv/.complet"; ok "Environnement « $nom » prêt."; return; }
    alerte "Installation des paquets Python de « $nom » interrompue (tentative $essai/3), nouvel essai dans 10 s…"; sleep 10
  done
  echec "Installation des paquets Python de « $nom » impossible." "Détail : $JOURNAL"
}
info "Open WebUI (interface) : ≈ 4 Go…"
venv webui "$TMPX/verrous/webui.txt"
info "Voix (Kokoro sur la carte, PyTorch ROCm) : ≈ 5 Go…"
venv voix "$TMPX/verrous/voix.txt" --index-url https://download.pytorch.org/whl/rocm7.2 --extra-index-url https://pypi.org/simple --index-strategy unsafe-best-match
info "Recherche web (SearXNG, commit ${SEARXNG_COMMIT:0:7})…"
if [[ ! -f $DEST/recherche/searxng-src/.commit || $(cat "$DEST/recherche/searxng-src/.commit") != "$SEARXNG_COMMIT" ]]; then
  journal curl -sL --fail --retry 5 -o "$SRC/searxng.tar.gz" "https://github.com/searxng/searxng/archive/$SEARXNG_COMMIT.tar.gz" || echec "Téléchargement de SearXNG impossible."
  rm -rf "$DEST/recherche/searxng-src"; mkdir -p "$DEST/recherche/searxng-src"
  tar -xzf "$SRC/searxng.tar.gz" -C "$DEST/recherche/searxng-src" --strip-components=1 || echec "Archive de SearXNG abîmée."
  rm -f "$SRC/searxng.tar.gz"
  # version figée (l'archive n'a pas d'historique git)
  printf 'VERSION_STRING = "2026.12.18+%s"\nVERSION_TAG = "2026.12.18+%s"\nDOCKER_TAG = "2026.12.18-%s"\nGIT_URL = "https://github.com/searxng/searxng"\nGIT_BRANCH = "master"\n' \
    "${SEARXNG_COMMIT:0:7}" "${SEARXNG_COMMIT:0:7}" "${SEARXNG_COMMIT:0:7}" > "$DEST/recherche/searxng-src/searx/version_frozen.py"
  echo "$SEARXNG_COMMIT" > "$DEST/recherche/searxng-src/.commit"; rm -f "$DEST/recherche/venv/.complet"
fi
venv recherche "$TMPX/verrous/recherche.txt"
if ! "$DEST/recherche/venv/bin/python" -c "import searx" 2>/dev/null; then
  VIRTUAL_ENV="$DEST/recherche/venv" journal "$UV" pip install --no-progress --no-deps --no-build-isolation -e "$DEST/recherche/searxng-src" \
    || echec "Installation de SearXNG impossible." "Détail : $JOURNAL"
fi
ok "SearXNG prêt."
rm -rf "$DEST/.installeur/cache-uv"

# =====================================================================================================
etape "services, icônes et compte"
mkdir -p "$HOME/.config/systemd/user"
for u in "$DEST"/systemd/*; do journal systemctl --user link "$u"; done
journal systemctl --user daemon-reload
"$DEST/bin/installer-icones" >&3 2>&1 || alerte "Icônes du bureau non créées (détail : $JOURNAL)."
APPS="$HOME/.local/share/applications"; mkdir -p "$APPS"
menu() { # fichier nom commentaire icône script
  printf '%s\n' "[Desktop Entry]" "Type=Application" "Name=$2" "Comment=$3" "Exec=ptyxis --new-window -- $DEST/bin/fenetre $5" \
    "Icon=$4" "Terminal=false" "Categories=Utility;" > "$APPS/$1"; chmod 755 "$APPS/$1"; }
menu demarrer-assistant.desktop "Démarrer l'assistant" "Assistant IA local sur la R9700" media-playback-start "$DEST/bin/demarrer-assistant"
menu arreter-assistant.desktop "Arrêter l'assistant" "Arrête l'assistant IA et libère la carte graphique" media-playback-stop "$DEST/bin/arreter-assistant"
menu assistant-ia-telephone.desktop "Assistant IA — téléphone" "Utiliser l'assistant depuis son téléphone (Tailscale)" phone "$DEST/bin/telephone"
menu desinstaller-assistant-ia.desktop "Désinstaller l'assistant IA" "Supprime l'assistant IA (vos conversations sont gardées dans Documents)" edit-delete "$DEST/desinstaller"
ok "Icônes « Démarrer l'assistant » et « Arrêter l'assistant » sur le bureau ; « téléphone » et « Désinstaller » dans le menu des applications."

if [[ -n ${KFD_A_REDEMARRER:-} ]]; then
  alerte "La carte n'est pas encore accessible : redémarrez l'ordinateur, puis relancez l'installeur pour finir (création du compte et essai)."
  exit 0
fi
info "Premier démarrage de l'assistant (chargement du modèle sur la carte, 1 à 2 minutes)…"
ASSISTANT_SANS_NAVIGATEUR=1 ASSISTANT_SANS_DIALOGUE=1 journal "$DEST/bin/demarrer-assistant" \
  || echec "Le premier démarrage de l'assistant a échoué." "Détail : $JOURNAL et $DEST/logs/"
ok "Assistant démarré sur la carte."
if [[ ! -f $DEST/.installeur/compte-cree ]]; then
  JETON=$(printf '%s\n' "$(python3 -c 'import json,sys; print(json.dumps({"nom": sys.argv[1] or "Utilisateur", "email": sys.argv[2], "mot_de_passe": sys.stdin.readline().rstrip("\n")}))' \
           "$P" "$EMAIL" <<<"$MDP_COMPTE")" | "$DEST/webui/venv/bin/python" -I "$DEST/bin/creer-compte.py" 2>>"$JOURNAL")
  MDP_COMPTE=
  [[ -n $JETON ]] || echec "Création du compte impossible." "Détail : $JOURNAL"
  echo "$EMAIL" > "$DEST/.installeur/compte-cree"
  ok "Compte créé : $EMAIL"
fi
WEBUI_JETON=${JETON:-} journal "$DEST/webui/venv/bin/python" -I "$DEST/bin/configurer-webui.py" </dev/null \
  || echec "Réglage d'Open WebUI impossible." "Détail : $JOURNAL"
JETON=
ok "Open WebUI réglé (modèles « Assistant » et « Assistant – réflexion », voix, dictée, recherche web, filtre d'heure)."

# =====================================================================================================
etape "vérification finale"
CLE=$(cat "$DEST/secrets/cle-api-webui" 2>/dev/null)
essai() { curl -s -m 180 http://127.0.0.1:8481/api/chat/completions -H "Authorization: Bearer $CLE" -H 'Content-Type: application/json' \
  -d "{\"model\":\"assistant\",\"stream\":false,\"messages\":[{\"role\":\"user\",\"content\":\"$1\"}]}" | python3 -c 'import json,sys; print(json.load(sys.stdin)["choices"][0]["message"]["content"])' 2>/dev/null; }
REP=$(essai "Combien font 12 fois 15 ? Réponds par le nombre seulement.")
if [[ $REP == *180* ]]; then ok "L'IA répond sur la R9700 (« 12 × 15 » → $REP)."; else alerte "Réponse inattendue de l'IA : « ${REP:0:80} » (détail : $DEST/logs/)"; fi
ASSISTANT_SANS_DIALOGUE=1 "$DEST/bin/arreter-assistant" >&3 2>&1
echo "$VERSION_INSTALLEUR" > "$DEST/.installeur/version"
DUREE=$(( $(date +%s)-T_DEBUT )); echo "durée=${DUREE}s" >&3
echo
echo "${G}${V}━━ Installation terminée en $((DUREE/60)) min $((DUREE%60)) s ━━${N}"
echo "  • Pour commencer : double-cliquez sur « Démarrer l'assistant » (bureau). Il s'ouvre dans le navigateur ;"
echo "    connectez-vous avec : $(cat "$DEST/.installeur/compte-cree")"
echo "  • Au premier double-clic, choisissez « Autoriser le lancement » si Ubuntu le demande."
echo "  • Écrivez, joignez une photo, dictez (micro), ou lancez un appel vocal (icône de casque)."
echo "  • Pour libérer la carte graphique : « Arrêter l'assistant »."
echo "  • Licences et mentions : $DEST/LICENCES.md"
echo
echo "${G}Facultatif : utiliser l'assistant depuis votre téléphone (Tailscale, réseau privé entre VOS appareils).${N}"
read -rp "  Le configurer maintenant ? (plus tard : « Assistant IA — téléphone » dans le menu) [o/N] " r < /dev/tty
[[ $r == [oOyY]* ]] && "$DEST/bin/telephone"
exit 0
__ARCHIVE_ASSISTANT__
