#!/usr/bin/env python3
"""Generate real WAV audio assets for Chain Brothers 3D using only stdlib.

Creates pre-baked sound effect and ambient music WAV files (16-bit PCM) so the
game ships with real audio assets instead of only runtime synthesis.
"""
import wave
import struct
import math
import os


def write_wav(path, samples, sample_rate=44100):
    """Write a 16-bit PCM WAV file from a list of floats in [-1, 1]."""
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        int_samples = [int(max(-1.0, min(1.0, s)) * 32767) for s in samples]
        wf.writeframes(struct.pack("<%dh" % len(int_samples), *int_samples))
    print(f"  wrote {path} ({len(samples)} samples, {sample_rate}Hz)")


def env_attack_decay(s, dur, attack=0.01, decay=0.1, sustain_level=0.7):
    """ADSR envelope at sample position s (seconds) for duration dur."""
    if s < attack:
        return s / attack
    elif s < attack + decay:
        t = (s - attack) / decay
        return 1.0 - t * (1.0 - sustain_level)
    elif s < dur:
        return sustain_level
    else:
        return 0.0


def synth_tone(freq, dur, sample_rate=44100, wave_type="sine", amp=0.3,
               attack=0.005, decay=0.05, sustain_level=0.7):
    """Synthesize a single tone with ADSR envelope."""
    samples = []
    n = int(dur * sample_rate)
    for i in range(n):
        t = i / sample_rate
        env = env_attack_decay(t, dur, attack, decay, sustain_level)
        if wave_type == "sine":
            v = math.sin(2 * math.pi * freq * t)
        elif wave_type == "square":
            v = 1.0 if math.sin(2 * math.pi * freq * t) >= 0 else -1.0
        elif wave_type == "triangle":
            v = 2 * abs(2 * (t * freq - math.floor(t * freq + 0.5))) - 1
        elif wave_type == "sawtooth":
            v = 2 * (t * freq - math.floor(t * freq + 0.5))
        else:
            v = math.sin(2 * math.pi * freq * t)
        samples.append(v * env * amp)
    return samples


def synth_chirp(freq_start, freq_end, dur, sample_rate=44100, amp=0.3):
    """Frequency sweep (chirp) for UI/coin sounds."""
    samples = []
    n = int(dur * sample_rate)
    for i in range(n):
        t = i / sample_rate
        frac = t / dur
        freq = freq_start + (freq_end - freq_start) * frac
        env = 1.0 - frac
        v = math.sin(2 * math.pi * freq * t)
        samples.append(v * env * amp)
    return samples


def synth_noise(dur, sample_rate=44100, amp=0.2, decay=0.3):
    """Filtered noise burst for impacts."""
    import random
    random.seed(42)
    samples = []
    n = int(dur * sample_rate)
    for i in range(n):
        t = i / sample_rate
        env = math.exp(-t * decay / 0.01)
        # Simple low-pass by averaging recent samples
        v = random.uniform(-1, 1)
        samples.append(v * env * amp)
    # Apply a crude low-pass filter
    filtered = []
    prev = 0.0
    for s in samples:
        prev = prev * 0.5 + s * 0.5
        filtered.append(prev)
    return filtered


def synth_melody(notes, sample_rate=44100, amp=0.25, wave_type="triangle"):
    """Synthesize a sequence of (freq, duration) notes into a melody."""
    samples = []
    for freq, dur in notes:
        tone = synth_tone(freq, dur, sample_rate, wave_type, amp,
                           attack=0.01, decay=0.05, sustain_level=0.8)
        samples.extend(tone)
        # Small gap between notes
        gap = [0.0] * int(0.02 * sample_rate)
        samples.extend(gap)
    return samples


# Music note frequencies (Hz)
NOTE_C4 = 261.63
NOTE_D4 = 293.66
NOTE_E4 = 329.63
NOTE_F4 = 349.23
NOTE_G4 = 392.00
NOTE_A4 = 440.00
NOTE_B4 = 493.88
NOTE_C5 = 523.25
NOTE_D5 = 587.33
NOTE_E5 = 659.25


