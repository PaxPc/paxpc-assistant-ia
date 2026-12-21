#!/usr/bin/env bash
# SearXNG (recherche web de l'assistant) sur 127.0.0.1:8484 uniquement. Réglages : recherche/settings.yml.
source @DEST@/bin/commun.sh
export SEARXNG_SETTINGS_PATH=${SEARXNG_SETTINGS_PATH:-$R/recherche/settings.yml}
export SEARXNG_SECRET=$(cat $R/secrets/searxng-secret)
# Port : celui de assistant.conf, sauf instance de test (RECHERCHE_PORT_TEST, ex. tests/recherche/test-echec.sh).
PORT=${RECHERCHE_PORT_TEST:-${PORT_RECHERCHE:-8484}}
# granian accepte d'écouter à plusieurs sur un même port (vu le 18/12 : une instance de test sans réseau partageait
# 8484 avec la vraie) : on refuse de démarrer si le port est déjà pris.
if ss -Hltn "sport = :$PORT" 2>/dev/null | grep -q .; then echo "Port $PORT déjà utilisé : SearXNG non lancé."; exit 1; fi
export GRANIAN_HOST=127.0.0.1 GRANIAN_PORT=$PORT GRANIAN_INTERFACE=wsgi GRANIAN_WORKERS=1 GRANIAN_BLOCKING_THREADS=8
cd $R/recherche/searxng-src
exec $R/recherche/venv/bin/granian searx.webapp:app
