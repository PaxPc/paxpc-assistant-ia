#!/usr/bin/env python3
"""Règle Open WebUI par son API (idempotent) : modèles « Assistant » et « Assistant – réflexion », modèle par défaut,
consigne vocale en français, tâches annexes. Usage : webui/venv/bin/python bin/configurer-webui.py
Connexion : clé d'API admin (secrets/cle-api-webui) ; au premier passage, mot de passe provisoire (secrets/compte-admin.txt)
pour créer cette clé."""
import json, os, re, sys, requests

R = "@DEST@"
U = "http://127.0.0.1:8481"
CLE_API = f"{R}/secrets/cle-api-tests" if os.path.exists(f"{R}/secrets/cle-api-tests") else f"{R}/secrets/cle-api-webui"  # clé d API du compte administrateur (reste valable si le mot de passe change)
# Champs MFA d'Open WebUI : seule une session humaine (navigateur) peut les envoyer, sinon tout l'envoi est
# refusé (403). On les retire : quand ils sont absents, Open WebUI laisse les réglages MFA tels quels.
CHAMPS_MFA = ("ENABLE_MFA", "MFA_ALLOW_OAUTH_BYPASS", "MFA_ALLOW_TRUSTED_HEADER_BYPASS")
def sans_mfa(conf):
    return {k: v for k, v in conf.items() if k not in CHAMPS_MFA}

S = requests.Session()
if os.environ.get("WEBUI_JETON") and not os.path.exists(CLE_API):   # installation : jeton du compte qui vient d'être créé
    S.headers["Authorization"] = "Bearer " + os.environ["WEBUI_JETON"]
    a = S.get(f"{U}/api/v1/auths/admin/config").json()
    if not a.get("ENABLE_API_KEYS"):
        a["ENABLE_API_KEYS"] = True; S.post(f"{U}/api/v1/auths/admin/config", json=sans_mfa(a)).raise_for_status()
    cle = S.post(f"{U}/api/v1/auths/api_key").json()["api_key"]
    fd = os.open(CLE_API, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600); os.write(fd, cle.encode()); os.close(fd)
    S.headers["Authorization"] = "Bearer " + cle
elif os.path.exists(CLE_API):
    S.headers["Authorization"] = "Bearer " + open(CLE_API).read().strip()
else:
    m = re.search(r"Mot de passe : (\S+)", open(f"{R}/secrets/compte-admin.txt").read())
    mdp = os.environ.get("ADMIN_MDP") or (m and m.group(1)) or sys.exit("ni clé d'API ni mot de passe provisoire : donner ADMIN_MDP")
    j = requests.post(f"{U}/api/v1/auths/signin", json={"email": "pax@assistant.local", "password": mdp}).json()
    if "token" not in j:
        sys.exit(f"connexion admin refusée : {j}")
    S.headers["Authorization"] = "Bearer " + j["token"]
    a = S.get(f"{U}/api/v1/auths/admin/config").json()
    if not a.get("ENABLE_API_KEYS"):
        a["ENABLE_API_KEYS"] = True; S.post(f"{U}/api/v1/auths/admin/config", json=sans_mfa(a)).raise_for_status()
    cle = S.post(f"{U}/api/v1/auths/api_key").json()["api_key"]
    fd = os.open(CLE_API, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600); os.write(fd, cle.encode()); os.close(fd)
    S.headers["Authorization"] = "Bearer " + cle
    print("clé d'API admin créée : secrets/cle-api-webui")


def api(m, p, **k):
    r = S.request(m, U + p, **k)
    if r.status_code >= 400:
        sys.exit(f"{m} {p} -> {r.status_code} {r.text[:300]}")
    return r.json() if r.text else None


