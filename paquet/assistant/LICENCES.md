# Licences des composants installés

L'installeur ne contient aucun de ces composants : il télécharge chacun depuis sa source d'origine (révision figée,
empreinte SHA-256 vérifiée), pour l'usage personnel de la personne qui l'installe. Recherche du 19/12/2026 ; ce n'est
pas un avis juridique. [V] = vérifié sur la page citée ; [S] = non confirmé.

| Composant | Licence | Permis ici | Obligations | Blocage |
|---|---|---|---|---|
| Qwen4-35B-A3B (Alibaba Qwen), GGUF UD-IQ4_XS + mmproj-F16 (Unsloth) | Apache-2.0 [V : métadonnées huggingface.co/Qwen/Qwen4-35B-A3B et unsloth/Qwen4-35B-A3B-GGUF ; fichier LICENSE non lu, S] | usage personnel et commercial | aucune sans redistribution | aucun |
| Open WebUI 0.14.1 | Open WebUI License (BSD-3 + clause de marque) [V docs.openwebui.com/license] | utilisation telle quelle, un utilisateur | NE PAS modifier/masquer le nom ni le logo « Open WebUI » ; ne pas utiliser son nom pour promouvoir un produit dérivé (clause 3) | aucun (marque laissée intacte) |
| SearXNG (commit f1f69fe) | AGPL-3.0 [V github.com/searxng/searxng] | exécution locale pour soi, réglages personnalisés | obligations seulement en cas de redistribution ou de service modifié offert à d'autres | aucun |
| llama.cpp (c4b6890), whisper.cpp (231638a) | MIT [V llama.cpp ; S whisper.cpp] | tout | mention MIT si redistribution | aucun |
| Whisper large-v3-turbo (OpenAI, ggml) | MIT [V github.com/openai/whisper] | tout | — | aucun |
| Kokoro-82M (hexgrad) ; kokoro-onnx (MIT) + modèles ONNX | Apache-2.0 [V] | tout | — | aucun |
| Voix française ff_siwis (Kokoro) et Piper fr_FR-siwis-medium | données SIWIS : CC BY 4.0 [V datashare.ed.ac.uk/handle/10283/2353] | usage commercial permis | **ATTRIBUTION OBLIGATOIRE** (voir ci-dessous) | aucun |
| espeak-ng / phonemizer (via pip) | GPL-3.0-or-later [V] | usage illimité | seulement en cas de redistribution (l'installeur ne les embarque pas) | aucun |
| paraphrase-multilingual-MiniLM-L12-v2 | Apache-2.0 [V] | tout | — | aucun |
| PyTorch (ROCm 7.2 et standard) | BSD-3 [V] | tout | ne pas utiliser les noms des auteurs pour promouvoir | aucun |
| ROCm (paquets de l'archive Ubuntu) | licences par composant, libres (MIT, Apache, NCSA…) [V rocm.docs.amd.com] | installation et usage | aucun paquet « proprietary » installé | aucun |
| Tailscale (client, étape facultative) | client BSD-3 [V] ; service : conditions tailscale.com/terms ; offre gratuite « Personal » = usage non commercial [V] | chaque utilisateur avec SON propre compte gratuit, pour ses appareils | ne pas présenter Tailscale comme partenaire ; pas de comparatif/benchmark du service | aucun pour l'abonné |

## Mentions à afficher (description de la vidéo et page de l'installeur)

1. **Obligatoire (CC BY 4.0)** : « Voix française entraînée sur The SIWIS French Speech Synthesis Database —
   Junichi Yamagishi, Pierre-Edouard Honnet, Philip Garner, Alexandros Lazaridis, University of Edinburgh, The Centre
   for Speech Technology Research (2017), https://doi.org/10.7488/ds/1705 — licence Creative Commons Attribution 4.0
   (https://creativecommons.org/licenses/by/4.0/). Fournie sans garantie. Moteur de voix : Kokoro-82M (hexgrad, Apache-2.0). »
2. « Interface : Open WebUI (https://openwebui.com), projet open source indépendant, sans lien avec cette vidéo ni son sponsor. »
3. « Modèle Qwen4-35B-A3B © Alibaba Qwen (Apache-2.0), quantification GGUF par Unsloth ; llama.cpp et whisper.cpp
   (ggml-org, MIT) ; Whisper large-v3-turbo © OpenAI (MIT) ; Kokoro-82M (hexgrad, Apache-2.0) ; SearXNG (AGPL-3.0) ;
   paraphrase-multilingual-MiniLM-L12-v2 (Apache-2.0) ; PyTorch (BSD-3) ; ROCm (AMD) ; Tailscale (client BSD-3,
   service soumis aux conditions de Tailscale). Tous les composants sont téléchargés depuis leur source d'origine. »
4. Tailscale : chaque utilisateur crée son propre compte gratuit ; Tailscale n'est pas partenaire de la vidéo.
