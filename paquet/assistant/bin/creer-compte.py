#!/usr/bin/env python3
"""Crée le compte administrateur d'Open WebUI (premier compte = administrateur), pendant l'installation.
Lit sur l'entrée standard une ligne JSON {"nom", "email", "mot_de_passe"} (jamais d'argument de commande ni de fichier)
et écrit sur la sortie standard le jeton de session (utilisé en mémoire par l'installeur pour régler Open WebUI)."""
import json, sys, urllib.request, urllib.error
d = json.loads(sys.stdin.readline())
corps = json.dumps({"name": d["nom"], "email": d["email"], "password": d["mot_de_passe"], "profile_image_url": ""}).encode()
q = urllib.request.Request("http://127.0.0.1:8481/api/v1/auths/signup", corps, {"Content-Type": "application/json"})
try:
    r = json.load(urllib.request.urlopen(q, timeout=60))
except urllib.error.HTTPError as e:
    sys.exit(f"refus d'Open WebUI : {e.code} {e.read().decode()[:200]}")
if r.get("role") != "admin" or not r.get("token"):
    sys.exit(f"compte créé sans droits d'administrateur ({r.get('role')}) : une installation précédente existe déjà")
print(r["token"])
