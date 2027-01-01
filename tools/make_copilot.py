"""Spoken co-driver calls with a radio sound -> assets/sfx/voice_*.wav

Needs Python with piper-tts (only as a tool, nothing of it ships with the game) and the voice
"thorsten medium" from https://huggingface.co/rhasspy/piper-voices (trained on CC0 recordings).
    python tools/make_copilot.py path/to/de_DE-thorsten-medium.onnx [only these clips ...]
"""
import sys, wave
import numpy as np
from piper_tts import PiperVoice, SynthesisConfig

OUT = "assets/sfx/"
SIDES = {"links": "links", "rechts": "rechts"}
LINES = {
    "sprung": "Achtung, Sprung!", "bach": "Achtung, Bach!", "steil_bergab": "Steil bergab!", "steilrampe": "Steilrampe!",
    "letzte_runde": "Letzte Runde!",
}
for key, side in SIDES.items():
    LINES.update({
        f"haarnadel_{key}": f"Haarnadel {side}!", f"scharf_{key}": f"Scharf {side}!",
        f"mittel_{key}": f"Mittel {side}!", f"leicht_{key}": f"Leicht {side}.",
        f"hindernis_{key}": f"Hindernis {side}!", f"schlammloch_{key}": f"Schlamm {side}!",
        f"eisplatte_{key}": f"Eis {side}!", f"sandwehe_{key}": f"Sand {side}!", f"schneewehe_{key}": f"Schnee {side}!",
        f"joker_{key}": f"Joker {side}!", f"joker_letzte_{key}": f"Letzte Chance, Joker {side}!",
    })
# The same calls as the second part of a chain ("Scharf links, dann Sprung"); CoPilot.PRE/POST cut the radio clicks between them
LINES.update({f"dann_{k}": "dann " + (v if v[0] in "HKBSEJ" and k.split("_")[0] not in ("scharf", "steil") else v[0].lower() + v[1:])
              for k, v in {**LINES, "bach": "Bach!", "sprung": "Sprung!"}.items() if not k.startswith(("letzte", "joker"))})


def band(x, sr, lo, hi, soft=1.0):
    """Band-pass by spectrum with gentle edges."""
    f = np.fft.rfftfreq(len(x), 1 / sr)
    g = 1 / np.sqrt(1 + (lo / np.maximum(f, 1)) ** (8 * soft)) / np.sqrt(1 + (f / hi) ** (8 * soft))
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def radio(x, sr, rng):
    # cut silence, even out loud and quiet syllables
    env = np.convolve(np.abs(x), np.ones(220) / 220, "same")
    on = np.where(env > env.max() * 0.04)[0]
    x = x[max(on[0] - 200, 0):on[-1] + 500]
    env = np.convolve(np.abs(x), np.ones(700) / 700, "same")
    x = x * (env.max() / np.maximum(env, env.max() * 0.12)) ** 0.45
    # small speaker: narrow band, overdriven
    x = band(x, sr, 380, 3100)
    x = np.tanh(x / np.abs(x).max() * 3.2)
    x = band(x, sr, 340, 3500)
    x /= np.sqrt(np.mean(x ** 2))
    pre, post = int(0.07 * sr), int(0.16 * sr)
    y = np.concatenate([np.zeros(pre), x, np.zeros(post)])
    n = len(y)
    # static: hiss that breathes, plus single crackles
    hiss = band(rng.standard_normal(n), sr, 500, 5200)
    hiss /= hiss.std()
    wob = np.interp(np.arange(n), np.arange(0, n + 900, 900), rng.uniform(0.6, 1.4, n // 900 + 2)[: len(np.arange(0, n + 900, 900))])
    level = np.full(n, 0.17)
    level[:pre] = 0.55            # squelch opens
    level[n - post:] = 0.60       # ... and closes
    level = np.convolve(np.pad(level, 120, "edge"), np.ones(240) / 240, "same")[120:-120]
    y = y + hiss * wob * level
    for _ in range(max(2, int(n / sr * 9))):
        at, ln = rng.integers(0, n - 60), rng.integers(8, 45)
        y[at:at + ln] += rng.standard_normal(ln) * np.linspace(1, 0, ln) * rng.uniform(0.5, 1.3)
    # key clicks at both ends
    for at in (40, n - 260):
        y[at:at + 90] += np.sin(np.arange(90) * 0.9) * np.exp(-np.arange(90) / 22) * 1.8
    fade = int(0.004 * sr)
    y[:fade] *= np.linspace(0, 1, fade)
    y[-fade * 4:] *= np.linspace(1, 0, fade * 4)
    y = np.tanh(y * 0.42)
    return y / np.abs(y).max() * 0.92


def main():
    voice = PiperVoice.load(sys.argv[1])
    cfg = SynthesisConfig(length_scale=0.80, noise_scale=0.5, noise_w_scale=0.333)
    for i, (name, text) in enumerate(LINES.items()):
        if sys.argv[2:] and name not in sys.argv[2:]:
            continue
        parts = list(voice.synthesize(text, cfg))
        sr = parts[0].sample_rate
        y = radio(np.concatenate([p.audio_float_array for p in parts]).astype(float), sr, np.random.default_rng(100 + i))
        with wave.open(f"{OUT}voice_{name}.wav", "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
            w.writeframes((y * 32767).astype("<i2").tobytes())
        print(f"{name:22s} {len(y) / sr:.2f}s rms={20 * np.log10(np.sqrt(np.mean(y ** 2))):.1f} dB")


main()
