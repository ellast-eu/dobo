#!/usr/bin/env python3
"""Pré-génère la prononciation coréenne de tout le contenu (data/*.json).

Voix : Supertonic 3 (Supertone) exécuté par sherpa-onnx, hors ligne — même moteur
que Kotoba Michi. Le modèle n'est PAS embarqué dans l'appli : seuls les clips
produits le sont (quelques Kio chacun), ce qui évite 140 Mo et une bibliothèque native.

Pour chaque texte coréen : un clip « normal » et un clip « lent », en Ogg Vorbis,
silence de début/fin retiré, crête normalisée. Les noms de fichiers dérivent du texte
(SHA-1), donc relancer ne régénère que ce qui manque ou a changé.

Usage :
  ./tools/fetch_voice.sh                      # télécharge le modèle (une fois)
  python3 tools/generate_audio.py --voice 1   # voix 1 à 10

Prérequis : pip install "sherpa-onnx==2.0.1" soundfile numpy
Licences : sherpa-onnx Apache 2.0 ; modèle Supertonic 3 sous OpenRAIL-M (Supertone),
l'audio produit est redistribuable (voir assets/audio/LICENSE-audio.txt).
"""
import argparse
import hashlib
import json
import pathlib
import unicodedata

import numpy as np
import sherpa_onnx
import soundfile as sf

ROOT = pathlib.Path(__file__).resolve().parent.parent
DEFAULT_MODEL = ROOT / ".voice" / "sherpa-onnx-supertonic-3-tts-int8-2026-05-11"
OUT = ROOT / "assets" / "audio" / "ko"
MANIFEST = ROOT / "assets" / "audio" / "manifest.json"
SPEEDS = {"normal": 0.95, "lent": 0.7}


def korean_texts() -> list[str]:
    """Tous les textes coréens prononçables des données, dans l'ordre, sans doublon."""
    d = {f: json.loads((ROOT / "data" / f).read_text(encoding="utf-8")) for f in
         ("vocab.json", "numbers.json", "postures.json")}
    texts = [v["hangeul"] for v in d["vocab.json"]["vocab"]]
    for n in d["numbers.json"]["numbers"]:
        texts += [n["native"]["hangeul"], n["sino"]["hangeul"]]
    texts += [p["hangeul"] for p in d["postures.json"]["postures"]]
    texts += ["안녕하세요"]  # bouton « Tester » des réglages
    return list(dict.fromkeys(unicodedata.normalize("NFC", t).strip() for t in texts if t and t.strip()))


def key(text: str) -> str:
    return hashlib.sha1(text.encode("utf-8")).hexdigest()[:12]


def trim(samples: np.ndarray, rate: int, threshold=0.012, margin_ms=60) -> np.ndarray:
    loud = np.flatnonzero(np.abs(samples) > threshold)
    if loud.size == 0:
        return samples
    m = int(rate * margin_ms / 1000)
    return samples[max(0, loud[0] - m): min(len(samples), loud[-1] + m)]


def load_tts(model: pathlib.Path) -> sherpa_onnx.OfflineTts:
    cfg = sherpa_onnx.OfflineTtsConfig(model=sherpa_onnx.OfflineTtsModelConfig(
        supertonic=sherpa_onnx.OfflineTtsSupertonicModelConfig(
            duration_predictor=str(model / "duration_predictor.int8.onnx"),
            text_encoder=str(model / "text_encoder.int8.onnx"),
            vector_estimator=str(model / "vector_estimator.int8.onnx"),
            vocoder=str(model / "vocoder.int8.onnx"),
            tts_json=str(model / "tts.json"),
            unicode_indexer=str(model / "unicode_indexer.bin"),
            voice_style=str(model / "voice.bin")),
        num_threads=4, provider="cpu"))
    return sherpa_onnx.OfflineTts(cfg)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--voice", type=int, default=None, help="voix 1 à 10 (défaut : celle du manifeste, sinon 1)")
    ap.add_argument("--model", type=pathlib.Path, default=DEFAULT_MODEL)
    ap.add_argument("--steps", type=int, default=8, help="pas de diffusion (qualité / temps)")
    ap.add_argument("--force", action="store_true", help="tout régénérer")
    args = ap.parse_args()

    old = json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}
    voice = args.voice or old.get("voice", 1)
    same_voice = old.get("voice") == voice and old.get("steps") == args.steps
    OUT.mkdir(parents=True, exist_ok=True)

    texts = korean_texts()
    tts = None
    clips = {}
    made = 0
    for t in texts:
        entry = {}
        for name, speed in SPEEDS.items():
            f = OUT / f"{key(t)}.{name}.ogg"
            if f.exists() and same_voice and not args.force:
                entry[name] = f"res://assets/audio/ko/{f.name}"
                continue
            if tts is None:
                tts = load_tts(args.model)
            g = sherpa_onnx.GenerationConfig()
            g.sid, g.num_steps, g.speed = voice - 1, args.steps, speed
            g.extra = {"lang": "ko"}
            a = tts.generate(t, g)
            s = trim(np.asarray(a.samples, dtype=np.float32), a.sample_rate)
            peak = float(np.abs(s).max()) or 1.0
            sf.write(f, s * (0.9 / peak), a.sample_rate, format="OGG", subtype="VORBIS")
            entry[name] = f"res://assets/audio/ko/{f.name}"
            made += 1
        clips[t] = entry

    # Supprime les clips qui ne correspondent plus à aucun texte.
    keep = {pathlib.Path(p).name for e in clips.values() for p in e.values()}
    for f in OUT.glob("*.ogg"):
        if f.name not in keep:
            f.unlink()
            imp = f.with_suffix(".ogg.import")
            if imp.exists():
                imp.unlink()

    MANIFEST.write_text(json.dumps({
        "_note": "Généré par tools/generate_audio.py — ne pas éditer à la main.",
        "engine": "sherpa-onnx " + getattr(sherpa_onnx, "__version__", "?"),
        "model": args.model.name,
        "voice": voice,
        "steps": args.steps,
        "speeds": SPEEDS,
        "clips": clips,
    }, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    size = sum(f.stat().st_size for f in OUT.glob("*.ogg"))
    print(f"{len(clips)} textes, {made} clips générés, voix {voice}, {size // 1024} Kio au total")


if __name__ == "__main__":
    main()
