"""
title: Heure actuelle
description: Ajoute la date et l'heure du PC au dernier message envoyé au modèle (pour « quelle heure est-il ? »), sans toucher à la consigne. Les messages précédents de la conversation gardent la note qu'ils avaient quand ils ont été envoyés (v1.2) : le début de la conversation reste identique d'un tour à l'autre, donc le cache du modèle reste valable (sinon tout ce qui suit le message précédent, résultats de recherche compris, était relu à chaque tour). Si l'utilisateur a coupé la recherche web (« + » puis « Recherche Web »), le dit aussi au modèle, pour qu'il n'écrive pas d'appel d'outil en texte brut.
version: 1.2
"""
import hashlib, json, os, threading
from datetime import datetime

# Notes déjà envoyées : (conversation, rang du message, empreinte du texte) -> note. En mémoire + copie sur disque
# (survit à un redémarrage d'Open WebUI). Bornée aux NOTES_MAX dernières.
FICHIER = "@DEST@/webui/data/notes-heure.json"
NOTES_MAX = 5000
_verrou = threading.Lock()
try:
    NOTES = json.load(open(FICHIER))
except Exception:
    NOTES = {}


def _cle(chat, rang, texte):
    return f"{chat}|{rang}|{hashlib.sha1(texte.encode()).hexdigest()[:16]}"


def _texte(contenu):
    if isinstance(contenu, str): return contenu
    if isinstance(contenu, list): return "".join(c.get("text", "") for c in contenu if isinstance(c, dict))
    return ""


def _ajouter(message, note):
    contenu = message.get("content")
    if isinstance(contenu, str):
        message["content"] = contenu + note
    elif isinstance(contenu, list):  # message avec image(s)
        contenu.append({"type": "text", "text": note.strip()})

JOURS = ["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche"]
MOIS = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]


class Filter:
    def inlet(self, body: dict, __user__: dict | None = None, __metadata__: dict | None = None) -> dict:
        messages = body.get("messages") or []
        if not messages or messages[-1].get("role") != "user":
            return body
        n = datetime.now().astimezone()  # fuseau du PC
        note = f"\n\n(Information automatique, à n'utiliser que si c'est utile : nous sommes le {JOURS[n.weekday()]} {n.day} {MOIS[n.month-1]} {n.year}, il est {n.hour} h {n.minute:02d}.)"
        if (body.get("features") or {}).get("web_search") is False:
            note += ("\n(La recherche web est coupée par l'utilisateur dans cette conversation : tu n'as aucun outil. "
                     "N'écris ni appel d'outil ni balise. Réponds avec tes connaissances en précisant qu'elles peuvent être "
                     "dépassées, et que la recherche se rallume avec « + » puis « Recherche Web ».)")
        chat = (__metadata__ or {}).get("chat_id") or (body.get("metadata") or {}).get("chat_id")
        utilisateur = [i for i, m in enumerate(messages) if m.get("role") == "user"]
        if chat:
            with _verrou:
                for rang, i in enumerate(utilisateur[:-1]):          # messages précédents : leur note d'origine
                    ancienne = NOTES.get(_cle(chat, rang, _texte(messages[i].get("content"))))
                    if ancienne: _ajouter(messages[i], ancienne)
                NOTES[_cle(chat, len(utilisateur) - 1, _texte(messages[-1].get("content")))] = note
                if len(NOTES) > NOTES_MAX:
                    for k in list(NOTES)[: len(NOTES) - NOTES_MAX]: del NOTES[k]
                try:
                    tmp = FICHIER + ".tmp"; json.dump(NOTES, open(tmp, "w"), ensure_ascii=False); os.replace(tmp, FICHIER)
                except Exception:
                    pass
        _ajouter(messages[-1], note)
        return body
