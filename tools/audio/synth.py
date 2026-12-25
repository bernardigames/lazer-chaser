"""Shared instruments and DSP for the Lazer Chaser audio pack (numpy only).

Everything is synthesized. No samples, soundfonts or third-party audio.
"""

import numpy as np

SR = 48_000


def samples(seconds):
    return int(round(seconds * SR))


def hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def db(value):
    return 10.0 ** (value / 20.0)


# ---------------------------------------------------------------- utilities


def curve(n, *points):
    """Smooth curve through (position 0..1, value) points, cosine eased."""
    pos, val = np.array(points, dtype=float).T
    x = np.linspace(0.0, 1.0, n)
    i = np.clip(np.searchsorted(pos, x, side="right") - 1, 0, len(pos) - 2)
    u = np.clip((x - pos[i]) / (pos[i + 1] - pos[i]), 0, 1)
    u = 0.5 - 0.5 * np.cos(np.pi * u)
    return val[i] + (val[i + 1] - val[i]) * u


def edges(x, attack=0.001, release=0.008):
    """Raised-cosine edges so every one-shot starts and ends on silence."""
    x = x.copy()
    a, r = max(2, samples(attack)), max(2, samples(release))
    x[:a] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, a))
    x[-r:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, r))
    return x


def band(f, low, high, slope=2):
    """Gentle band-pass magnitude. Zero at DC."""
    f = np.maximum(f, 1e-6)
    return 1.0 / np.sqrt((1 + (low / f) ** (2 * slope)) * (1 + (f / high) ** (2 * slope)))


def peaks(f, formants, floor=0.0):
    g = np.full(np.shape(f), floor, dtype=float)
    for centre, width, gain in formants:
        g = g + gain * np.exp(-0.5 * ((f - centre) / width) ** 2)
    return g


def noise(n, rng, low, high, slope=2):
    """Static band-limited noise at unit RMS. Periodic over n samples."""
    spec = np.fft.rfft(rng.standard_normal(n))
    out = np.fft.irfft(spec * band(np.fft.rfftfreq(n, 1 / SR), low, high, slope), n)
    return out / (np.sqrt(np.mean(out**2)) + 1e-12)


def moving_noise(n, rng, gain, size=1024):
    """Noise through a filter that changes over time. gain(freqs, position)."""
    hop = size // 4
    win = np.hanning(size + 1)[:-1]
    out = np.zeros(n + 2 * size)
    freqs = np.fft.rfftfreq(size, 1 / SR)
    for start in range(0, n + size, hop):
        pos = np.clip((start - size / 2) / n, 0, 1)
        spec = np.fft.rfft(rng.standard_normal(size) * win) * gain(freqs, pos)
        out[start : start + size] += np.fft.irfft(spec, size) * win
    out = out[size : size + n]
    return out / (np.max(np.abs(out)) + 1e-12)


def place(bus, sound, at, gain=1.0, wrap=False):
    """Add sound to bus. With wrap, tails run on into the start of the loop."""
    n = len(bus)
    if wrap:
        np.add.at(bus, (np.arange(len(sound)) + at) % n, sound * gain)
        return
    if at < 0:
        sound, at = sound[-at:], 0
    end = min(n, at + len(sound))
    if end > at:
        bus[at:end] += sound[: end - at] * gain


def pan(x, position):
    """Constant-power pan, -1 left to +1 right."""
    a = (position + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=1)


def room(send, rng, wrap, seconds=1.1, tau=0.24, predelay=0.014):
    """Small warm living-room reverb. Circular when wrap is set."""
    m = samples(seconds)
    t = np.arange(m) / SR
    n = len(send) if wrap else len(send) + m
    out = np.zeros((n, 2))
    for ch in range(2):
        ir = noise(m, rng, 220, 4200, 1) * np.exp(-t / tau)
        ir += 0.6 * noise(m, rng, 220, 1800, 1) * np.exp(-t / (tau * 1.6))
        ir = np.concatenate([np.zeros(samples(predelay + 0.003 * ch)), edges(ir, 0.004, 0.2)])
        ir /= np.sqrt(np.sum(ir**2))
        out[:, ch] = np.fft.irfft(np.fft.rfft(send[:, ch], n) * np.fft.rfft(ir, n), n)
    return out[: len(send)]


def soft_limit(x, knee=0.5, ceiling=0.7):
    """Memoryless knee: transparent below the knee, so it cannot break a loop."""
    a = np.abs(x)
    over = knee + (ceiling - knee) * np.tanh((a - knee) / (ceiling - knee))
    return np.where(a > knee, np.sign(x) * over, x)


# ----------------------------------------------------------------- loudness