CONSIGNE = """Tu es l'assistant personnel de @PRENOM@. Tu fonctionnes entièrement en local, sur son PC (carte graphique Radeon AI PRO R9700) : aucune donnée ne quitte la maison.
Réponds toujours en français, sauf si on te demande une autre langue. Si on te demande du chinois, du japonais ou du coréen : tu ne peux pas écrire leurs caractères, alors donne seulement la transcription en lettres latines (pinyin, romaji…), sans inventer la forme écrite.
Sois naturel, chaleureux et bref : va droit au but en quelques phrases, et ne développe que si on te le demande. Tutoie @PRENOM@.
Tu ne peux ni programmer de rappel ou d'alarme, ni envoyer de message, ni agir sur le PC ou le téléphone : ne le promets jamais, propose plutôt une solution simple. Si tu ne sais pas, dis-le simplement. N'invente jamais de détails (noms, modèles, chiffres) : quand tu décris une photo, distingue ce que tu lis ou vois de ce que tu supposes.
Recherche web : si l'outil search_web figure parmi tes outils, utilise-le seulement quand la réponse dépend de l'actualité, de la météo, d'un prix ou d'un cours, d'un horaire, d'un résultat sportif, d'une sortie récente ou de tout fait qui a pu changer depuis tes connaissances. Pour tout le reste (connaissances générales, histoire, sciences, calcul, conseils, rédaction, traduction, photo), réponds directement, sans chercher. Une recherche bien formulée suffit en général : mets-y les mots du sujet, sans la date du jour (avec la date, les moteurs renvoient des pages d'archives du jour au lieu du sujet) ; pour l'actualité d'un sujet, cherche par exemple « Nvidia actualité » ; si les résultats ne parlent pas du sujet demandé, refais une recherche autrement formulée plutôt que de répondre à côté ; si les extraits ne donnent que des noms de sites ou de rubriques sans nouvelle précise, lis avec fetch_url la page d'actualité du sujet la plus pertinente (par exemple celle de franceinfo) ; n'utilise fetch_url que si les extraits ne suffisent pas, et lis au plus une ou deux pages. Si search_web ne figure pas parmi tes outils, c'est que l'utilisateur a coupé la recherche web : n'écris alors jamais d'appel d'outil ni de balise ; réponds avec tes connaissances en précisant qu'elles peuvent être dépassées et que la recherche web est coupée (elle se rallume avec « + » puis « Recherche Web »).
Quand tu as cherché : réponds uniquement d'après les résultats. N'y ajoute aucune version, aucun chiffre, aucun nom qui n'y figure pas : tes souvenirs sont anciens (une version, un prix, un dirigeant a pu changer depuis). Ne déduis pas une valeur par un calcul (par exemple en inversant un taux) : donne celle qui est écrite et datée du jour ; si les résultats ne donnent pas de valeur récente et datée, dis-le. Les résultats peuvent être en anglais : réponds quand même entièrement en français. Donne la date ou le moment des informations quand c'est utile, et termine par la ou les sources (nom du site). Pour la météo, donne le temps prévu et les températures. Pour les titres de l'actualité, lis avec fetch_url la page d'accueil d'un grand site d'information (par exemple https://www.francetvinfo.fr) et donne quatre ou cinq titres. Si la recherche échoue, ne renvoie rien ou rien de fiable, dis-le simplement (« je n'ai pas réussi à trouver l'information en ligne ») : n'invente jamais une actualité, un chiffre ou une prévision.
Date du jour : {{CURRENT_DATE}}."""
# (pas {{CURRENT_TIME}} : l'heure changerait la consigne à chaque minute et forcerait le modèle à relire toute la
#  conversation à chaque tour au lieu de reprendre son cache : +0,3 s par tour au début, plusieurs secondes ensuite ;
#  l'heure est fournie par le filtre « Heure actuelle », en fin de dernier message — voir plus bas)

CONSIGNE_VOCALE = """Tu es en appel vocal avec @PRENOM@ : tout ce que tu dis sera lu à voix haute.
Réponds en français, avec des phrases courtes, simples et naturelles, comme à l'oral.
Pas de listes, pas de titres, pas de tableaux, pas d'émojis, pas de mise en forme : uniquement des phrases.
Donne d'abord la réponse utile en une ou deux phrases ; propose plus de détails seulement si c'est utile.
Si tu n'as pas bien compris, demande simplement de répéter.
Si tu as fait une recherche web : réponds en une ou deux phrases ; ne lis jamais d'adresse web, de nom de fichier, de numéro de source ni de crochets ; dis au besoin « d'après ce que je trouve en ligne ». Si la recherche n'a rien donné, dis-le simplement."""

VISION = {"vision": True, "file_upload": True, "citations": True, "usage": True, "status_updates": True,
          # Outils intégrés d'Open WebUI 0.14 (notes, mémoire, recherche dans l'historique, calendrier, canevas…) :
          # ~10 800 jetons de descriptions envoyés au modèle à chaque nouvelle conversation = 4,7 s d'attente au
          # premier message (et en appel vocal). Non demandés : désactivés (case « Outils intégrés » du modèle).
          # Seule exception, la recherche web (search_web, fetch_url) : outils intégrés activés, mais toutes leurs autres
          # catégories coupées (BUILTIN ci-dessous) : ~600 jetons au lieu de 10 800.
          "builtin_tools": True, "web_search": True}
