#!/usr/bin/env python3
"""Generate the Lazer Chaser placeholder sound effects (GDD section 6).

Every sound is synthesized from sines and seeded noise. No samples are used.
The output is deterministic: each cue has its own fixed random seed, so editing
one cue leaves the others unchanged.

Requires Python 3.9+ and numpy.

    python3 tools/audio/generate_sfx.py             # write assets/audio/*.wav
    python3 tools/audio/generate_sfx.py --out DIR   # write somewhere else
    python3 tools/audio/generate_sfx.py --check     # only measure existing files

Both modes print a measurement table and exit 1 if a file breaks the spec.

To tweak a cue, edit the constants at the top of its function. Output peak
levels and maximum lengths live in CUES near the bottom.
"""

import argparse
import sys
import wave
from pathlib import Path

import numpy as np

SR = 44100
DEFAULT_OUT = Path(__file__).resolve().parents[2] / "assets" / "audio"


# --- Building blocks -------------------------------------------------------

def seconds(duration):
    """Time axis in seconds."""
    return np.arange(int(round(duration * SR))) / SR


def curve(t, points):
    """Smooth automation through (time_s, value) points (cosine easing)."""
    times, values = zip(*points)
    index = np.clip(np.searchsorted(times, t, side="right") - 1, 0, len(times) - 2)
    t0, t1 = np.take(times, index), np.take(times, index + 1)
    v0, v1 = np.take(values, index), np.take(values, index + 1)
    x = np.clip((t - t0) / (t1 - t0), 0.0, 1.0)
    return v0 + (v1 - v0) * (0.5 - 0.5 * np.cos(np.pi * x))


def band_noise(rng, n, low, high):
    """White noise limited to low..high Hz with soft edges, at unit RMS."""
    freqs = np.fft.rfftfreq(n, 1 / SR)
    gain = 1 / np.sqrt(1 + (low / np.maximum(freqs, 1e-6)) ** 6)
    gain /= np.sqrt(1 + (freqs / high) ** 6)
    out = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * gain, n)
    return out / np.sqrt(np.mean(out ** 2))


def voice(f0, tilt):
    """Band-limited buzzy source. A larger tilt is mellower."""
    phase = 2 * np.pi * np.cumsum(f0) / SR
    out = np.zeros_like(f0)
    for k in range(1, int(16000 / f0.min()) + 1):
        out += np.where(k * f0 < 16000, np.sin(k * phase) / k ** tilt, 0.0)
    return out


def formant(x, centre, q):
    """Band-pass with a moving centre frequency (state-variable filter)."""
    g = np.tan(np.pi * np.broadcast_to(centre, x.shape) / SR)
    k = 1.0 / q
    out = np.empty_like(x)
    s1 = s2 = 0.0
    for i in range(len(x)):
        a = 1.0 / (1.0 + g[i] * (g[i] + k))
        band = a * (s1 + g[i] * (x[i] - s2))
        low = s2 + g[i] * band
        s1, s2 = 2 * band - s1, 2 * low - s2
        out[i] = k * band
    return out


def ring(t, modes, attack=0.0004):
    """Struck-object tone. modes = [(Hz, amplitude, decay_s), ...]."""
    out = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in modes)
    return out * np.clip(t / attack, 0, 1)


def add_at(buffer, sound, start_s, wrap=False):
    """Mix sound into buffer. wrap=True folds the tail to the loop's start."""
    index = int(round(start_s * SR)) + np.arange(len(sound))
    if wrap:
        np.add.at(buffer, index % len(buffer), sound)
    else:
        keep = index < len(buffer)
        buffer[index[keep]] += sound[keep]


# --- Cues ------------------------------------------------------------------

