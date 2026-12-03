#!/usr/bin/env python3
"""
Keynap Studio Audio Asset Pipeline (100% First-Party CC0 Physical-Modeling Synthesis + Mastering)
- 13 UI & Focus Cues (.caf, LEI16 44.1kHz stereo, <3.0s, peak normalized to exact -3.0 dBFS)
- 3 Seamless 60-Second Ambient Focus Loops (.m4a, AAC 128kbps stereo, <1.1MB each, 4s equal-power crossfade)
"""

import math
import os
import random
import struct
import subprocess
import tempfile
import wave

SR = 44100
TARGET_PEAK = 10 ** (-3.0 / 20.0)  # Exact -3.0 dBFS (~0.70795)

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT_DIR, "Resources", "Audio")
os.makedirs(OUT_DIR, exist_ok=True)


def normalize_stereo(left, right, target_peak=TARGET_PEAK):
    peak = max(max((abs(x) for x in left), default=1e-9), max((abs(x) for x in right), default=1e-9))
    if peak < 1e-9:
        return left, right
    scale = target_peak / peak
    return [max(-0.99, min(0.99, x * scale)) for x in left], [max(-0.99, min(0.99, x * scale)) for x in right]


def add_subtle_room_reverb(left, right, wet=0.14):
    """Adds a clean, lush Schroeder-style stereo early-reflection & short tail room sheen."""
    n = len(left)
    out_l = list(left)
    out_r = list(right)
    taps_l = [(int(0.017 * SR), 0.45), (int(0.031 * SR), 0.32), (int(0.053 * SR), 0.22), (int(0.089 * SR), 0.14)]
    taps_r = [(int(0.021 * SR), 0.45), (int(0.037 * SR), 0.32), (int(0.061 * SR), 0.22), (int(0.097 * SR), 0.14)]
    for delay, gain in taps_l:
        for i in range(delay, n):
            out_l[i] += left[i - delay] * gain * wet
    for delay, gain in taps_r:
        for i in range(delay, n):
            out_r[i] += right[i - delay] * gain * wet
    return out_l, out_r


def lowpass_1pole(buf, cutoff_hz):
    rc = 1.0 / (2.0 * math.pi * cutoff_hz)
    dt = 1.0 / SR
    alpha = dt / (rc + dt)
    out = [0.0] * len(buf)
    prev = 0.0
    for i, x in enumerate(buf):
        prev = prev + alpha * (x - prev)
        out[i] = prev
    return out


def write_wav_stereo(path, left, right):
    n = len(left)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        frames = bytearray(n * 4)
        for i in range(n):
            l_val = int(max(-32767, min(32767, round(left[i] * 32767.0))))
            r_val = int(max(-32767, min(32767, round(right[i] * 32767.0))))
            struct.pack_into("<hh", frames, i * 4, l_val, r_val)
        wf.writeframes(frames)


def save_caf(name, left, right=None, reverb_wet=0.12):
    if right is None:
        right = list(left)
    if reverb_wet > 0:
        left, right = add_subtle_room_reverb(left, right, wet=reverb_wet)
    # Soft fade-out final 25ms for guaranteed zero click
    fade = min(len(left) // 4, int(0.025 * SR))
    for i in range(fade):
        w = i / max(1, fade)
        left[len(left) - 1 - i] *= w
        right[len(right) - 1 - i] *= w

    left, right = normalize_stereo(left, right, TARGET_PEAK)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        wav_path = tf.name
    try:
        write_wav_stereo(wav_path, left, right)
        out_path = os.path.join(OUT_DIR, f"{name}.caf")
        subprocess.run(["afconvert", "-f", "caff", "-d", "LEI16", wav_path, out_path], check=True)
    finally:
        if os.path.exists(wav_path):
            os.remove(wav_path)


def save_m4a_loop(name, left, right, target_peak=0.42):
    left, right = normalize_stereo(left, right, target_peak)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        wav_path = tf.name
    try:
        write_wav_stereo(wav_path, left, right)
        out_path = os.path.join(OUT_DIR, f"{name}.m4a")
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "128000", wav_path, out_path], check=True)
    finally:
        if os.path.exists(wav_path):
            os.remove(wav_path)


