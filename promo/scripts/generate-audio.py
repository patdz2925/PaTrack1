"""
Generate original, 100% copyright-free Apple-style Summer SaaS promo audio:
  - public/audio/music.mp3  (28s, 122 BPM upbeat summer house / SaaS groove)
  - public/audio/whoosh.mp3 (0.45s silky stereo transition swoosh)
  - public/audio/pop.mp3    (0.14s tactile Apple-style UI text pop)
"""

import os
import subprocess
import wave
import numpy as np

SR = 48000
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
AUDIO_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "public", "audio"))
os.makedirs(AUDIO_DIR, exist_ok=True)


def midi_to_hz(midi_note: float) -> float:
    return 440.0 * (2.0 ** ((midi_note - 69.0) / 12.0))


def save_wav_and_mp3(name: str, left: np.ndarray, right: np.ndarray) -> None:
    peak = max(np.max(np.abs(left)), np.max(np.abs(right)), 1e-6)
    if peak > 0.96:
        scale = 0.96 / peak
        left = left * scale
        right = right * scale

    stereo = np.stack([left, right], axis=1)
    pcm = np.clip(stereo * 32767.0, -32768, 32767).astype(np.int16)

    wav_path = os.path.join(AUDIO_DIR, f"_{name}.wav")
    mp3_path = os.path.join(AUDIO_DIR, f"{name}.mp3")

    with wave.open(wav_path, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())

    subprocess.run(
        [
            "ffmpeg",
            "-y",
            "-loglevel",
            "error",
            "-i",
            wav_path,
            "-codec:a",
            "libmp3lame",
            "-b:a",
            "192k",
            mp3_path,
        ],
        check=True,
    )
    os.remove(wav_path)
    print(f"[generate-audio] Wrote {mp3_path}")