def claw_taps_loop():
    """Eight light nail ticks: two scampering four-beat strides."""
    LENGTH = 0.72
    # Slightly uneven spacing and level, so it scampers and does not tick.
    # (start_s, level, pitch multiplier)
    TAPS = [
        (0.012, 1.00, 1.00), (0.094, 0.62, 1.13),
        (0.192, 0.85, 0.93), (0.281, 0.55, 1.08),
        (0.371, 0.94, 1.03), (0.457, 0.66, 1.17),
        (0.549, 0.80, 0.90), (0.643, 0.58, 1.10),
    ]
    rng = np.random.default_rng(101)
    out = np.zeros(int(round(LENGTH * SR)))
    t = seconds(0.06)
    for start, level, pitch in TAPS:
        nail = ring(t, [(1750 * pitch, 0.8, 0.0065), (2900 * pitch, 0.6, 0.0045),
                        (4700 * pitch, 0.25, 0.0025)])
        pad = ring(t, [(420 * pitch, 0.45, 0.010)], attack=0.002)
        tick = 0.12 * band_noise(rng, len(t), 1500, 5500) * np.exp(-t / 0.002)
        tick *= np.clip(t / 0.0004, 0, 1)
        add_at(out, level * (nail + pad + tick), start, wrap=True)
    return out


def paw_scuff():
    """Paw pads braking on ceramic: falling brush noise and a small squeak."""
    LENGTH = 0.28
    rng = np.random.default_rng(202)
    t = seconds(LENGTH)
    env = curve(t, [(0, 0), (0.018, 1), (0.09, 0.65), (LENGTH, 0)])
    brush = formant(band_noise(rng, len(t), 300, 7000),
                    curve(t, [(0, 2600), (LENGTH, 900)]), 1.1)
    # Stick-slip judder that slows as he stops.
    judder = np.cumsum(curve(t, [(0, 62), (LENGTH, 26)])) / SR
    brush *= 0.68 + 0.32 * np.sin(2 * np.pi * judder)
    squeak = voice(curve(t, [(0, 880), (0.05, 1080), (0.16, 700), (LENGTH, 640)]), 2.2)
    squeak *= curve(t, [(0, 0), (0.03, 1), (0.15, 0), (LENGTH, 0)])
    return env * brush + 0.09 * squeak


def _thump(rng, length, f_start, f_end, decay, fluff_level, tick_level):
    """Soft body drop shared by both pounce landings."""
    t = seconds(length)
    f0 = f_end + (f_start - f_end) * np.exp(-t / 0.028)
    phase = 2 * np.pi * np.cumsum(f0) / SR
    # The upper partials keep the thump audible on laptop speakers.
    body = (np.sin(phase) * np.exp(-t / decay)
            + 0.50 * np.sin(2 * phase) * np.exp(-t / (decay * 0.7))
            + 0.22 * np.sin(3 * phase) * np.exp(-t / (decay * 0.5)))
    body *= curve(t, [(0, 0), (0.004, 1), (length, 1)])
    fluff = band_noise(rng, len(t), 150, 1100) * np.exp(-t / 0.032)
    fluff *= curve(t, [(0, 0), (0.006, 1), (length, 1)])
    out = body + fluff_level * fluff
    # Front claws touch down just after the body.
    tick_t = seconds(0.04)
    for start, pitch in ((0.018, 1.0), (0.041, 1.12)):
        tick = ring(tick_t, [(1750 * pitch, 1.0, 0.005), (2900 * pitch, 0.5, 0.003)])
        add_at(out, tick_level * tick, start)
    return out


def pounce_thump():
    """Fluffy belly-and-paws landing."""
    return _thump(np.random.default_rng(303), length=0.34, f_start=230, f_end=92,
                  decay=0.075, fluff_level=0.26, tick_level=0.10)


def pounce_thump_miss():
    """Lighter, higher, shorter landing: paws only, more claw."""
    return _thump(np.random.default_rng(304), length=0.20, f_start=310, f_end=150,
                  decay=0.038, fluff_level=0.20, tick_level=0.20)


def pointer_click():
    """Laser-pointer button: a press, then a lighter and higher release."""
    LENGTH = 0.13
    # (start_s, level, pitch multiplier)
    STROKES = [(0.004, 1.0, 1.0), (0.068, 0.55, 1.28)]
    rng = np.random.default_rng(404)
    out = np.zeros(int(round(LENGTH * SR)))
    t = seconds(0.05)
    for start, level, pitch in STROKES:
        snap = ring(t, [(1250 * pitch, 0.8, 0.0055), (2350 * pitch, 0.7, 0.0040),
                        (3900 * pitch, 0.4, 0.0022)], attack=0.0003)
        case = ring(t, [(310 * pitch, 0.5, 0.010)], attack=0.0015)
        grit = 0.22 * band_noise(rng, len(t), 1800, 7000) * np.exp(-t / 0.0014)
        grit *= np.clip(t / 0.0003, 0, 1)
        add_at(out, level * (snap + case + grit), start)
    return out


