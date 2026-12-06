#!/usr/bin/env python3
"""Generates goal-complete.wav: a rising C-major bell arpeggio, 16-bit mono PCM.

Run `python3 generate-goal-chime.py`, then copy the output into Sources/Resources/.
"""
import math
import struct
import wave

RATE = 44_100
PEAK = 0.82

# (frequency, onset seconds, decay seconds, gain)
NOTES = [
    (1046.50, 0.00, 0.95, 1.00),   # C6
    (1318.51, 0.085, 0.95, 0.92),  # E6
    (1567.98, 0.170, 1.05, 0.88),  # G6
    (2093.00, 0.280, 1.35, 0.78),  # C7, the one that lingers
]
# Bell partials (ratio, amplitude, decay multiplier); slight detuning stops it sounding like a test tone.
PARTIALS = [(1.0, 1.0, 1.0), (2.01, 0.42, 0.72), (2.99, 0.2, 0.55), (4.97, 0.09, 0.4)]

DURATION = 1.8


def render() -> list[float]:
    frames = int(RATE * DURATION)
    out = [0.0] * frames
    for freq, onset, decay, gain in NOTES:
        start = int(onset * RATE)
        for i in range(start, frames):
            t = (i - start) / RATE
            # 6ms attack avoids a click.
            attack = min(t / 0.006, 1.0)
            sample = 0.0
            for ratio, amp, decay_mult in PARTIALS:
                sample += amp * math.sin(2 * math.pi * freq * ratio * t) * math.exp(
                    -t / (decay * decay_mult))
            out[i] += gain * attack * sample
    return out


def main() -> None:
    samples = render()
    loudest = max(abs(s) for s in samples) or 1.0
    scale = PEAK / loudest

    with wave.open("goal-complete.wav", "w") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes(
            b"".join(
                struct.pack("<h", int(max(-1.0, min(1.0, s * scale)) * 32_767))
                for s in samples))
    print(f"wrote goal-complete.wav ({DURATION}s, {RATE}Hz)")


if __name__ == "__main__":
    main()
