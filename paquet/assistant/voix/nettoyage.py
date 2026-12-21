"""Texte à prononcer : retire ce qui ne se dit pas (markdown, liens, adresses, renvois de sources, émojis, puces).
Partagé par le serveur de voix et les tests (tests/navigateur/test_recherche.py), pour tester exactement ce qui est dit."""
import re

_EMOJI = re.compile("[\U0001F000-\U0001FAFF\U00002600-\U000027BF\U0001F900-\U0001F9FF\ufe0f]")


def nettoyer(t: str) -> str:
    t = re.sub(r"```.*?```", " ", t, flags=re.S)
    t = re.sub(r"!\[[^\]]*\]\([^)]*\)", " ", t)
    t = re.sub(r"\[([^\]]+)\]\([^)]*\)", r"\1", t)
    t = re.sub(r"https?://\S+|www\.\S+", " ", t)
    # Renvois de sources de la recherche web : [1], [2, 3], [1][2] (vu le 18/12 en appel vocal : « … vent [3]. »)
    t = re.sub(r"\s*\[\d+(?:\s*[,;–-]\s*\d+)*\]", "", t)
    t = _EMOJI.sub(" ", t)
    t = re.sub(r"[*_`#>|~]+", " ", t)
    t = re.sub(r"^\s*[-•]\s+", "", t, flags=re.M)
    t = t.replace("€", " euros ").replace("%", " pour cent ")
    t = re.sub(r"\s+", " ", t).strip()
    return re.sub(r"\s+([.,;:!?])", r"\1", t)