def _breath(rng, t, env, f0, throat, mouth, voiced):
    """Dog breath: noise and a little voice through two moving formants."""
    air = band_noise(rng, len(t), 250, 6500)
    source = air + voiced * voice(f0, 1.3)
    shaped = (formant(source, throat, 2.2) + 0.75 * formant(source, mouth, 2.6)
              + 0.10 * air)
    return shaped * env


def ozzie_huff():
    """Playful "h-HUFF!": a quick pickup puff, then a bigger rising one."""
    LENGTH = 0.34
    t = seconds(LENGTH)
    env = curve(t, [(0, 0), (0.018, 0.5), (0.065, 0.10), (0.095, 0.08),
                    (0.118, 1), (0.17, 0.6), (LENGTH, 0)])
    f0 = curve(t, [(0, 210), (0.09, 230), (0.15, 330), (LENGTH, 250)])
    throat = curve(t, [(0, 520), (0.09, 560), (0.15, 900), (LENGTH, 620)])
    mouth = curve(t, [(0, 1450), (0.09, 1500), (0.15, 2150), (LENGTH, 1500)])
    return _breath(np.random.default_rng(505), t, env, f0, throat, mouth, voiced=1.1)


def result_timeout_huff():
    """One soft, deflating "hhuuuff": pitch and brightness both sink."""
    LENGTH = 0.70
    t = seconds(LENGTH)
    env = curve(t, [(0, 0), (0.06, 1), (0.20, 0.62), (0.45, 0.24), (LENGTH, 0)])
    f0 = curve(t, [(0, 270), (0.08, 285), (0.50, 150), (LENGTH, 135)])
    throat = curve(t, [(0, 780), (0.10, 760), (0.50, 400), (LENGTH, 360)])
    mouth = curve(t, [(0, 1750), (0.10, 1650), (0.50, 950), (LENGTH, 850)])
    return _breath(np.random.default_rng(606), t, env, f0, throat, mouth, voiced=0.65)


def _bark(rng, length, pitch):
    """One small-dog "arf": pitch arches up, mouth opens and snaps shut."""
    t = seconds(length)
    x = t / length
    f0 = pitch * curve(x, [(0, 0.62), (0.28, 1.0), (0.55, 0.92), (1, 0.50)])
    source = voice(f0, 1.0) + 0.30 * band_noise(rng, len(t), 500, 6000)
    jaw = curve(x, [(0, 650), (0.30, 1350), (0.60, 1200), (1, 550)])
    mouth = curve(x, [(0, 1700), (0.30, 2700), (0.60, 2400), (1, 1300)])
    shaped = (formant(source, jaw, 2.2) + 0.6 * formant(source, mouth, 3.0)
              + 0.15 * source)
    # Gentle saturation gives the bark its rasp. The envelope comes after it so
    # the attack stays snappy: a bark that holds its level sounds like a horn.
    rasp = np.tanh(1.6 * shaped / np.max(np.abs(shaped)))
    return rasp * curve(x, [(0, 0), (0.10, 1), (0.42, 0.55), (0.75, 0.12), (1, 0)])


def result_win_bark():
    """Two happy yaps, the second higher and longer: "arf-ARF!"."""
    LENGTH = 0.62
    rng = np.random.default_rng(707)
    out = np.zeros(int(round(LENGTH * SR)))
    add_at(out, 0.78 * _bark(rng, 0.17, 620), 0.004)
    add_at(out, 1.00 * _bark(rng, 0.24, 760), 0.255)
    # A faint small-room echo so the bark does not stop dead.
    dry = out.copy()
    add_at(out, 0.10 * dry, 0.047)
    add_at(out, 0.06 * dry, 0.083)
    return out


# --- Output specification --------------------------------------------------