def main():
    out_dir = "assets/audio"
    os.makedirs(out_dir, exist_ok=True)
    sr = 44100

    print("Generating audio assets...")

    # --- Sound effects ---
    write_wav(f"{out_dir}/sfx_jump.wav",
              synth_chirp(300, 600, 0.15, sr, 0.3), sr)
    write_wav(f"{out_dir}/sfx_coin.wav",
              synth_chirp(800, 1200, 0.12, sr, 0.3), sr)
    write_wav(f"{out_dir}/sfx_land.wav",
              synth_tone(120, 0.1, sr, "sine", 0.3, attack=0.001, decay=0.08), sr)
    write_wav(f"{out_dir}/sfx_pull.wav",
              synth_chirp(200, 400, 0.2, sr, 0.25), sr)
    write_wav(f"{out_dir}/sfx_switch.wav",
              synth_tone(600, 0.08, sr, "square", 0.2), sr)
    write_wav(f"{out_dir}/sfx_death.wav",
              synth_chirp(400, 80, 0.4, sr, 0.3), sr)
    write_wav(f"{out_dir}/sfx_win.wav",
              synth_melody([
                  (NOTE_C5, 0.2), (NOTE_E5, 0.2), (784.0, 0.2),
                  (NOTE_C5, 0.3), (NOTE_E5, 0.2), (784.0, 0.2),
                  (NOTE_C5, 0.5),
              ], sr), sr)
    write_wav(f"{out_dir}/sfx_checkpoint.wav",
              synth_chirp(500, 900, 0.2, sr, 0.3), sr)
    write_wav(f"{out_dir}/sfx_click.wav",
              synth_tone(800, 0.05, sr, "square", 0.15), sr)
    write_wav(f"{out_dir}/sfx_step.wav",
              synth_tone(100, 0.04, sr, "sine", 0.1, attack=0.001, decay=0.03), sr)

    # --- Ambient loops ---
    # Calm ambient drone for menus
    ambient = []
    for i in range(sr * 4):  # 4 seconds
        t = i / sr
        # Two detuned oscillators for a warm pad
        v1 = math.sin(2 * math.pi * NOTE_A4 * t) * 0.15
        v2 = math.sin(2 * math.pi * NOTE_A4 * 1.01 * t) * 0.12
        v3 = math.sin(2 * math.pi * NOTE_E4 * t) * 0.10
        # Slow amplitude modulation
        am = 0.7 + 0.3 * math.sin(2 * math.pi * 0.1 * t)
        ambient.append((v1 + v2 + v3) * am)
    write_wav(f"{out_dir}/ambient_loop.wav", ambient, sr)

    # Background music - cheerful looping melody
    music_notes = []
    melody = [
        (NOTE_C4, 0.3), (NOTE_E4, 0.3), (NOTE_G4, 0.3), (NOTE_E4, 0.3),
        (NOTE_A4, 0.3), (NOTE_G4, 0.3), (NOTE_E4, 0.3), (NOTE_D4, 0.3),
        (NOTE_C4, 0.6),
        (NOTE_D4, 0.3), (NOTE_F4, 0.3), (NOTE_A4, 0.3), (NOTE_F4, 0.3),
        (NOTE_G4, 0.3), (NOTE_E4, 0.3), (NOTE_D4, 0.3),
        (NOTE_C4, 0.6),
        (NOTE_G4, 0.3), (NOTE_A4, 0.3), (NOTE_B4, 0.3), (NOTE_C5, 0.3),
        (NOTE_B4, 0.3), (NOTE_A4, 0.3), (NOTE_G4, 0.3), (NOTE_E4, 0.3),
        (NOTE_C4, 0.6),
    ]
    music_samples = synth_melody(melody, sr, 0.2, "triangle")
    write_wav(f"{out_dir}/music_loop.wav", music_samples, sr)

    print("Done. Audio assets generated in", out_dir)


if __name__ == "__main__":
    main()
