#!/usr/bin/env python3
"""Trace qui survit à un plantage : R9700 + hôte, une ligne toutes les PAS secondes, écrite et fsync immédiatement.

logs/trace/trace-AAAAMMJJ.tsv (heure de Lisbonne). Chaque lecture sysfs se fait dans un fil avec délai : si la carte
ne répond plus (blocage MES, réinitialisation), la ligne porte « bloque » au lieu de figer la trace — c'est justement
l'information utile. La carte est retrouvée par son identifiant PCI (0x7551), pas par son numéro cardN (qui change).
Lit seulement : aucun accès GPU (ni ROCm ni HIP), aucune charge.
"""
import glob, os, sys, threading, time

PAS = float(os.environ.get("TRACE_PAS", "2"))
DOSSIER = "@DEST@/logs/trace"
ID_R9700 = "0x7551"
NOMS = ("llama-server", "whisper-server", "python3", "python", "granian")
COLONNES = ("heure", "bord_C", "jonction_C", "mem_C", "puissance_W", "ventilo_rpm", "occupation_%", "horloge_MHz",
            "vram_Mio", "gtt_Mio", "ram_dispo_Mio", "swap_utilise_Mio", "charge_1min", "pids_gpu", "lecture_ms")


def lire(chemin, delai=1.0):
    res = ["bloque"]

    def f():
        try:
            with open(chemin) as h:
                res[0] = h.read().strip()
        except OSError as e:
            res[0] = "err%d" % (e.errno or 0)

    t = threading.Thread(target=f, daemon=True)
    t.start()
    t.join(delai)
    return res[0]


def carte():
    for d in glob.glob("/sys/bus/pci/devices/*"):
        if lire(d + "/vendor") == "0x1002" and lire(d + "/device") == ID_R9700:
            return d
    return None


def num(v, div=1, fmt="%d"):
    try:
        return fmt % (int(v) / div)
    except ValueError:
        return v


def meminfo():
    m = {}
    try:
        for l in open("/proc/meminfo"):
            k, v = l.split(":")
            m[k] = int(v.split()[0])
    except OSError:
        pass
    return m


def pids_gpu():
    """Processus de l'assistant qui ont /dev/kfd ouvert, avec leur RSS (Mio) : ce qui tournait au moment du gel."""
    out = []
    for p in glob.glob("/proc/[0-9]*"):
        try:
            nom = open(p + "/comm").read().strip()
            if not nom.startswith(NOMS):
                continue
            if not any(os.readlink(fd) == "/dev/kfd" for fd in glob.glob(p + "/fd/*")):
                continue
            rss = int(open(p + "/statm").read().split()[1]) * os.sysconf("SC_PAGE_SIZE") >> 20
            out.append("%s:%s:%d" % (nom, p.rsplit("/", 1)[1], rss))
        except OSError:
            continue
    return ",".join(sorted(out)) or "-"


def main():
    os.makedirs(DOSSIER, exist_ok=True)
    os.environ["TZ"] = "Europe/Lisbon"
    time.tzset()
    dev = carte()
    hw = (glob.glob(dev + "/hwmon/hwmon*") or [None])[0] if dev else None
    print("trace-gpu : carte=%s hwmon=%s pas=%ss -> %s" % (dev, hw, PAS, DOSSIER), flush=True)
    jour, fd = None, None
    while True:
        t0 = time.time()
        if not dev or not os.path.exists(dev):
            dev = carte()
            hw = (glob.glob(dev + "/hwmon/hwmon*") or [None])[0] if dev else None
        if hw:
            v = [num(lire(hw + "/temp%d_input" % i), 1000) for i in (1, 2, 3)]
            v += [num(lire(hw + "/power1_average"), 1e6), lire(hw + "/fan1_input")]
        else:
            v = ["absente"] * 5
        if dev:
            v.append(lire(dev + "/gpu_busy_percent"))
            sclk = lire(dev + "/pp_dpm_sclk")
            v.append(next((l.split()[1] for l in sclk.splitlines() if l.endswith("*")), sclk[:12]))
            v += [num(lire(dev + "/mem_info_vram_used"), 1 << 20), num(lire(dev + "/mem_info_gtt_used"), 1 << 20)]
        else:
            v += ["absente"] * 4
        m = meminfo()
        v += [str(m.get("MemAvailable", 0) >> 10), str((m.get("SwapTotal", 0) - m.get("SwapFree", 0)) >> 10)]
        try:
            v.append(open("/proc/loadavg").read().split()[0])
        except OSError:
            v.append("?")
        v.append(pids_gpu())
        v.append("%d" % ((time.time() - t0) * 1000))
        maintenant = time.localtime()
        j = time.strftime("%Y%m%d", maintenant)
        if j != jour:
            if fd is not None:
                os.close(fd)
            chemin = "%s/trace-%s.tsv" % (DOSSIER, j)
            neuf = not os.path.exists(chemin)
            fd = os.open(chemin, os.O_WRONLY | os.O_APPEND | os.O_CREAT, 0o644)
            if neuf:
                os.write(fd, ("\t".join(COLONNES) + "\n").encode())
            jour = j
        os.write(fd, (time.strftime("%H:%M:%S", maintenant) + "\t" + "\t".join(v) + "\n").encode())
        os.fsync(fd)
        time.sleep(max(0.2, PAS - (time.time() - t0)))


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(0)
