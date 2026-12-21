#!/usr/bin/env python3
"""Serveur de voix 100 % local, compatible avec l'API OpenAI « /v1/audio/speech » (utilisée par Open WebUI).

Voix :
  - « siwis »       : Kokoro-82M (Apache-2.0, hexgrad), voix ff_siwis (données SIWIS, CC BY 4.0), PyTorch ROCm sur la R9700
                      (MIOpen désactivé : ses LSTM échouent sur gfx1201). ~200 ms par phrase, contre ~450 ms sur le
                      processeur pendant que le modèle génère. Repli automatique sur onnxruntime CPU sans carte.
  - « siwis-piper » : Piper fr_FR-siwis-medium révision CC-BY (rhasspy/piper-voices 7e394cbe), onnxruntime CPU.
Lancement : voix/venv/bin/python voix/serveur_voix.py   (127.0.0.1:8483)
"""
import io, os, re, subprocess, time, threading, logging, warnings
warnings.filterwarnings("ignore", category=FutureWarning)
warnings.filterwarnings("ignore", category=UserWarning, module="torch")
import numpy as np, soundfile as sf
from fastapi import FastAPI, HTTPException
from fastapi.responses import Response, JSONResponse
from pydantic import BaseModel

ICI = os.path.dirname(os.path.abspath(__file__))
M = os.path.join(ICI, "modeles")
PORT = int(os.environ.get("PORT_VOIX", "8483"))
VOIX_DEFAUT = os.environ.get("VOIX_DEFAUT", "siwis")
VITESSE_DEFAUT = float(os.environ.get("VOIX_VITESSE", "1.0"))
log = logging.getLogger("voix"); logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")

_kokoro = _piper = None
_verrou = threading.Lock()


def kokoro():
    """Renvoie une fonction texte, vitesse -> (audio float32, 24000)."""
    global _kokoro
    if _kokoro is None:
        # Les bibliothèques ROCm embarquées par PyTorch écrivent « (null): No such file or directory » à l'import
        # (fichier facultatif cherché sous /opt/rocm, absent sur Ubuntu) : sortie d'erreur C masquée le temps de l'initialisation
        err = os.dup(2); nul = os.open(os.devnull, os.O_WRONLY); os.dup2(nul, 2)
        try:
            import torch
            gpu = torch.cuda.is_available()
        finally:
            os.dup2(err, 2); os.close(err); os.close(nul)
        if gpu:
            torch.backends.cudnn.enabled = False
            err = os.dup(2); nul = os.open(os.devnull, os.O_WRONLY); os.dup2(nul, 2)
            try:
                from kokoro import KPipeline, KModel
                mod = KModel(repo_id="hexgrad/Kokoro-82M").to("cuda").eval()
                pipe = KPipeline(lang_code="f", repo_id="hexgrad/Kokoro-82M", model=mod)
                list(pipe("Bonjour.", voice="ff_siwis"))
            finally:
                os.dup2(err, 2); os.close(err); os.close(nul)
            def f(texte, vitesse):
                with torch.inference_mode():
                    morceaux = [r.audio.float().cpu().numpy() for r in pipe(texte, voice="ff_siwis", speed=vitesse) if r.audio is not None]
                return (np.concatenate(morceaux) if morceaux else np.zeros(1, np.float32)), 24000
            log.info("Kokoro sur %s", torch.cuda.get_device_name(0))
        else:
            import onnxruntime as ort
            from kokoro_onnx import Kokoro
            so = ort.SessionOptions(); so.intra_op_num_threads = 8
            k = Kokoro.from_session(ort.InferenceSession(os.path.join(M, "kokoro-v1.0.onnx"), so, providers=["CPUExecutionProvider"]),
                                    os.path.join(M, "voices-v1.0.bin"))
            def f(texte, vitesse):
                return k.create(texte, voice="ff_siwis", speed=vitesse, lang="fr-fr")
            log.info("Kokoro sur le processeur (aucune carte ROCm visible)")
        _kokoro = f
    return _kokoro


def piper():
    global _piper
    if _piper is None:
        from piper_tts import PiperVoice
        _piper = PiperVoice.load(os.path.join(M, "fr_FR-siwis-medium.onnx"))
    return _piper


import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # lancé avec python -I : son dossier n'est pas dans le chemin
from nettoyage import nettoyer   # voix/nettoyage.py (partagé avec les tests)


