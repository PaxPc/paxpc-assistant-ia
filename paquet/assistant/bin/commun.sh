# Fonctions communes (sourcé)
source @DEST@/config/assistant.conf
carte_r9700() { for c in /sys/class/drm/card*/device; do grep -q 0x7551 $c/device 2>/dev/null && { echo $c; return; }; done; }
vram_mio() { echo $(( $(cat $(carte_r9700)/mem_info_vram_used) / 1048576 )); }
hip_r9700() { rocminfo 2>/dev/null | awk '/^  Name: +gfx/{print $2}' | grep -n gfx1201 | head -1 | cut -d: -f1 | awk '{print $1-1}'; }
# Processus de l'assistant, repérés par leur exécutable réel (et non par le texte de leur commande : un pgrep -f
# trouverait aussi toute commande qui contient le chemin, y compris celle qui cherche)
processus_assistant() {
  local p e c
  for p in /proc/[0-9]*; do
    e=$(readlink "$p/exe" 2>/dev/null) || continue
    case $e in
      $R/moteur/llama/llama-server|$R/dictee/whispercpp/whisper-server) echo "${p#/proc/} $(basename "$e")" ;;
      $R/outils/python/*) c=$(tr '\0' ' ' < "$p/cmdline" 2>/dev/null)
        case $c in *serveur_voix.py*) echo "${p#/proc/} voix";; *open-webui\ serve*) echo "${p#/proc/} open-webui";;
          *granian*searx.webapp*) echo "${p#/proc/} recherche";; esac ;;   # SearXNG (son venv utilise ce Python)
    esac
  done
}
# Message d'erreur : fenêtre (icône) ou seulement texte (tests : ASSISTANT_SANS_DIALOGUE=1)
dialogue_erreur() { [[ ${ASSISTANT_SANS_DIALOGUE:-0} == 1 ]] || zenity --error --title="Assistant IA" --width=520 --text="$1" 2>/dev/null; }
