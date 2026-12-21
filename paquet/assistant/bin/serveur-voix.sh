#!/usr/bin/env bash
# Voix de réponse : serveur local compatible API OpenAI /v1/audio/speech sur 127.0.0.1:8483.
source @DEST@/bin/commun.sh
# processeur : torch ne voit aucune carte -> serveur_voix.py prend Kokoro ONNX sur le processeur
if [[ $VOIX_MATERIEL == processeur ]]; then export HIP_VISIBLE_DEVICES=-1; else export HIP_VISIBLE_DEVICES=$(hip_r9700); fi
echo "=== $(date '+%F %T') voix sur : $VOIX_MATERIEL"
export PORT_VOIX HF_HOME=$R/voix/modeles/hf HF_HUB_OFFLINE=1
# Mémoire de l'hôte enregistrée auprès de la carte : verrouillée plutôt que « paginée ». Sinon le noyau (compactage)
# la déplace, la carte doit évincer ses files de calcul, et l'ordonnanceur MES de la R9700 finit par ne plus répondre
# -> réinitialisation de la carte (vu le 18/12 : 3 réinitialisations). Réglage et mesures : ROCm, cf. NOTES §15.
export HSA_USERPTR_FOR_PAGED_MEM=0
cd $R/voix && exec $R/voix/venv/bin/python -I serveur_voix.py
