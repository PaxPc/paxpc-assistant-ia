#!/usr/bin/env python3
"""Préchauffage après démarrage : la 1re génération lit la table « engram » sur le SSD (≈ 4 jetons/s) et la 1re
dictée/voix initialisent leurs noyaux GPU. On les fait ici pour que la première vraie question soit immédiate."""
import io, json, time, urllib.request, wave
K = open("@DEST@/secrets/cle-modele").read().strip()
def post(url, corps, entetes):
    return urllib.request.urlopen(urllib.request.Request(url, corps, entetes), timeout=300).read()
t = time.time()
for q in ["Bonjour ! Présente-toi en une phrase.", "Donne trois idées de recettes rapides avec des œufs."]:
    post("http://127.0.0.1:8480/v1/chat/completions", json.dumps({"messages": [{"role": "user", "content": q}], "max_tokens": 120,
         "reasoning_effort": "off"}).encode(), {"Content-Type": "application/json", "Authorization": "Bearer " + K})
print(f"modèle préchauffé en {time.time()-t:.1f} s")
t = time.time()
son = post("http://127.0.0.1:8483/v1/audio/speech", json.dumps({"input": "Bonjour, je suis prêt.", "voice": "siwis", "response_format": "wav"}).encode(),
           {"Content-Type": "application/json"})
print(f"voix préchauffée en {time.time()-t:.1f} s")
t = time.time(); b = "----prechauffage"
corps = (f"--{b}\r\nContent-Disposition: form-data; name=\"model\"\r\n\r\nwhisper-1\r\n--{b}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"a.wav\"\r\n"
         "Content-Type: audio/wav\r\n\r\n").encode() + son + f"\r\n--{b}--\r\n".encode()
txt = json.loads(post("http://127.0.0.1:8482/v1/audio/transcriptions", corps, {"Content-Type": f"multipart/form-data; boundary={b}"}))["text"]
print(f"dictée préchauffée en {time.time()-t:.1f} s (« {txt.strip()} »)")