# name: (function, peak dBFS, max length s, loops)
CUES = {
    "claw_taps_loop": (claw_taps_loop, -16.0, 1.0, True),
    "paw_scuff": (paw_scuff, -6.0, 0.8, False),
    "pounce_thump": (pounce_thump, -6.0, 0.8, False),
    "pounce_thump_miss": (pounce_thump_miss, -10.0, 0.8, False),
    "pointer_click": (pointer_click, -6.0, 0.8, False),
    "ozzie_huff": (ozzie_huff, -6.0, 0.8, False),
    "result_win_bark": (result_win_bark, -6.0, 1.0, False),
    "result_timeout_huff": (result_timeout_huff, -6.0, 0.8, False),
}
FADE_IN = 0.002
FADE_OUT = 0.012


def finish(samples, peak_db, loops):
    """Remove rumble, fade one-shots to silence, set the peak, convert to 16-bit."""
    # The FFT filter is circular, so it keeps the loop seamless.
    spectrum = np.fft.rfft(samples)
    freqs = np.fft.rfftfreq(len(samples), 1 / SR)
    out = np.fft.irfft(spectrum * np.clip((freqs - 20) / 30, 0, 1), len(samples))
    if not loops:
        n_in, n_out = int(FADE_IN * SR), int(FADE_OUT * SR)
        out[:n_in] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(n_in) / n_in)
        out[-n_out:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(1, n_out + 1) / n_out)
    out *= 10 ** (peak_db / 20) / np.max(np.abs(out))
    return np.round(out * 32767).astype("<i2")


def write_wav(path, pcm):
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(pcm.tobytes())


def db(value):
    return 20 * np.log10(max(value, 1e-9))


def unusable(path, reason):
    """Print a row for a file that cannot be measured and return its problem."""
    print(f"{path.name:<26}{reason}")
    return [reason]


def check(path, peak_db, max_length, loops):
    """Print one measurement row and return a list of spec problems."""
    try:
        if not path.exists():
            return unusable(path, "missing")
        if not path.is_file():
            return unusable(path, "not a file")
        with wave.open(str(path), "rb") as f:
            fmt = (f.getnchannels(), f.getsampwidth(), f.getframerate())
            frames = f.getnframes()
            data = f.readframes(frames)
    except EOFError:
        return unusable(path, "unreadable (file is empty or cut short)")
    except OSError as error:
        return unusable(path, f"unreadable ({error.strerror or error})")
    except wave.Error as error:
        return unusable(path, f"unreadable ({error})")
    if frames == 0:
        return unusable(path, "empty (0 audio frames)")
    if len(data) != frames * fmt[0] * fmt[1]:
        return unusable(path, "truncated audio data")
    if fmt != (1, 2, SR):
        # The measurements below only understand mono 16-bit samples at SR.
        return unusable(path, f"format {fmt}")
    x = np.frombuffer(data, "<i2") / 32768
    window = int(0.05 * SR)
    power = np.convolve(x ** 2, np.ones(window) / window, "valid")
    peak, loudest = db(np.max(np.abs(x))), db(np.sqrt(power.max()))
    length = len(x) / SR
    # For a loop the edge is the jump from last to first sample; for a one-shot
    # it is the louder of the two end samples.
    edge = abs(x[0] - x[-1]) if loops else max(abs(x[0]), abs(x[-1]))
    problems = []
    if abs(peak - peak_db) > 0.1:
        problems.append(f"peak should be {peak_db} dBFS")
    if length > max_length:
        problems.append(f"longer than {max_length} s")
    if edge > 0.001:
        problems.append("audible edge")
    print(f"{path.name:<26}{length:6.3f} s  peak {peak:6.1f} dBFS  "
          f"loudest 50 ms {loudest:6.1f} dB RMS  edge {edge:.5f}  "
          f"{'; '.join(problems) or 'ok'}")
    return problems


def main():
    parser = argparse.ArgumentParser(description="Generate the placeholder SFX.")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--check", action="store_true", help="measure only")
    args = parser.parse_args()
    if not args.check:
        args.out.mkdir(parents=True, exist_ok=True)
    failed = False
    for name, (make, peak_db, max_length, loops) in CUES.items():
        path = args.out / f"{name}.wav"
        if not args.check:
            write_wav(path, finish(make(), peak_db, loops))
        failed |= bool(check(path, peak_db, max_length, loops))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