def synthese(texte: str, voix: str, vitesse: float):
    if voix == "siwis-piper":
        from piper_tts import SynthesisConfig
        v = piper(); morceaux = []
        for c in v.synthesize(texte, syn_config=SynthesisConfig(length_scale=1.0 / max(vitesse, 0.25))):
            morceaux.append(c.audio_float_array)
        return np.concatenate(morceaux) if morceaux else np.zeros(1, np.float32), v.config.sample_rate
    return kokoro()(texte, vitesse)


def rogner(audio, sr, avant=0.03, apres=0.20, seuil=0.003):
    """Kokoro commence chaque phrase par ~0,4 s de silence : délai perdu à chaque phrase. On garde 30 ms avant,
    200 ms après (pause naturelle entre deux phrases lues l'une après l'autre)."""
    i = np.where(np.abs(audio) > seuil)[0]
    if not len(i):
        return audio
    return audio[max(0, i[0] - int(avant * sr)): min(len(audio), i[-1] + int(apres * sr))]


def encoder(audio, sr, fmt):
    if fmt in ("wav", "pcm"):
        b = io.BytesIO(); sf.write(b, audio, sr, format="WAV", subtype="PCM_16"); return b.getvalue(), "audio/wav"
    codec = {"mp3": ["-f", "mp3", "-b:a", "96k"], "opus": ["-f", "ogg", "-c:a", "libopus", "-b:a", "48k"],
             "aac": ["-f", "adts", "-b:a", "96k"], "flac": ["-f", "flac"]}.get(fmt, ["-f", "mp3", "-b:a", "96k"])
    pcm = (np.clip(audio, -1, 1) * 32767).astype("<i2").tobytes()
    r = subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-f", "s16le", "-ar", str(sr), "-ac", "1", "-i", "pipe:0", *codec, "pipe:1"],
                       input=pcm, capture_output=True, check=True)
    return r.stdout, {"mp3": "audio/mpeg", "opus": "audio/ogg", "aac": "audio/aac", "flac": "audio/flac"}.get(fmt, "audio/mpeg")


app = FastAPI(title="Voix locale")


class Demande(BaseModel):
    input: str
    model: str | None = None
    voice: str | None = None
    response_format: str | None = "mp3"
    speed: float | None = None


@app.post("/v1/audio/speech")
def speech(d: Demande):
    texte = nettoyer(d.input)
    if not texte:
        raise HTTPException(400, "texte vide")
    voix = d.voice if d.voice in ("siwis", "siwis-piper") else VOIX_DEFAUT
    t0 = time.time()
    with _verrou:
        try:
            audio, sr = synthese(texte, voix, d.speed or VITESSE_DEFAUT)
        except Exception as e:
            # Après une réinitialisation de la carte (« VRAM is lost »), le contexte GPU de ce processus est perdu et
            # chaque synthèse échoue (vu le 18/12) : on quitte, systemd relance le service avec un contexte neuf.
            if "AcceleratorError" in type(e).__name__ or "hipError" in str(e) or "launch failure" in str(e):
                log.error("contexte GPU perdu (%s) : arrêt pour relance par systemd", e)
                os._exit(1)
            raise
    audio = rogner(np.asarray(audio, dtype=np.float32), sr)
    t1 = time.time()
    corps, mime = encoder(audio, sr, (d.response_format or "mp3").lower())
    log.info("voix=%s %d car. -> %.2f s d'audio en %.0f ms (+%.0f ms encodage)", voix, len(texte), len(audio) / sr,
             (t1 - t0) * 1000, (time.time() - t1) * 1000)
    return Response(corps, media_type=mime)


@app.get("/v1/models")
def modeles():
    return {"object": "list", "data": [{"id": "tts-1", "object": "model"}, {"id": "kokoro", "object": "model"}]}


@app.get("/v1/audio/voices")
def voix():
    return {"voices": [{"id": "siwis", "name": "Siwis (Kokoro)"}, {"id": "siwis-piper", "name": "Siwis (Piper)"}]}


@app.get("/health")
def sante():
    return JSONResponse({"ok": True})


if __name__ == "__main__":
    import uvicorn
    kokoro(); piper()                      # chargement au démarrage : la première phrase n'attend pas
    synthese("Bonjour.", "siwis", 1.0)     # préchauffage onnxruntime
    synthese("Bonjour.", "siwis-piper", 1.0)
    uvicorn.run(app, host="127.0.0.1", port=PORT, log_level="warning")