def modal_note(dur, partials, attack=0.012, mallet_noise=0.0, rng_seed=42):
    """Physical modal synthesis with optional soft felt/wood mallet attack transient."""
    n = int(SR * dur)
    rng = random.Random(rng_seed)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        atk = min(1.0, (t / max(1e-5, attack)) ** 0.85)
        s = 0.0
        for f, amp, dec in partials:
            s += amp * math.exp(-t / max(1e-5, dec)) * math.sin(2.0 * math.pi * f * t)
        if mallet_noise > 0 and t < 0.018:
            s += mallet_noise * math.exp(-t / 0.0035) * rng.uniform(-1.0, 1.0)
        out[i] = s * atk
    return out


def mix_stereo(dst_l, dst_r, mono_clip, offset_sec, gain=1.0, pan=0.5):
    start = int(offset_sec * SR)
    gl = gain * math.cos(pan * math.pi * 0.5)
    gr = gain * math.sin(pan * math.pi * 0.5)
    for i, v in enumerate(mono_clip):
        idx = start + i
        if 0 <= idx < len(dst_l):
            dst_l[idx] += v * gl
            dst_r[idx] += v * gr


def make_cues():
    # ============================================================
    # 1. Start Focus (3 options, <0.45s, calm organic cue)
    # ============================================================
    # 1a. Rosewood Block (hollow cavity + soft wooden transient)
    wb = modal_note(0.32, [(610, 1.0, 0.044), (1418, 0.34, 0.020), (268, 0.28, 0.032)], attack=0.003, mallet_noise=0.14, rng_seed=11)
    save_caf("start_woodblock", lowpass_1pole(wb, 3800), reverb_wet=0.10)

    # 1b. Soft Fingertip Tap (warm ceramic desk tap)
    tap = modal_note(0.24, [(345, 1.0, 0.030), (775, 0.25, 0.015), (165, 0.40, 0.022)], attack=0.004, mallet_noise=0.18, rng_seed=12)
    save_caf("start_softtap", lowpass_1pole(tap, 2600), reverb_wet=0.08)

    # 1c. Zen Bamboo Knock (shishi-odoshi hollow tube)
    bam = modal_note(0.38, [(485, 1.0, 0.062), (994, 0.42, 0.034), (1492, 0.16, 0.020), (242, 0.18, 0.040)], attack=0.005, mallet_noise=0.10, rng_seed=13)
    save_caf("start_bamboo", lowpass_1pole(bam, 4200), reverb_wet=0.14)

    # ============================================================
    # 2. Focus Complete (3 options, 2.1s–2.8s, gentle fade-in wake!)
    # ============================================================
    # 2a. Tibetan Singing Bowl (authentic bronze modal ratios 1 : 2.756 : 5.404 + warm stereo beating)
    dur = 2.80
    n = int(SR * dur)
    l_bowl = [0.0] * n
    r_bowl = [0.0] * n
    f0 = 261.63  # Warm C4
    for i in range(n):
        t = i / SR
        atk = min(1.0, (t / 0.070) ** 1.15)  # Gentle felt-mallet bloom
        tail = min(1.0, max(0.0, (dur - t) / 0.35))
        s_l = (
            1.00 * math.exp(-t / 1.35) * math.sin(2 * math.pi * f0 * t)
            + 0.44 * math.exp(-t / 1.25) * math.sin(2 * math.pi * (f0 + 1.15) * t)
            + 0.30 * math.exp(-t / 0.88) * math.sin(2 * math.pi * (f0 * 2.756) * t)
            + 0.12 * math.exp(-t / 0.52) * math.sin(2 * math.pi * (f0 * 5.404) * t)
        ) * atk * tail
        s_r = (
            1.00 * math.exp(-t / 1.35) * math.sin(2 * math.pi * f0 * t + 0.18)
            + 0.44 * math.exp(-t / 1.25) * math.sin(2 * math.pi * (f0 + 1.05) * t + 0.32)
            + 0.30 * math.exp(-t / 0.88) * math.sin(2 * math.pi * (f0 * 2.762) * t)
            + 0.12 * math.exp(-t / 0.52) * math.sin(2 * math.pi * (f0 * 5.412) * t)
        ) * atk * tail
        l_bowl[i] = s_l
        r_bowl[i] = s_r
    save_caf("focus_end_bowl", l_bowl, r_bowl, reverb_wet=0.18)

    # 2b. Soft Temple / Celesta Bell (gentle C5 + G5 velvet bloom)
    n_bell = int(SR * 2.35)
    bl, br = [0.0] * n_bell, [0.0] * n_bell
    n1 = modal_note(1.9, [(523.25, 1.0, 0.62), (1046.5, 0.24, 0.30), (1568.0, 0.08, 0.16)], attack=0.032)
    n2 = modal_note(1.7, [(783.99, 0.82, 0.58), (1567.98, 0.18, 0.26)], attack=0.034)
    mix_stereo(bl, br, n1, 0.0, 1.0, pan=0.42)
    mix_stereo(bl, br, n2, 0.28, 0.88, pan=0.58)
    save_caf("focus_end_bell", bl, br, reverb_wet=0.18)

    # 2c. Serene Triad Wind Chime (C5 -> E5 -> G5 calm rising)
    n_tri = int(SR * 2.55)
    tl, tr = [0.0] * n_tri, [0.0] * n_tri
    c5 = modal_note(1.7, [(523.25, 1.0, 0.52), (1046.5, 0.18, 0.24)], attack=0.026)
    e5 = modal_note(1.7, [(659.25, 1.0, 0.54), (1318.5, 0.18, 0.24)], attack=0.026)
    g5 = modal_note(1.8, [(783.99, 1.0, 0.64), (1567.98, 0.18, 0.28)], attack=0.026)
    mix_stereo(tl, tr, c5, 0.00, 0.85, pan=0.38)
    mix_stereo(tl, tr, e5, 0.25, 0.92, pan=0.50)
    mix_stereo(tl, tr, g5, 0.50, 1.00, pan=0.62)
    save_caf("focus_end_triad", tl, tr, reverb_wet=0.20)

    # ============================================================
    # 3. Break Complete (3 options, brighter & shorter <1.4s)
    # ============================================================
    # 3a. Bright Duo Chime (G5 -> C6)
    n_duo = int(SR * 1.30)
    dl, dr = [0.0] * n_duo, [0.0] * n_duo
    mix_stereo(dl, dr, modal_note(0.88, [(783.99, 1.0, 0.26), (1567.98, 0.22, 0.12)], attack=0.012), 0.0, 0.88, pan=0.44)
    mix_stereo(dl, dr, modal_note(0.98, [(1046.50, 1.0, 0.34), (2093.0, 0.18, 0.14)], attack=0.012), 0.18, 1.0, pan=0.56)
    save_caf("break_end_duo", dl, dr, reverb_wet=0.14)

    # 3b. Rosewood Marimba (authentic 1 : 4.0 overtone ratio, E5 -> A5)
    n_mar = int(SR * 1.10)
    ml, mr = [0.0] * n_mar, [0.0] * n_mar
    mix_stereo(ml, mr, modal_note(0.55, [(659.25, 1.0, 0.14), (2637.0, 0.18, 0.04)], attack=0.005, mallet_noise=0.08, rng_seed=21), 0.0, 0.92, pan=0.44)
    mix_stereo(ml, mr, modal_note(0.75, [(880.0, 1.0, 0.20), (3520.0, 0.15, 0.05)], attack=0.005, mallet_noise=0.08, rng_seed=22), 0.16, 1.0, pan=0.56)
    save_caf("break_end_marimba", ml, mr, reverb_wet=0.12)

    # 3c. Soft Glass Chime (A5 -> D6)
    n_gl = int(SR * 1.32)
    gl_l, gl_r = [0.0] * n_gl, [0.0] * n_gl
    mix_stereo(gl_l, gl_r, modal_note(0.85, [(880.0, 0.95, 0.28), (1760.0, 0.20, 0.14)], attack=0.014), 0.0, 0.86, pan=0.42)
    mix_stereo(gl_l, gl_r, modal_note(0.96, [(1174.66, 1.0, 0.34), (2349.32, 0.18, 0.16)], attack=0.014), 0.20, 1.0, pan=0.58)
    save_caf("break_end_glass", gl_l, gl_r, reverb_wet=0.16)

    # ============================================================
    # 4. Pause / Resume (<0.15s subtle tactile click)
    # ============================================================
    p_click = modal_note(0.13, [(420, 1.0, 0.016), (860, 0.20, 0.008)], attack=0.003, mallet_noise=0.12, rng_seed=31)
    save_caf("ui_pause_click", lowpass_1pole(p_click, 2400), reverb_wet=0.04)

    # ============================================================
    # 5. Last 10s Tick (<0.16s warm muted wooden pendulum tick)
    # ============================================================
    tick = modal_note(0.15, [(790, 0.85, 0.014), (1580, 0.20, 0.007), (310, 0.35, 0.018)], attack=0.002, mallet_noise=0.16, rng_seed=41)
    save_caf("tick_pendulum", lowpass_1pole(tick, 2800), reverb_wet=0.06)

    # ============================================================
    # 6. Cleaning Lock & Unlock (<0.50s precision mechanical feedback)
    # ============================================================
    n_lk = int(SR * 0.26)
    lkl, lkr = [0.0] * n_lk, [0.0] * n_lk
    mix_stereo(lkl, lkr, modal_note(0.14, [(215, 1.0, 0.028), (430, 0.32, 0.014), (110, 0.45, 0.022)], attack=0.003, mallet_noise=0.14, rng_seed=51), 0.0, 1.0)
    mix_stereo(lkl, lkr, modal_note(0.13, [(160, 0.80, 0.024), (320, 0.20, 0.012)], attack=0.003, mallet_noise=0.10, rng_seed=52), 0.062, 0.88)
    save_caf("clean_lock", lowpass_1pole(lkl, 2600), lowpass_1pole(lkr, 2600), reverb_wet=0.05)

    n_ul = int(SR * 0.46)
    ull, ulr = [0.0] * n_ul, [0.0] * n_ul
    mix_stereo(ull, ulr, modal_note(0.16, [(295, 0.82, 0.028), (590, 0.20, 0.014)], attack=0.004, mallet_noise=0.08, rng_seed=53), 0.0, 0.82, pan=0.45)
    mix_stereo(ull, ulr, modal_note(0.34, [(440.0, 0.90, 0.095), (659.25, 0.68, 0.125)], attack=0.010), 0.075, 1.0, pan=0.55)
    save_caf("clean_unlock", ull, ulr, reverb_wet=0.12)


