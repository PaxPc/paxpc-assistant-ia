#!/usr/bin/env bash
# Open WebUI (interface, marque d'origine inchangée) sur 127.0.0.1:8481, branché sur les serveurs locaux.
# Les variables ci-dessous ne servent qu'au PREMIER démarrage (ensuite la configuration vit dans webui/data/webui.db,
# modifiable dans Réglages d'administration) ; bin/configurer-webui.py applique les réglages par l'API.
source @DEST@/bin/commun.sh
export DATA_DIR=$R/webui/data HF_HOME=$R/modeles/hf SENTENCE_TRANSFORMERS_HOME=$R/modeles/hf/hub
export HOST=127.0.0.1 PORT=$PORT_WEBUI
export WEBUI_SECRET_KEY=$(cat $R/secrets/webui-secret-key)
ADRESSE=$(cat $R/config/adresse-publique 2>/dev/null)   # https://<pc>.<tailnet>.ts.net, écrite à l'étape Tailscale
export WEBUI_URL=${ADRESSE:-http://127.0.0.1:$PORT_WEBUI}
export CORS_ALLOW_ORIGIN="http://127.0.0.1:$PORT_WEBUI;http://localhost:$PORT_WEBUI${ADRESSE:+;$ADRESSE}"
# Tout local : aucune vérification de mise à jour, aucun téléchargement, aucune télémétrie
export OFFLINE_MODE=true HF_HUB_OFFLINE=1 TRANSFORMERS_OFFLINE=1 SCARF_NO_ANALYTICS=true DO_NOT_TRACK=true ANONYMIZED_TELEMETRY=false
export ENABLE_OLLAMA_API=false OPENAI_API_BASE_URL=http://127.0.0.1:$PORT_MODELE/v1 OPENAI_API_KEY=$(cat $R/secrets/cle-modele)
export DEFAULT_LOCALE=fr-FR ENABLE_SIGNUP=false ENABLE_COMMUNITY_SHARING=false ENABLE_WEB_SEARCH=true WEB_SEARCH_ENGINE=searxng SEARXNG_QUERY_URL=http://127.0.0.1:$PORT_RECHERCHE/search ENABLE_IMAGE_GENERATION=false
export RAG_EMBEDDING_MODEL=sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2
export AUDIO_STT_ENGINE=openai AUDIO_STT_OPENAI_API_BASE_URL=http://127.0.0.1:$PORT_DICTEE/v1 AUDIO_STT_OPENAI_API_KEY=local AUDIO_STT_MODEL=whisper-1
export AUDIO_TTS_ENGINE=openai AUDIO_TTS_OPENAI_API_BASE_URL=http://127.0.0.1:$PORT_VOIX/v1 AUDIO_TTS_OPENAI_API_KEY=local AUDIO_TTS_MODEL=tts-1 AUDIO_TTS_VOICE=siwis
# Recherche web (SearXNG, 127.0.0.1:8484) : lancée ici, dans le même service systemd qu'Open WebUI, pour ne rien
# installer hors du projet (pas de nouvelle unité dans ~/.config/systemd/user). Elle démarre et s'arrête avec
# Open WebUI (systemd arrête tout le groupe de processus du service), et redémarre seule si elle s'arrête.
( while :; do $R/bin/serveur-recherche.sh >> $R/logs/recherche.log 2>&1 </dev/null; echo "$(date '+%F %T') SearXNG arrêté, relance dans 3 s" >> $R/logs/recherche.log; sleep 3; done ) &
exec $R/webui/venv/bin/open-webui serve --host 127.0.0.1 --port $PORT_WEBUI