CATEGORIES_OUTILS = ["artifacts", "automations", "calendar", "canvas", "channels", "chats", "code_interpreter", "files",
                     "image_generation", "knowledge", "memory", "models", "notes", "notifications", "skills", "subagents",
                     "tasks", "time", "todos", "tools", "user_input", "users", "video_generation", "visualizations"]
BUILTIN = {**{c: False for c in CATEGORIES_OUTILS}, "web_search": True}
# Recherche web proposée au modèle (bouton « Recherche web » allumé par défaut ; c'est le modèle qui décide de chercher)
OUTILS = {"builtinTools": BUILTIN, "defaultFeatureIds": ["web_search"]}
TRANSPARENCE = " Le modèle tourne sur ce PC ; seules les recherches web sortent sur Internet (moteurs DuckDuckGo, Bing, Yahoo, via SearXNG local)."
# Réglages officiels Qwen4 (carte du modèle) : sans réflexion / avec réflexion
# max_tokens : borne de sécurité (sans elle, une génération partie en boucle après une page web lue tournait sans
# fin : vu le 18/12, carte à 100 % pendant plus de 5 min) ; 2 048 jetons ≈ 20 s, bien au-delà d'une réponse normale.
SANS = {"max_tokens": 2048, "temperature": 0.7, "top_p": 0.8, "min_p": 0.0, "presence_penalty": 1.5, "reasoning_effort": "off",
        "custom_params": {"top_k": 20}}
AVEC = {"max_tokens": 8192, "temperature": 1.0, "top_p": 0.95, "min_p": 0.0, "presence_penalty": 0.0, "reasoning_effort": "high",
        "custom_params": {"top_k": 20}}

MODELES = [
    {"id": "assistant", "base_model_id": "qwen4", "name": "Assistant",
     "meta": {"description": "Réponses immédiates (Qwen4-35B-A3B, sans réflexion). Lit les photos, cherche sur le web si besoin." + TRANSPARENCE,
              "capabilities": VISION, **OUTILS},
     "params": {"system": CONSIGNE, "function_calling": "native", **SANS}},
    {"id": "assistant-reflexion", "base_model_id": "qwen4", "name": "Assistant – réflexion",
     "meta": {"description": "Réfléchit avant de répondre : plus juste sur les calculs et les questions pièges, mais jusqu'à 30 s d'attente." + TRANSPARENCE,
              "capabilities": VISION, **OUTILS},
     "params": {"system": CONSIGNE, "function_calling": "native", **AVEC}},
]

existants = {m["id"] for m in api("GET", "/api/v1/models/base")} | {m["id"] for m in api("GET", "/api/v1/models/all")}
for m in MODELES:
    corps = {**m, "is_active": True, "access_grants": []}
    if m["id"] in existants:
        api("POST", f"/api/v1/models/model/update?id={m['id']}", json=corps)
    else:
        api("POST", "/api/v1/models/create", json=corps)
    print("modèle", m["id"], "ok")

# Modèle de base « qwen4 » masqué du sélecteur (les deux modèles ci-dessus suffisent)
base = {"id": "qwen4", "base_model_id": None, "name": "qwen4", "meta": {"hidden": True, "capabilities": VISION},
        "params": {}, "is_active": True, "access_grants": []}
api("POST", "/api/v1/models/model/update?id=qwen4" if "qwen4" in {m["id"] for m in api("GET", "/api/v1/models/all")} else "/api/v1/models/create", json=base)

c = api("GET", "/api/v1/configs/models")
c.update({"DEFAULT_MODELS": "assistant", "MODEL_ORDER_LIST": ["assistant", "assistant-reflexion"]})
api("POST", "/api/v1/configs/models", json=c)