def crossfade_loop(left, right, fade_sec=4.0):
    """Equal-power 4-second crossfade creating a mathematically seamless loop with zero click."""
    fade_n = int(SR * fade_sec)
    body_n = len(left) - fade_n
    out_l = left[:body_n]
    out_r = right[:body_n]
    for i in range(fade_n):
        w = i / fade_n
        g_in = math.sin(w * math.pi * 0.5)
        g_out = math.cos(w * math.pi * 0.5)
        out_l[i] = out_l[i] * g_in + left[body_n + i] * g_out
        out_r[i] = out_r[i] * g_in + right[body_n + i] * g_out
    return out_l, out_r


def make_ambient_loops():
    # 64s raw -> 60s seamless stereo loop (~960 KB AAC 128kbps, well below 2MB, zero loop fatigue!)
    dur = 64.0
    n = int(SR * dur)

    # 1. Velvet Stereo Brown Noise (warm low-pass rolled off above 680Hz + subtle oceanic spatial drift)
    rng = random.Random(1701)
    l_br = [0.0] * n
    r_br = [0.0] * n
    acc_l = acc_r = 0.0
    for i in range(n):
        t = i / SR
        acc_l = (acc_l + rng.uniform(-1.0, 1.0) * 0.038) * 0.989
        acc_r = (acc_r + rng.uniform(-1.0, 1.0) * 0.038) * 0.989
        swell_l = 0.93 + 0.07 * math.sin(2.0 * math.pi * t / 12.0)
        swell_r = 0.93 + 0.07 * math.cos(2.0 * math.pi * t / 15.0)
        l_br[i] = acc_l * swell_l
        r_br[i] = acc_r * swell_r
    l_br = lowpass_1pole(l_br, 680)
    r_br = lowpass_1pole(r_br, 680)
    l_br, r_br = crossfade_loop(l_br, r_br, 4.0)
    save_m4a_loop("ambient_brown", l_br, r_br, target_peak=0.42)

    # 2. Natural Gentle Rain (layered pink/brown rainbed + soft roof patter + delicate droplets, smooth 5kHz roll-off)
    rng = random.Random(2026)
    l_rn = [0.0] * n
    r_rn = [0.0] * n
    lp1_l = lp2_l = lp3_l = 0.0
    lp1_r = lp2_r = lp3_r = 0.0
    for i in range(n):
        t = i / SR
        wl = rng.uniform(-1.0, 1.0)
        wr = rng.uniform(-1.0, 1.0)
        lp1_l = lp1_l * 0.78 + wl * 0.22
        lp2_l = lp2_l * 0.94 + lp1_l * 0.06
        lp3_l = lp3_l * 0.985 + lp2_l * 0.015
        lp1_r = lp1_r * 0.78 + wr * 0.22
        lp2_r = lp2_r * 0.94 + lp1_r * 0.06
        lp3_r = lp3_r * 0.985 + lp2_r * 0.015
        gust = 0.92 + 0.08 * math.sin(2.0 * math.pi * t / 16.0)
        l_rn[i] = (lp1_l * 0.28 + lp2_l * 0.45 + lp3_l * 0.55) * gust
        r_rn[i] = (lp1_r * 0.28 + lp2_r * 0.45 + lp3_r * 0.55) * gust

    # Soft natural raindrop micro-impulses
    for _ in range(720):
        pos = rng.randint(200, n - 2000)
        freq = rng.uniform(950, 2600)
        amp = rng.uniform(0.015, 0.075)
        pan = rng.uniform(0.12, 0.88)
        for j in range(700):
            tt = j / SR
            drop = amp * math.exp(-tt / 0.0075) * math.sin(2.0 * math.pi * freq * tt)
            l_rn[pos + j] += drop * (1.0 - pan)
            r_rn[pos + j] += drop * pan
    l_rn = lowpass_1pole(l_rn, 4800)
    r_rn = lowpass_1pole(r_rn, 4800)
    l_rn, r_rn = crossfade_loop(l_rn, r_rn, 4.0)
    save_m4a_loop("ambient_rain", l_rn, r_rn, target_peak=0.40)

    # 3. Warm Quiet Cafe Room Tone (soft distant murmur bed + gentle espresso steam + delicate porcelain clinks)
    rng = random.Random(3099)
    l_cf = [0.0] * n
    r_cf = [0.0] * n
    b1_l = b2_l = b1_r = b2_r = 0.0
    for i in range(n):
        t = i / SR
        wl = rng.uniform(-1.0, 1.0)
        wr = rng.uniform(-1.0, 1.0)
        b1_l = b1_l * 0.945 + wl * 0.055
        b2_l = b2_l * 0.991 + b1_l * 0.009
        b1_r = b1_r * 0.945 + wr * 0.055
        b2_r = b2_r * 0.991 + b1_r * 0.009
        cad_l = 0.78 + 0.14 * math.sin(2.0 * math.pi * t * 0.31) + 0.08 * math.cos(2.0 * math.pi * t * 0.17)
        cad_r = 0.78 + 0.14 * math.cos(2.0 * math.pi * t * 0.27) + 0.08 * math.sin(2.0 * math.pi * t * 0.13)
        l_cf[i] = (b1_l * 0.42 + b2_l * 1.45) * cad_l
        r_cf[i] = (b1_r * 0.42 + b2_r * 1.45) * cad_r

    # Subtle distant ceramic cup touches
    for _ in range(28):
        pos = rng.randint(SR, n - SR)
        f1 = rng.uniform(2100, 3000)
        amp = rng.uniform(0.012, 0.032)
        pan = rng.uniform(0.18, 0.82)
        for j in range(3000):
            tt = j / SR
            clink = amp * math.exp(-tt / 0.030) * (math.sin(2.0 * math.pi * f1 * tt) + 0.38 * math.sin(2.0 * math.pi * f1 * 1.49 * tt))
            l_cf[pos + j] += clink * (1.0 - pan)
            r_cf[pos + j] += clink * pan
    l_cf = lowpass_1pole(l_cf, 3400)
    r_cf = lowpass_1pole(r_cf, 3400)
    l_cf, r_cf = crossfade_loop(l_cf, r_cf, 4.0)
    save_m4a_loop("ambient_cafe", l_cf, r_cf, target_peak=0.38)


if __name__ == "__main__":
    make_cues()
    make_ambient_loops()
    print("Mastered Keynap audio assets in:", OUT_DIR)
    for fn in sorted(os.listdir(OUT_DIR)):
        fp = os.path.join(OUT_DIR, fn)
        print(f"  {fn:24s} {os.path.getsize(fp)/1024:6.1f} KB")