def one_pole_lowpass(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
    """Fast FFT-based smooth lowpass filter."""
    freqs = np.fft.rfftfreq(len(x), d=1.0 / SR)
    spec = np.fft.rfft(x)
    # Smooth 2nd-order rolloff
    gain = 1.0 / (1.0 + (freqs / max(cutoff_hz, 20.0)) ** 4)
    return np.fft.irfft(spec * gain, n=len(x))


def bandpass_fft(x: np.ndarray, low_hz: float, high_hz: float) -> np.ndarray:
    freqs = np.fft.rfftfreq(len(x), d=1.0 / SR)
    spec = np.fft.rfft(x)
    hp = 1.0 / (1.0 + (max(low_hz, 20.0) / np.maximum(freqs, 1.0)) ** 4)
    lp = 1.0 / (1.0 + (freqs / max(high_hz, 40.0)) ** 4)
    return np.fft.irfft(spec * hp * lp, n=len(x))


def add_stereo_delay(
    left: np.ndarray,
    right: np.ndarray,
    delay_sec: float,
    feedback: float = 0.28,
    wet: float = 0.22,
) -> tuple[np.ndarray, np.ndarray]:
    d_l = int(delay_sec * SR)
    d_r = int(delay_sec * 1.333 * SR)
    out_l = left.copy()
    out_r = right.copy()
    if d_l < len(left):
        out_l[d_l:] += right[:-d_l] * wet
        if 2 * d_l < len(left):
            out_l[2 * d_l :] += left[: -2 * d_l] * (wet * feedback)
    if d_r < len(right):
        out_r[d_r:] += left[:-d_r] * wet
        if 2 * d_r < len(right):
            out_r[2 * d_r :] += right[: -2 * d_r] * (wet * feedback)
    return out_l, out_r


def synth_kick(length_samples: int) -> np.ndarray:
    t = np.arange(length_samples) / SR
    # Pitch envelope: 158 Hz -> 47 Hz
    freq = 47.0 + 111.0 * np.exp(-t * 36.0)
    phase = 2.0 * np.pi * np.cumsum(freq) / SR
    body = np.sin(phase) * np.exp(-t * 9.5)
    # Subtle attack click
    click = np.sin(2.0 * np.pi * 1600.0 * t) * np.exp(-t * 180.0) * 0.22
    env = np.minimum(1.0, t / 0.0025)
    return (body + click) * env


def synth_clap(length_samples: int, rng: np.random.Generator) -> np.ndarray:
    t = np.arange(length_samples) / SR
    noise = rng.standard_normal(length_samples)
    # Layered micro-bursts for crisp studio clap/snap feel
    env = (
        0.75 * np.exp(-np.maximum(0.0, t - 0.000) * 70.0) * (t >= 0.000)
        + 0.85 * np.exp(-np.maximum(0.0, t - 0.011) * 55.0) * (t >= 0.011)
        + 1.00 * np.exp(-np.maximum(0.0, t - 0.022) * 24.0) * (t >= 0.022)
    )
    raw = noise * env
    return bandpass_fft(raw, 900.0, 6200.0)


def synth_hat(length_samples: int, rng: np.random.Generator, decay: float = 42.0) -> np.ndarray:
    t = np.arange(length_samples) / SR
    noise = rng.standard_normal(length_samples)
    env = np.exp(-t * decay) * np.minimum(1.0, t / 0.0015)
    return bandpass_fft(noise * env, 5500.0, 14500.0)


def synth_pluck_note(freq: float, dur_sec: float, bright: float = 1.0) -> np.ndarray:
    n = int(dur_sec * SR)
    t = np.arange(n) / SR
    # Warm electric-piano / tropical-house pluck blend
    sig = (
        1.00 * np.sin(2.0 * np.pi * freq * t)
        + 0.42 * bright * np.sin(2.0 * np.pi * freq * 2.0 * t) * np.exp(-t * 7.5)
        + 0.18 * bright * np.sin(2.0 * np.pi * freq * 3.0 * t) * np.exp(-t * 14.0)
        + 0.08 * bright * np.sin(2.0 * np.pi * freq * 4.0 * t) * np.exp(-t * 22.0)
    )
    attack = np.minimum(1.0, t / 0.006)
    decay = np.exp(-t * 5.2)
    release = np.clip((dur_sec - t) / 0.02, 0.0, 1.0)
    return sig * attack * decay * release


def synth_bass_note(freq: float, dur_sec: float) -> np.ndarray:
    n = int(dur_sec * SR)
    t = np.arange(n) / SR
    sig = (
        1.0 * np.sin(2.0 * np.pi * freq * t)
        + 0.35 * np.sin(2.0 * np.pi * freq * 2.0 * t) * np.exp(-t * 6.0)
        + 0.12 * np.sin(2.0 * np.pi * freq * 3.0 * t) * np.exp(-t * 12.0)
    )
    attack = np.minimum(1.0, t / 0.005)
    decay = np.exp(-t * 3.6)
    release = np.clip((dur_sec - t) / 0.015, 0.0, 1.0)
    return sig * attack * decay * release


def generate_music() -> None:
    rng = np.random.default_rng(42)
    bpm = 122.0
    beat_sec = 60.0 / bpm
    step_sec = beat_sec / 4.0  # 16th note
    total_sec = 28.0
    n_total = int(total_sec * SR)

    drums_l = np.zeros(n_total, dtype=np.float64)
    drums_r = np.zeros(n_total, dtype=np.float64)
    music_l = np.zeros(n_total, dtype=np.float64)
    music_r = np.zeros(n_total, dtype=np.float64)
    bass_buf = np.zeros(n_total, dtype=np.float64)

    # Pre-synthesize drum hits
    kick_hit = synth_kick(int(0.28 * SR))
    clap_hit = synth_clap(int(0.22 * SR), rng)
    ch_hit = synth_hat(int(0.08 * SR), rng, decay=58.0)
    oh_hit = synth_hat(int(0.18 * SR), rng, decay=18.0)

    # Bright summer SaaS progression (4 bars, 16 steps per bar):
    # Bar 0: Fmaj7 | Bar 1: G6 | Bar 2: Em7 | Bar 3: Am9
    chords = [
        [65, 69, 72, 76],  # Fmaj7 (F4, A4, C5, E5)
        [67, 71, 74, 76],  # G6    (G4, B4, D5, E5)
        [64, 67, 71, 74],  # Em7   (E4, G4, B4, D5)
        [69, 72, 76, 79],  # Am7   (A4, C5, E5, G5)
    ]
    bass_roots = [41, 43, 40, 45]  # F2, G2, E2, A2
    # Syncopated tropical/SaaS chord hit steps within each 16-step bar
    chord_steps = [0, 3, 6, 10, 14]
    # Bouncy bassline steps (step, octave_up)
    bass_pattern = [(0, 0), (3, 12), (6, 0), (8, 0), (11, 12), (14, 0)]
    # Bright sparkle pluck top melody (step -> chord tone index + 12)
    arp_pattern = [(0, 3), (2, 2), (4, 1), (6, 3), (8, 2), (10, 3), (12, 1), (14, 2)]

    # Build sidechain ducking envelope on every quarter-note kick
    sidechain = np.ones(n_total, dtype=np.float64)

    num_steps = int(total_sec / step_sec)
    for step in range(num_steps):
        pos = int(step * step_sec * SR)
        if pos >= n_total:
            break
        bar_idx = (step // 16) % 4
        s_in_bar = step % 16

        # Four-on-the-floor kick
        if s_in_bar % 4 == 0:
            end = min(pos + len(kick_hit), n_total)
            drums_l[pos:end] += kick_hit[: end - pos] * 0.62
            drums_r[pos:end] += kick_hit[: end - pos] * 0.62
            # Smooth pump sidechain ducking
            sc_len = min(int(beat_sec * 0.55 * SR), n_total - pos)
            t_sc = np.arange(sc_len) / SR
            duck = 1.0 - 0.52 * np.exp(-t_sc * 14.0)
            sidechain[pos : pos + sc_len] = np.minimum(
                sidechain[pos : pos + sc_len], duck
            )

        # Crisp clap on beats 2 & 4 (steps 4 and 12)
        if s_in_bar in (4, 12):
            end = min(pos + len(clap_hit), n_total)
            drums_l[pos:end] += clap_hit[: end - pos] * 0.34
            drums_r[pos:end] += clap_hit[: end - pos] * 0.36

        # Offbeat open-ish hat (steps 2, 6, 10, 14) + light 16th shaker
        if s_in_bar % 4 == 2:
            end = min(pos + len(oh_hit), n_total)
            drums_l[pos:end] += oh_hit[: end - pos] * 0.16
            drums_r[pos:end] += oh_hit[: end - pos] * 0.19
        elif s_in_bar % 2 == 1:
            end = min(pos + len(ch_hit), n_total)
            vel = 0.08 if s_in_bar % 4 == 1 else 0.11
            drums_l[pos:end] += ch_hit[: end - pos] * vel
            drums_r[pos:end] += ch_hit[: end - pos] * (vel * 0.9)

        # Warm bouncy chords
        if s_in_bar in chord_steps:
            chord = chords[bar_idx]
            accent = 1.0 if s_in_bar in (0, 6) else 0.78
            for idx, note in enumerate(chord):
                sig = synth_pluck_note(midi_to_hz(note), dur_sec=0.38, bright=0.95)
                end = min(pos + len(sig), n_total)
                pan = 0.36 + 0.28 * (idx / max(len(chord) - 1, 1))
                music_l[pos:end] += sig[: end - pos] * (0.14 * accent * (1.0 - pan))
                music_r[pos:end] += sig[: end - pos] * (0.14 * accent * pan)

        # Bouncy sub/synth bass
        for b_step, oct_shift in bass_pattern:
            if s_in_bar == b_step:
                note = bass_roots[bar_idx] + oct_shift
                sig = synth_bass_note(midi_to_hz(note), dur_sec=0.28)
                end = min(pos + len(sig), n_total)
                bass_buf[pos:end] += sig[: end - pos] * (0.34 if oct_shift == 0 else 0.24)

        # Sparkly upper marimba/bell arp (kicks in after 1st bar for lift!)
        if step >= 16:
            for a_step, tone_idx in arp_pattern:
                if s_in_bar == a_step:
                    note = chords[bar_idx][tone_idx] + 12
                    sig = synth_pluck_note(midi_to_hz(note), dur_sec=0.22, bright=1.2)
                    end = min(pos + len(sig), n_total)
                    pan = 0.25 if (a_step % 4 == 0) else 0.75
                    music_l[pos:end] += sig[: end - pos] * (0.075 * (1.0 - pan))
                    music_r[pos:end] += sig[: end - pos] * (0.075 * pan)

    # Apply subtle stereo delay to chords & plucks, and sidechain pump
    music_l, music_r = add_stereo_delay(
        music_l, music_r, delay_sec=step_sec * 3.0, feedback=0.26, wet=0.24
    )
    music_l *= sidechain
    music_r *= sidechain
    bass_buf = one_pole_lowpass(bass_buf, 340.0) * sidechain

    mix_l = drums_l + music_l + bass_buf
    mix_r = drums_r + music_r + bass_buf

    # Gentle warm master bus limiting
    mix_l = np.tanh(mix_l * 1.15) * 0.92
    mix_r = np.tanh(mix_r * 1.15) * 0.92

    save_wav_and_mp3("music", mix_l, mix_r)


def generate_whoosh() -> None:
    rng = np.random.default_rng(101)
    dur = 0.45
    n = int(dur * SR)
    t = np.arange(n) / SR

    # Airy stereo noise swept cleanly by time-varying envelope + multi-band crossfade
    noise_l = rng.standard_normal(n)
    noise_r = rng.standard_normal(n)

    low_l = bandpass_fft(noise_l, 220.0, 900.0)
    mid_l = bandpass_fft(noise_l, 800.0, 2600.0)
    hi_l = bandpass_fft(noise_l, 2200.0, 6000.0)

    low_r = bandpass_fft(noise_r, 220.0, 900.0)
    mid_r = bandpass_fft(noise_r, 800.0, 2600.0)
    hi_r = bandpass_fft(noise_r, 2200.0, 6000.0)

    # Bell-shaped sweep peaking around 45% through the whoosh
    peak_env = np.sin(np.pi * (t / dur)) ** 1.6
    w_low = np.exp(-((t - 0.12) / 0.12) ** 2)
    w_mid = np.exp(-((t - 0.21) / 0.11) ** 2)
    w_hi = np.exp(-((t - 0.27) / 0.09) ** 2)

    pan_r = np.clip(t / dur, 0.15, 0.85)
    pan_l = 1.0 - pan_r

    out_l = (low_l * w_low * 0.65 + mid_l * w_mid * 0.85 + hi_l * w_hi * 0.55) * peak_env * pan_l * 1.6
    out_r = (low_r * w_low * 0.65 + mid_r * w_mid * 0.85 + hi_r * w_hi * 0.55) * peak_env * pan_r * 1.6

    # Subtle sub-air thump
    sub = np.sin(2.0 * np.pi * (90.0 + 70.0 * (t / dur)) * t) * peak_env * 0.18
    out_l = np.tanh((out_l + sub) * 1.2) * 0.88
    out_r = np.tanh((out_r + sub) * 1.2) * 0.88

    save_wav_and_mp3("whoosh", out_l, out_r)


def generate_pop() -> None:
    dur = 0.14
    n = int(dur * SR)
    t = np.arange(n) / SR

    # Tactile Apple-style rising bubble/wood UI pop
    freq = 340.0 + 520.0 * (1.0 - np.exp(-t * 48.0))
    phase = 2.0 * np.pi * np.cumsum(freq) / SR
    body = np.sin(phase) * np.exp(-t * 36.0)
    overtone = np.sin(phase * 2.0) * np.exp(-t * 75.0) * 0.28
    env = np.minimum(1.0, t / 0.002)
    sig = (body + overtone) * env * 0.85

    save_wav_and_mp3("pop", sig, sig)


if __name__ == "__main__":
    generate_music()
    generate_whoosh()
    generate_pop()