def k_weight(x):
    """ITU-R BS.1770 K-weighting applied by magnitude."""
    z = np.exp(-2j * np.pi * np.fft.rfftfreq(len(x), 1 / SR) / SR)
    shelf = (1.53512485958697 - 2.69169618940638 * z + 1.19839281085285 * z**2) / (
        1 - 1.69065929318241 * z + 0.73248077421585 * z**2)
    high = (1 - 2 * z + z**2) / (1 - 1.99004745483398 * z + 0.99007225036621 * z**2)
    gain = np.abs(shelf * high)
    return np.fft.irfft(np.fft.rfft(x, axis=0) * (gain if x.ndim == 1 else gain[:, None]), len(x), axis=0)


def momentary(x):
    """Loudest 400 ms window in LUFS (short sounds are padded with silence)."""
    pad = samples(0.4)
    y = x if x.ndim == 2 else x[:, None]
    y = np.concatenate([np.zeros((pad, y.shape[1])), y, np.zeros((pad, y.shape[1]))])
    power = np.sum(k_weight(y) ** 2, axis=1)
    c = np.concatenate([[0], np.cumsum(power)])
    return -0.691 + 10 * np.log10(np.max(c[pad:] - c[:-pad]) / pad + 1e-12)


def loudness(x):
    """Ungated programme loudness in LUFS. Suits steady loops."""
    y = x if x.ndim == 2 else x[:, None]
    return -0.691 + 10 * np.log10(np.mean(np.sum(k_weight(y) ** 2, axis=1)) + 1e-12)


# -------------------------------------------------------------- instruments


