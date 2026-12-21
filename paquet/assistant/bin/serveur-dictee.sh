#!/usr/bin/env bash
# Dictée : whisper.cpp (ROCm, R9700), large-v3-turbo, français, API OpenAI /v1/audio/transcriptions sur 127.0.0.1:8482.
source @DEST@/bin/commun.sh
export LD_LIBRARY_PATH=$R/dictee/whispercpp
if [[ $DICTEE_MATERIEL == processeur ]]; then SANS_CARTE="-ng"; export HIP_VISIBLE_DEVICES=-1; else SANS_CARTE=""; export HIP_VISIBLE_DEVICES=$(hip_r9700); fi
echo "=== $(date '+%F %T') dictée sur : $DICTEE_MATERIEL"
# Mémoire de l'hôte enregistrée auprès de la carte : verrouillée plutôt que « paginée ». Sinon le noyau (compactage)
# la déplace, la carte doit évincer ses files de calcul, et l'ordonnanceur MES de la R9700 finit par ne plus répondre
# -> réinitialisation de la carte (vu le 18/12 : 3 réinitialisations). Réglage et mesures : ROCm, cf. NOTES §15.
export HSA_USERPTR_FOR_PAGED_MEM=0
# --convert écrit un .wav temporaire dans le dossier courant : pas dans ~ (indexé par localsearch), mais ici.
cd $R/dictee/travail || exit 1
exec $R/dictee/whispercpp/whisper-server -m "$WHISPER" --host 127.0.0.1 --port $PORT_DICTEE \
  -l fr -fa -t 8 $SANS_CARTE --no-timestamps --convert --inference-path /v1/audio/transcriptions
