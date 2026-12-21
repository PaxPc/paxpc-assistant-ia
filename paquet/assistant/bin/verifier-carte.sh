#!/usr/bin/env bash
# Vérifie que la R9700 est libre avant de charger l'assistant. Code 0 = libre ; sinon message clair sur la sortie.
# Utilisé par le lanceur ET par systemd (assistant-verif.service), donc aussi au démarrage automatique.
source @DEST@/bin/commun.sh
# Arrêt automatique par le chien de garde (bin/garde-gpu.py) non encore lu : on ne redémarre pas tout seul
# (démarrage automatique compris). Le lanceur affiche le message et demande confirmation avant de relancer.
if [[ -f $R/logs/ARRET-GARDE.txt ]]; then
  grep -v '^DEMARRAGE_PC=' $R/logs/ARRET-GARDE.txt
  echo "(Démarrage bloqué : redémarrez le PC si ce n'est pas fait, puis relancez « Démarrer l'assistant ».)"
  exit 1
fi
C=$(carte_r9700)
if [[ -z $C ]]; then
  echo "La carte R9700 n'est pas disponible pour Linux (pilote amdgpu non chargé, ou carte prêtée à une machine virtuelle)."
  pgrep -a qemu-system >/dev/null && echo "Une machine virtuelle tourne : $(pgrep -a qemu-system | head -1 | cut -c1-80)…"
  exit 1
fi
# Processus de l'assistant déjà lancés : leur VRAM est la nôtre
[[ -n $(processus_assistant) ]] && exit 0
V=$(vram_mio)
if (( V > VRAM_LIBRE_MAX_MIO )); then
  echo "La mémoire de la carte est déjà occupée : $V Mio utilisés (l'assistant a besoin d'environ 27 000 Mio)."
  echo "Programmes qui utilisent la carte :"
  for p in $(fuser /dev/kfd 2>/dev/null); do
    cmd=$(tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null | cut -c1-150); cwd=$(readlink /proc/$p/cwd 2>/dev/null)
    quoi="programme"
    case "$cmd $cwd" in *r9700-jeu*) quoi="Atelier de jeux IA (icône « Arrêter l'atelier »)";;
      *r9700-video*|*ComfyUI*) quoi="Atelier vidéo (ComfyUI)";; *r9700-banc*) quoi="Banc de test";; *r9700-installeur*) quoi="Installeur / labo 3D";; esac
    echo "  • $quoi — PID $p : $(basename "${cmd%% *}")"
  done
  echo "Ferme-les, puis relance « Démarrer l'assistant »."
  exit 1
fi
exit 0
