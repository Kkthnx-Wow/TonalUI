"""Makes the sound of a new message, Media/Sounds/Message.ogg: python Tools/make-sound.py

Our own: two soft rising notes, made here from sine waves, so no license is needed. Needs numpy
and soundfile (pip install soundfile).
"""
from pathlib import Path

import numpy as np
import soundfile

OUT = Path(__file__).resolve().parent.parent / "Media" / "Sounds" / "Message.ogg"
RATE = 44100
LENGTH = 0.62
# Start in seconds, pitch in Hz, how fast it fades (seconds to 1/e), loudness.
NOTES = ((0.0, 1046.50, 0.10, 0.8), (0.11, 1567.98, 0.20, 1.0))
# Overtones over the pitch and their share: a soft, bell-like sound, not a bare beep.
TONES = ((1, 1.0), (2, 0.22), (3, 0.06))
PEAK = 0.5  # -6 dBFS, beside the game's own sounds


def main():
    t = np.arange(int(RATE * LENGTH)) / RATE
    wave = np.zeros_like(t)
    for start, pitch, fade, loud in NOTES:
        local = t - start
        on = local >= 0
        attack = np.clip(local / 0.004, 0, 1)
        envelope = np.where(on, attack * np.exp(-np.maximum(local, 0) / fade), 0)
        for overtone, share in TONES:
            wave += loud * share * envelope * np.sin(2 * np.pi * pitch * overtone * local)
    tail = int(RATE * 0.03)
    wave[-tail:] *= np.linspace(1, 0, tail)
    wave *= PEAK / np.max(np.abs(wave))
    OUT.parent.mkdir(exist_ok=True)
    soundfile.write(OUT, wave.astype(np.float32), RATE, format="OGG", subtype="VORBIS")
    print(f"{OUT} ({OUT.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
