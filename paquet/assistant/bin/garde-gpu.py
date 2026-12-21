#!/usr/bin/env python3
"""Chien de garde de l'assistant : arrête tout, sans relance, si la R9700 se bloque.

Lit la trace (logs/trace/trace-AAAAMMJJ.tsv, écrite par trace-gpu.py), le journal du noyau et les compteurs du modèle
(llama-server --metrics). Déclenche si :
  1. la carte se réinitialise ou son ordonnanceur ne répond plus (noyau : « GPU reset », « MES failed to respond »,
     « VRAM is lost », « ring … timeout ») ;
  2. la trace affiche « bloque » (lecture de la carte sans réponse) sur 2 lignes de suite ;
  3. la carte reste à ≥ 99 % pendant SEUIL_S secondes alors que le modèle n'avance pas (compteur de décodage
     inchangé, ou compteurs injoignables, ou modèle inactif : la charge vient alors d'ailleurs).
     (18/12 : tâche 14449 bloquée 5 min 22 s à 100 %, 70 W, sans un seul jeton.)
Action : coupe la charge (modèle, puis dictée et voix), arrête Open WebUI, écrit logs/ARRET-GARDE.txt (message lu au
prochain lancement, qui bloque aussi le démarrage automatique), notifie, puis arrête l'ensemble (trace comprise après
POST_S secondes, pour garder la suite de l'incident). Rien n'est relancé.

Simulation (tests/garde/simuler.sh) : GARDE_TRACE, GARDE_JOURNAL_CMD, GARDE_METRICS, GARDE_SYSTEMCTL, GARDE_MESSAGE,
GARDE_SEUIL_S, GARDE_POST_S, GARDE_PAS remplacent fichiers, commandes et délais.
"""
import datetime, glob, os, re, subprocess, sys, threading, time, urllib.request

R = "@DEST@"
E = os.environ.get
SEUIL_S = float(E("GARDE_SEUIL_S", "90"))
POST_S = float(E("GARDE_POST_S", "30"))
PAS = float(E("GARDE_PAS", "2"))
MESSAGE = E("GARDE_MESSAGE", R + "/logs/ARRET-GARDE.txt")
SYSTEMCTL = E("GARDE_SYSTEMCTL", "systemctl").split()
JOURNAL_CMD = E("GARDE_JOURNAL_CMD", "journalctl -k -f -n 0 -o short-iso --no-pager").split()
METRICS = E("GARDE_METRICS", "http://127.0.0.1:8480/metrics")
CLE = E("GARDE_CLE", R + "/secrets/cle-modele")
def adresse_r9700():
    for d in glob.glob("/sys/bus/pci/devices/*"):
        try:
            if open(d + "/device").read().strip() == "0x7551":
                return os.path.basename(d)
        except OSError:
            pass
    return "0000:03:00.0"


# Lignes vues le 18/12 (15:04:15) : « amdgpu 0000:03:00.0: MES(0) failed to respond to msg=REMOVE_QUEUE », « GPU reset
# begin! », « VRAM is lost due to GPU reset! », « amdgpu: Failed to quiesce KFD », « amdgpu: Failed to suspend process »
MOTIFS_NOYAU = re.compile(r"(amdgpu %s: .*(GPU reset|MES\(\d\) failed|failed to respond|unrecoverable|VRAM is lost|"
                          r"ring \S+ timeout|wedged|mode1 reset))|amdgpu: Failed to (quiesce|suspend)"
                          % re.escape(adresse_r9700()), re.I)


def log(msg):
    print(time.strftime("%F %T"), msg, flush=True)


def fichier_trace():
    f = E("GARDE_TRACE")
    if f:
        return f
    l = sorted(glob.glob(R + "/logs/trace/trace-*.tsv"))
    return l[-1] if l else None


def suivre_trace(etat):
    """Lit chaque nouvelle ligne de la trace (comme tail -f, change de fichier à minuit)."""
    courant, h, cols = None, None, None
    while not etat["fin"]:
        f = fichier_trace()
        if f != courant and f:
            if h:
                h.close()
            h = open(f)
            cols = h.readline().rstrip("\n").split("\t")
            if not E("GARDE_TRACE"):
                h.seek(0, 2)            # en service : seulement les lignes nouvelles
            courant = f
        l = h.readline() if h else ""
        if not l:
            time.sleep(0.3)
            continue
        if not l.endswith("\n"):
            time.sleep(0.1)
            l += h.readline()
        v = dict(zip(cols, l.rstrip("\n").split("\t")))
        if v.get("heure") == "heure":
            continue
        etat["lignes"].append(v)


def suivre_noyau(etat):
    try:
        p = subprocess.Popen(JOURNAL_CMD, stdout=subprocess.PIPE, stdin=subprocess.DEVNULL, text=True)
    except OSError as e:
        log("journal du noyau illisible : %s" % e)
        return
    for l in p.stdout:
        if MOTIFS_NOYAU.search(l):
            etat["noyau"].append(l.strip())


def compteurs_modele():
    """(en_cours, n_decode_total) ou None si le modèle ne répond pas en 3 s (boucle de calcul bloquée)."""
    try:
        q = urllib.request.Request(METRICS)
        if os.path.exists(CLE):       # llama-server exige sa clé d'API aussi pour /metrics (sinon 401)
            q.add_header("Authorization", "Bearer " + open(CLE).read().strip())
        t = urllib.request.urlopen(q, timeout=3).read().decode()
    except Exception:
        return None
    v = {}
    for l in t.splitlines():
        m = re.match(r"llamacpp:(\w+)\s+([\d.e+-]+)", l)
        if m:
            v[m.group(1)] = float(m.group(2))
    return v.get("requests_processing", 0), v.get("n_decode_total", v.get("tokens_predicted_total", 0))