def pluck(midi, dur, rng, tau=0.5, bright=2200, position=0.22, body=(), knock=0.05):
    """Plucked string: decaying partials, pluck-point comb, wooden body."""
    f = hz(midi)
    n = samples(dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k in range(1, min(36, int(9000 / f)) + 1):
        fk = f * k * np.sqrt(1 + 0.00006 * k * k)
        amp = np.sin(np.pi * k * position) / k * np.exp(-fk / bright)
        amp *= 1 + peaks(np.array(fk), body)
        life = tau / (1 + 0.75 * (fk / 1000) ** 1.1)
        # Two slightly detuned polarizations give the slow bloom of a real string.
        out += amp * (0.7 * np.exp(-t / life) * np.sin(2 * np.pi * fk * t)
                      + 0.3 * np.exp(-t / (life * 1.8)) * np.sin(2 * np.pi * fk * 1.0006 * t))
    out /= np.max(np.abs(out)) + 1e-12
    out += knock * noise(n, rng, 250, 2600, 1) * np.exp(-t / 0.006)
    return edges(out, 0.0012, min(0.06, dur / 3))


def guitar(midi, dur, rng, vel=1.0):
    return vel * pluck(midi, dur, rng, 0.75, 1500 + 900 * vel, 0.19,
                       ((210, 60, 0.5), (420, 120, 0.35)), 0.035)


def ukulele(midi, dur, rng, vel=1.0):
    return vel * pluck(midi, dur, rng, 0.33, 1700 + 1300 * vel, 0.27,
                       ((380, 90, 0.6), (760, 180, 0.35)), 0.05)


def pizzicato(midi, dur, rng, vel=1.0):
    return vel * pluck(midi, dur, rng, 0.21, 1500 + 1100 * vel, 0.14,
                       ((290, 80, 0.6), (520, 140, 0.4), (1100, 260, 0.3)), 0.07)


def bass(midi, dur, rng, vel=1.0):
    x = pluck(midi, dur, rng, 0.6, 620, 0.32, ((110, 40, 0.3),), 0.03)
    # Damp the string as the finger lifts.
    return vel * x * curve(len(x), (0, 1), (0.72, 0.85), (1, 0))


def bar(midi, dur, rng, tau=0.34, ratios=(1, 3.93, 9.24), gains=(1, 0.22, 0.07), click=0.05):
    """Tuned bar: marimba by default, glockenspiel or kalimba with other ratios."""
    f = hz(midi)
    n = samples(dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for r, g in zip(ratios, gains):
        if f * r < 14000:
            out += g * np.exp(-t / (tau / r**0.85)) * np.sin(2 * np.pi * f * r * t)
    out += click * noise(n, rng, 500, 3500, 1) * np.exp(-t / 0.003)
    return edges(out, 0.0015, min(0.05, dur / 3))


def marimba(midi, dur, rng, vel=1.0):
    return vel * bar(midi, dur, rng, gains=(1, 0.10 + 0.16 * vel, 0.06 * vel))


def glock(midi, dur, rng, vel=1.0):
    return vel * bar(midi, dur, rng, 0.75, (1, 2.76, 5.4), (1, 0.16, 0.05), 0.015)


def flute(midi, dur, rng, vel=1.0):
    """Soft wooden flute / ocarina with breath and late vibrato."""
    n = samples(dur + 0.09)
    t = np.arange(n) / SR
    vib = np.clip((t - 0.20) / 0.25, 0, 1) * 0.0045 * np.sin(2 * np.pi * 5.1 * t)
    f = hz(midi) * (1 + vib - 0.018 * np.exp(-t / 0.022))
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = np.minimum(1, t / 0.035) ** 0.8 * np.clip((dur + 0.09 - t) / 0.10, 0, 1) ** 1.4
    env *= 0.86 + 0.14 * np.exp(-t / 0.15)
    tone = np.sin(ph) + 0.20 * env * np.sin(2 * ph + 0.4) + 0.09 * env * np.sin(3 * ph + 1.1)
    air = noise(n, rng, hz(midi) * 0.9, 4200, 1) * (0.022 + 0.07 * np.exp(-t / 0.025))
    return edges(vel * env * (tone + air), 0.003, 0.02)


def shaker(dur, rng, vel=1.0, swell=0.25):
    n = samples(dur)
    env = curve(n, (0, 0), (swell, 1), (0.55, 0.28), (1, 0))
    return edges(vel * 0.3 * env * noise(n, rng, 3800, 9500, 2))


def drum(f0, dur, rng, vel=1.0, drop=0.35, tau=0.09, slap=0.12, tone=1800):
    """Hand drum: pitched skin with a quick drop and a finger-pad slap."""
    n = samples(dur)
    t = np.arange(n) / SR
    ph = 2 * np.pi * np.cumsum(f0 * (1 + drop * np.exp(-t / 0.018))) / SR
    x = np.exp(-t / tau) * np.sin(ph) + 0.28 * np.exp(-t / (tau * 0.45)) * np.sin(1.59 * ph)
    x += slap * noise(n, rng, 300, tone, 1) * np.exp(-t / 0.011)
    return edges(vel * x, 0.001, min(0.03, dur / 3))


def clap(rng, vel=1.0):
    n = samples(0.16)
    t = np.arange(n) / SR
    env = sum(g * np.where(t >= d, np.exp(-np.maximum(t - d, 0) / tau), 0)
              for d, tau, g in ((0, 0.004, 0.6), (0.011, 0.004, 0.7), (0.021, 0.032, 1)))
    return edges(vel * 0.3 * env * noise(n, rng, 750, 3600, 2))


def tambourine(rng, vel=1.0, dur=0.2):
    n = samples(dur)
    t = np.arange(n) / SR
    jingles = sum(np.sin(2 * np.pi * f * t + p) for f, p in
                  zip(rng.uniform(4800, 9200, 9), rng.uniform(0, 6.28, 9))) / 9
    env = (0.6 * np.exp(-t / 0.018) + 0.4 * np.exp(-t / 0.06))
    return edges(vel * env * (0.35 * jingles + 0.12 * noise(n, rng, 4500, 10000, 2)), 0.002)


def modes(dur, partials, attack=0.0006):
    """Struck object from (frequency, decay seconds, gain) modes."""
    t = np.arange(samples(dur)) / SR
    return edges(sum(g * np.exp(-t / tau) * np.sin(2 * np.pi * f * t) for f, tau, g in partials), attack)


def throat(f0, formants, env, rng, tilt=0.9, breath=0.12, rough=0.01, growl=0.0):
    """Animal voice: harmonics shaped by moving formants plus matching breath.

    f0 and env are per-sample arrays. formants(position) returns peak tuples.
    """
    n = len(f0)
    pos = np.linspace(0, 1, n)
    f = f0 * (1 + rough * noise(n, rng, 15, 90, 1))
    ph = 2 * np.pi * np.cumsum(f) / SR
    grid = np.linspace(0, 1, 24)
    tracks = np.array([formants(p) for p in grid])  # grid x formant x 3
    moving = [[np.interp(pos, grid, tracks[:, i, j]) for j in range(3)] for i in range(tracks.shape[1])]
    out = np.zeros(n)
    for k in range(1, int(11000 / np.min(f0)) + 1):
        fk = f * k
        amp = k**-tilt * peaks(fk, moving, 0.04) * np.clip((11000 - fk) / 3000, 0, 1)
        out += amp * np.sin(k * ph + 0.7 * k * k)
    if growl:
        out *= 1 - growl * (0.5 + 0.5 * np.sin(ph * 0.5))
    out /= np.max(np.abs(out)) + 1e-12
    out += breath * moving_noise(n, rng, lambda fr, p: peaks(fr, formants(p), 0.03) * band(fr, 300, 9000), 512)
    return edges(out * env, 0.002, 0.01)
