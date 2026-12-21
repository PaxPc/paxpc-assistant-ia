#!/usr/bin/env bash
# Qwen4-35B-A3B (UD-IQ4_XS) + vision, llama.cpp ROCm sur la R9700, API OpenAI sur 127.0.0.1:8480.
# Réflexion : laissée en automatique. Chaque modèle d'Open WebUI envoie reasoning_effort (« off » pour Assistant,
# « high » pour Assistant – réflexion) ; un client qui ne précise rien obtient le défaut officiel de Qwen4 (high).
# Ne PAS fixer --reasoning off ni reasoning_effort côté serveur : le modèle de conversation de Qwen4 rejette alors
# (erreur 500) les requêtes qui demandent l'autre réglage (« Conflicting thinking settings »).
# Grammaire par défaut (config/sans-cjk.gbnf) : interdit les caractères chinois/japonais/coréens, qui s'échappaient
# parfois dans les réponses françaises (1 sur 75 mesuré, tests/langue/melange.py) ; coût en vitesse : nul (mesuré).
# Échantillonnage par défaut = réglages officiels « sans réflexion » (temp 0.7, top-p 0.8, top-k 20, min-p 0, presence 1.5).
source @DEST@/bin/commun.sh
H=$(hip_r9700); [[ -n $H ]] || { echo "R9700 (gfx1201) introuvable" >&2; exit 1; }
export HIP_VISIBLE_DEVICES=$H LD_LIBRARY_PATH=$R/moteur/llama
# Mémoire de l'hôte enregistrée auprès de la carte : verrouillée plutôt que « paginée ». Sinon le noyau (compactage)
# la déplace, la carte doit évincer ses files de calcul, et l'ordonnanceur MES de la R9700 finit par ne plus répondre
# -> réinitialisation de la carte (vu le 18/12 : 3 réinitialisations). Réglage et mesures : ROCm, cf. NOTES §15.
export HSA_USERPTR_FOR_PAGED_MEM=0
# Réglages du moteur : « normal » (usage courant) ou « prudent » (enquête sur les blocages du 18/12, survenus tous deux
# sur le canal 1 quand le modèle reprenait une conversation en cache juste après une recherche web). Le mode prudent coupe
# en une fois les suspects : décodage spéculatif MTP, réutilisation du cache de conversation (chaque requête relit toute
# la conversation ; ni cache en RAM ni points de reprise), lots réduits (512/256 au lieu de 2048/512), une seule
# conversation à la fois. Choix : fichier config/reglages-modele (une ligne : normal|prudent) ou MODELE_REGLAGES.
REGLAGES=${MODELE_REGLAGES:-$(head -1 $R/config/reglages-modele 2>/dev/null)}; REGLAGES=${REGLAGES:-b-cache-lots}   # configuration figée le 19/12 (sans fichier : celle-ci, jamais « normal »)
case $REGLAGES in
  normal)  MOTEUR=(-np 2 --kv-unified --spec-type draft-mtp --spec-draft-n-max 2) ;;
  prudent) MOTEUR=(-np 1 --no-cache-prompt --cache-ram 0 --ctx-checkpoints 0 -b 512 -ub 256) ;;
  # Essais du 19/12 : mode prudent + UN seul réglage remis.
  prudent-mtp)   MOTEUR=(-np 1 --no-cache-prompt --cache-ram 0 --ctx-checkpoints 0 -b 512 -ub 256 --spec-type draft-mtp --spec-draft-n-max 2) ;;
  # Point 3 (19/12 après-midi) : à partir de prudent-mtp, on remet le cache morceau par morceau.
  b-cache)       MOTEUR=(-np 1 --cache-ram 0 --ctx-checkpoints 0 -b 512 -ub 256 --spec-type draft-mtp --spec-draft-n-max 2) ;;
  b-cache-ram)   MOTEUR=(-np 1 --ctx-checkpoints 0 -b 512 -ub 256 --spec-type draft-mtp --spec-draft-n-max 2) ;;
  # FIGÉE le 19/12 à 15:12 pour le tournage : un canal, cache réutilisé dans le canal, MTP, lots par défaut.
  b-cache-lots)  MOTEUR=(-np 1 --cache-ram 0 --ctx-checkpoints 0 --spec-type draft-mtp --spec-draft-n-max 2) ;;
  prudent-cache) MOTEUR=(-np 1 -b 512 -ub 256) ;;   # cache de conversation, cache en RAM et points de reprise : valeurs par défaut
  *) echo "réglages inconnus : $REGLAGES (normal|prudent|prudent-mtp|prudent-cache)" >&2; exit 1 ;;
esac
echo "=== réglages du moteur : $REGLAGES (${MOTEUR[*]})"
echo "=== $(date '+%F %T') serveur-modele : VRAM avant chargement $(vram_mio) Mio"
exec $R/moteur/llama/llama-server -m "$MODELE" --mmproj "$VISION" --alias qwen4 \
  --host 127.0.0.1 --port $PORT_MODELE --api-key-file $R/secrets/cle-modele \
  -ngl 999 -c $CONTEXTE "${MOTEUR[@]}" --jinja --no-webui --metrics \
  --load-mode mmap --lazy-mode on -ot per_layer_token_embd=CPU \
  --image-min-tokens 1024 --image-max-tokens 4096 \
  --temp 0.7 --top-p 0.8 --top-k 20 --min-p 0 --presence-penalty 1.5 \
  --grammar-file $R/config/sans-cjk.gbnf