def id_demarrage():
    """Identifiant du démarrage du PC en cours : change à chaque redémarrage (le lanceur compare)."""
    try:
        return open("/proc/sys/kernel/random/boot_id").read().strip()
    except OSError:
        return "?"


def couper(raison, preuves):
    log("DÉCLENCHEMENT : " + raison)
    for p in preuves[-12:]:
        log("  " + p)
    t = time.strftime("%d/%m/%Y à %H:%M:%S")
    texte = ("L'assistant a été arrêté automatiquement le %s par le chien de garde de la carte R9700.\n\n"
             "Raison : %s\n\n"
             "Ce qui a été fait : le modèle, la dictée et la voix ont été arrêtés pour libérer la carte, puis Open WebUI ;\n"
             "rien n'a été relancé automatiquement (un redémarrage pendant un blocage peut figer tout le PC).\n\n"
             "Que faire : REDÉMARREZ LE PC avant de relancer l'assistant. Après un blocage, la carte peut rester dans un\n"
             "état instable même si tout semble normal (le 18/12, une relance sans redémarrage a fini par figer le PC).\n"
             "Tant que le PC n'a pas redémarré, « Démarrer l'assistant » refuse de relancer.\n\n"
             "Détails (pour le diagnostic) :\n  %s\n"
             "Trace complète : %s\n"
             "DEMARRAGE_PC=%s\n") % (t, raison, "\n  ".join(preuves[-12:]) or "-", fichier_trace(), id_demarrage())
    os.makedirs(os.path.dirname(MESSAGE), exist_ok=True)
    with open(MESSAGE, "w") as f:
        f.write(texte)
        f.flush()
        os.fsync(f.fileno())
    subprocess.run(["notify-send", "-u", "critical", "Assistant IA arrêté", raison + "\nDétails au prochain lancement."],
                   stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5) \
        if not E("GARDE_SYSTEMCTL") else None
    # 1) la charge, sans attendre : un processus bloqué dans le pilote peut mettre du temps à mourir
    for groupe in (["assistant-modele.service"], ["assistant-dictee.service", "assistant-voix.service"],
                   ["assistant-webui.service"]):
        log("arrêt : " + " ".join(groupe))
        try:
            subprocess.run(SYSTEMCTL + ["--user", "stop", "--no-block"] + groupe, stdin=subprocess.DEVNULL, timeout=15)
        except Exception as e:
            log("  échec : %s" % e)
        time.sleep(1)
    log("trace conservée %d s, puis arrêt de l'ensemble" % POST_S)
    time.sleep(POST_S)
    subprocess.run(SYSTEMCTL + ["--user", "stop", "--no-block", "assistant.target", "assistant-trace.service",
                                "assistant-garde.service"], stdin=subprocess.DEVNULL, timeout=15)
    log("ARRET_GARDE_OK")


def main():
    etat = {"lignes": [], "noyau": [], "fin": False}
    threading.Thread(target=suivre_trace, args=(etat,), daemon=True).start()
    threading.Thread(target=suivre_noyau, args=(etat,), daemon=True).start()
    log("chien de garde actif : seuil %ds à 100 %% sans progrès, trace %s" % (SEUIL_S, fichier_trace()))
    debut_plein, decode_debut, bloque_suite, vues = None, None, 0, 0
    while True:
        time.sleep(PAS / 2)
        if etat["noyau"]:
            time.sleep(1)   # laisser arriver les lignes voisines
            return couper("la carte s'est réinitialisée ou son ordonnanceur ne répond plus (journal du noyau)",
                          etat["noyau"])
        while vues < len(etat["lignes"]):
            v = etat["lignes"][vues]
            vues += 1
            resume = "%s occupation=%s%% %sW jonction=%s°C VRAM=%s Mio pids=%s" % (
                v.get("heure"), v.get("occupation_%"), v.get("puissance_W"), v.get("jonction_C"), v.get("vram_Mio"),
                v.get("pids_gpu"))
            if "bloque" in v.values():
                bloque_suite += 1
                if bloque_suite >= 2:
                    return couper("la carte ne répond plus aux lectures (« bloque » dans la trace)",
                                  [resume, "champs bloqués : " + ",".join(k for k, x in v.items() if x == "bloque")])
                continue
            bloque_suite = 0
            try:
                plein = int(v.get("occupation_%", "0")) >= 99
            except ValueError:
                plein = False
            if not plein:
                debut_plein, decode_debut = None, None
                continue
            c = compteurs_modele()
            if debut_plein is None:
                debut_plein, decode_debut, preuves = time.time(), c, []
            preuves.append(resume + " modèle=" + ("injoignable" if c is None else "en_cours=%d décodages=%d" % c))
            # progrès : le modèle répond, travaille, et son compteur de décodage a bougé depuis le début de la période
            if c is not None and decode_debut is not None and c[0] > 0 and c[1] != decode_debut[1]:
                debut_plein, decode_debut = time.time(), c
                preuves = preuves[-1:]
                continue
            if decode_debut is None and c is not None:
                decode_debut = c
            if time.time() - debut_plein >= SEUIL_S:
                return couper("la carte est restée à 100 %% pendant %d s sans que le modèle avance" % SEUIL_S, preuves)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(0)