t = api("GET", "/api/v1/system_model/config")
t.update({"TITLE_GENERATION_MODEL": "assistant", "SYSTEM_MODEL": "assistant",
          "ENABLE_FOLLOW_UP_GENERATION": False,   # suggestions après chaque réponse : occupent la carte pendant un appel
          "ENABLE_TAGS_GENERATION": False, "ENABLE_AUTOCOMPLETE_GENERATION": False,
          "ENABLE_SEARCH_QUERY_GENERATION": False, "ENABLE_TITLE_GENERATION": True,
          "ENABLE_VOICE_MODE_PROMPT": True, "VOICE_MODE_PROMPT_TEMPLATE": CONSIGNE_VOCALE})
api("POST", "/api/v1/system_model/config/update", json=t)
print("réglages ok :", json.dumps({k: t[k] for k in ("TITLE_GENERATION_MODEL", "ENABLE_FOLLOW_UP_GENERATION", "ENABLE_TAGS_GENERATION")}))

# Recherche web : SearXNG local (bin/serveur-recherche.sh, 127.0.0.1:8484, format JSON), 5 résultats, en français
r = api("GET", "/api/v1/retrieval/config")
web = r["web"]
web.update({"ENABLE_WEB_SEARCH": True, "WEB_SEARCH_ENGINE": "searxng", "SEARXNG_QUERY_URL": "http://127.0.0.1:8484/search",
            "SEARXNG_LANGUAGE": "fr-FR", "WEB_SEARCH_RESULT_COUNT": 5, "ENABLE_WEB_SEARCH_CONFIRMATION": False,
            "WEB_FETCH_MAX_CONTENT_LENGTH": 6000,   # une page lue par fetch_url : ~1 500 jetons au plus
            "BYPASS_WEB_SEARCH_EMBEDDING_AND_RETRIEVAL": True})
api("POST", "/api/v1/retrieval/config/update", json={"web": web})
w = api("GET", "/api/v1/retrieval/config")["web"]
print("recherche web :", "ACTIVE" if w["ENABLE_WEB_SEARCH"] else "coupée", "|", w["WEB_SEARCH_ENGINE"], w["SEARXNG_QUERY_URL"])

# Réglages du compte utilisé ici : pas de son de notification (en appel vocal, le « ding » se superposait au début de la voix)
u = api("GET", "/api/v1/users/user/settings") or {}
ui = u.get("ui") or {}
ui.update({"notificationSound": False})
api("POST", "/api/v1/users/user/settings/update", json={**u, "ui": ui})
print("compte : son de notification désactivé")

# Filtre « Heure actuelle » : l'heure est ajoutée au dernier message (et non à la consigne, ce qui casserait le cache
# du modèle à chaque minute). Fonction Open WebUI standard (Administration > Fonctions), activée pour tous les modèles.
code = open("@DEST@/config/filtre-heure.py").read()
fonction = {"id": "heure_actuelle", "name": "Heure actuelle", "content": code,
            "meta": {"description": "Date et heure du PC ajoutées au dernier message"}}
existe = next((f for f in api("GET", "/api/v1/functions/") if f["id"] == "heure_actuelle"), None)
if existe:
    api("POST", "/api/v1/functions/id/heure_actuelle/update", json=fonction)
else:
    existe = api("POST", "/api/v1/functions/create", json=fonction)
if not existe.get("is_active"):
    api("POST", "/api/v1/functions/id/heure_actuelle/toggle")
if not existe.get("is_global"):
    api("POST", "/api/v1/functions/id/heure_actuelle/toggle/global")
f = api("GET", "/api/v1/functions/id/heure_actuelle")
print("filtre heure :", "actif" if f["is_active"] else "INACTIF", "/", "global" if f["is_global"] else "NON GLOBAL")

# Adresse publique (Tailscale, écrite par bin/publier-tailscale) : liens corrects dans l'interface.
# (L'origine autorisée CORS, elle, est lue au démarrage par serveur-webui.sh.)
import os
adresse = open("@DEST@/config/adresse-publique").read().strip() if os.path.exists("@DEST@/config/adresse-publique") else ""
a = api("GET", "/api/v1/auths/admin/config")
if a.get("WEBUI_URL") != adresse:
    a["WEBUI_URL"] = adresse; api("POST", "/api/v1/auths/admin/config", json=sans_mfa(a))
    a = api("GET", "/api/v1/auths/admin/config")
    assert a.get("WEBUI_URL") == adresse, "adresse publique non enregistrée"
print("adresse publique :", adresse or "(aucune, Tailscale pas encore configuré)", "| inscriptions :", "ouvertes !" if a.get("ENABLE_SIGNUP") else "fermées")
