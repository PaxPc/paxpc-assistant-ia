# Licences des modèles, logiciels et ressources

Le fichier `installer-assistant-ia.run` ne contient **aucun** des composants ci-dessous. L'installeur télécharge
chacun d'eux **depuis sa source d'origine** (révision figée, empreinte SHA-256 vérifiée), sur l'ordinateur et pour
l'usage de la personne qui l'installe. Liste exacte des fichiers : `installeur/telechargements.txt` et
`paquet/verrous/`.

Le code écrit pour ce projet (scripts de l'installeur et de l'assistant) est sous licence MIT (`LICENSE`).

Ce document n'est pas un avis juridique.

## Modèles d'IA

| Composant | Source d'origine | Licence |
|---|---|---|
| Qwen4-35B-A3B (Alibaba Qwen), quantification GGUF UD-IQ4_XS + projecteur vision mmproj-F16 (Unsloth) | huggingface.co/unsloth/Qwen4-35B-A3B-GGUF | Apache-2.0 |
| Whisper large-v3-turbo (OpenAI), format ggml | huggingface.co/ggerganov/whisper.cpp | MIT |
| Kokoro-82M (hexgrad), voix française `ff_siwis` | huggingface.co/hexgrad/Kokoro-82M | Apache-2.0 (modèle) ; voix entraînée sur les données SIWIS, CC BY 4.0 |
| kokoro-onnx (thewh1teagle), modèles ONNX | github.com/thewh1teagle/kokoro-onnx | MIT (code), Apache-2.0 (modèle) |
| Voix Piper `fr_FR-siwis-medium` (révision 7e394cbe) | huggingface.co/rhasspy/piper-voices | Données SIWIS CC BY 4.0 ; modèle de base Hi-Fi TTS (NVIDIA, voix de Cori Samuel), CC BY 4.0 |
| paraphrase-multilingual-MiniLM-L12-v2 (recherche) | huggingface.co/sentence-transformers | Apache-2.0 |

## Logiciels

| Composant | Licence | Remarque |
|---|---|---|
| llama.cpp, whisper.cpp (ggml-org), compilés sur l'ordinateur | MIT | |
| Open WebUI 0.14.1 (interface) | Open WebUI License (BSD-3 + clause de marque) | Utilisé **tel quel** : le nom et le logo « Open WebUI » ne sont ni modifiés ni masqués. Projet indépendant, sans lien avec ce projet. |
| SearXNG (recherche web locale) | AGPL-3.0 | Exécuté localement, non redistribué. |
| espeak-ng / phonemizer (installés par pip) | GPL-3.0-or-later | Non redistribués par ce projet. |
| PyTorch (ROCm et standard) et bibliothèques Python (`paquet/verrous/`) | BSD-3, MIT, Apache-2.0… | Installés par pip depuis PyPI / download.pytorch.org. |
| ROCm et paquets système (archive Ubuntu 26.04) | Licences libres par composant | Installés par apt. |
| Tailscale (étape **facultative**, accès depuis le téléphone) | Client BSD-3 ; service soumis aux conditions de Tailscale | Chaque utilisateur crée **son propre compte**. Tailscale est un service indépendant, sans lien avec ce projet. |

## Mentions obligatoires

**Voix française (CC BY 4.0, attribution obligatoire)**

> Voix française entraînée sur *The SIWIS French Speech Synthesis Database* — Junichi Yamagishi,
> Pierre-Edouard Honnet, Philip Garner, Alexandros Lazaridis, University of Edinburgh, The Centre for Speech
> Technology Research (2017), https://doi.org/10.7488/ds/1705 — licence Creative Commons Attribution 4.0
> (https://creativecommons.org/licenses/by/4.0/). Fournie sans garantie.
> Moteurs de voix : Kokoro-82M (hexgrad, Apache-2.0) ; Piper fr_FR-siwis-medium, modèle de base Hi-Fi TTS
> (NVIDIA, voix de Cori Samuel, CC BY 4.0).

**Autres mentions**

> Modèle Qwen4-35B-A3B © Alibaba Qwen (Apache-2.0), quantification GGUF par Unsloth ; llama.cpp et whisper.cpp
> (ggml-org, MIT) ; Whisper large-v3-turbo © OpenAI (MIT) ; Kokoro-82M (hexgrad, Apache-2.0) ; SearXNG
> (AGPL-3.0) ; paraphrase-multilingual-MiniLM-L12-v2 (Apache-2.0) ; PyTorch (BSD-3) ; ROCm (AMD).
> Interface : Open WebUI (https://openwebui.com), projet open source indépendant.
