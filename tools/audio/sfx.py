"""Every mono effect in the pack. One function per cue, no arguments.

Rewards are tuned to F major pentatonic so they always sit inside the music.
"""

import numpy as np

import synth as s
from synth import SR


def _t(dur):
    return np.arange(s.samples(dur)) / SR


# ---- paws


def paw_tile(i):
    """Dry claw-and-pad tap: a soft pad under one small ticking nail."""
    r = np.random.default_rng(100 + i)
    t = _t(0.075)
    f = (1750, 1980, 1610)[i]
    x = s.modes(0.075, ((f, .006, .42), (f * 1.62, .0035, .2), (f * 0.47, .009, .35), (235 + 14 * i, .013, .7)))
    return s.edges(x + 0.12 * s.noise(len(t), r, 700, 4200, 1) * np.exp(-t / .0045))


def paw_rug(i):
    r = np.random.default_rng(110 + i)
    t = _t(0.095)
    x = s.modes(0.095, ((172 + 12 * i, .018, .9), (330 + 20 * i, .009, .3)), .003)
    return s.edges(x + 0.16 * s.noise(len(t), r, 250, 1500, 1) * np.exp(-t / .014), .003)


def paw_upholstery(i):
    r = np.random.default_rng(120 + i)
    t = _t(0.13)
    x = s.modes(0.13, ((118 + 9 * i, .028, 1), (240 + 14 * i, .014, .35)), .004)
    return s.edges(x + 0.13 * s.noise(len(t), r, 180, 800, 1) * np.exp(-t / .024), .005)


# ---- jumps and landings


def jump_spring():
    """Rounded door-stop boing: rising note whose wobble settles."""
    t = _t(0.32)
    f = 175 + 210 * (1 - np.exp(-t / .075)) + 42 * np.exp(-t / .10) * np.sin(2 * np.pi * 21 * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + .34 * np.sin(2 * ph) * np.exp(-t / .08) + .16 * np.sin(3.01 * ph) * np.exp(-t / .05)
    return s.edges(x * np.exp(-t / .095), .004, .05)


def _mouth(low, wide, second, open_at=.4):
    """Jaw opens then closes: formants rise and fall together."""
    def at(p):
        jaw = np.interp(p, (0, open_at, 1), (0, 1, .1))
        return ((low + (wide - low) * jaw, 230, 1.0), (second * (.75 + .25 * jaw), 330, .65 * (.4 + .6 * jaw)),
                (3500, 500, .22 * jaw), (450, 200, .35))
    return at


def ozzie_yip(i):
    r = np.random.default_rng(130 + i)
    n = s.samples((.15, .19)[i])
    f0 = s.curve(n, *(((0, 560), (.35, 1010), (.6, 960), (1, 640)), ((0, 520), (.25, 800), (.6, 1120), (1, 760)))[i])
    env = s.curve(n, (0, 0), (.12, .9), (.45, 1), (1, 0))
    return s.throat(f0, _mouth(750, 1250, 2500), env, r, 1.15, .10, .006)


def land_cushion():
    r = np.random.default_rng(140)
    t = _t(0.38)
    thump = s.drum(98, 0.38, r, 1, .55, .065, 0)
    puff = s.noise(len(t), r, 220, 1300, 1) * s.curve(len(t), (0, 0), (.06, 1), (.35, .3), (1, 0))
    return s.edges(thump + .16 * puff, .003, .06)


def land_tile():
    """Four quick pads, front pair then back pair, over a tiny body thud."""
    x = np.zeros(s.samples(0.26))
    s.place(x, s.drum(150, 0.13, np.random.default_rng(141), .7, .3, .03, .1), s.samples(.004))
    for i, (at, g) in enumerate(((0, .9), (.021, .7), (.078, .8), (.103, .55))):
        s.place(x, paw_tile(i % 3), s.samples(at), g)
    return s.edges(x)


# ---- under and around


def duck_whoosh():
    r = np.random.default_rng(150)
    n = s.samples(0.36)
    sweep = lambda p: np.interp(p, (0, .4, 1), (500, 1700, 420))
    air = s.moving_noise(n, r, lambda f, p: s.band(f, sweep(p) * .6, sweep(p) * 1.5, 2))
    cloth = s.moving_noise(n, r, lambda f, p: s.band(f, 2200, 5200, 2))
    flutter = .7 + .3 * np.sin(2 * np.pi * 27 * _t(0.36))
    return s.edges((air + .16 * cloth * flutter) * s.curve(n, (0, 0), (.20, 1), (.45, .8), (1, 0)), .006, .05)


def turn_squeak(i):
    """Rubbery pad squeak: quick chirp with a stick-slip flutter."""
    n = s.samples((.13, .16)[i])
    t = np.arange(n) / SR
    f = s.curve(n, *(((0, 640), (.4, 930), (1, 800)), ((0, 860), (.5, 690), (1, 980)))[i])
    f = f * (1 + .02 * np.sin(2 * np.pi * 58 * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + .38 * np.sin(2 * ph) + .16 * np.sin(3 * ph) + .06 * np.sin(4 * ph)
    x *= s.curve(n, (0, 0), (.2, 1), (.6, .7), (1, 0)) * (.8 + .2 * np.sin(2 * np.pi * 58 * t))
    return s.edges(x + .03 * s.noise(n, np.random.default_rng(160 + i), 900, 3500, 1) * s.curve(n, (0, 1), (1, 0)))


# ---- laser


def laser_hum_loop():
    """Two seconds. Every partial and wobble completes whole cycles."""
    t = _t(2.0)
    x = np.zeros(len(t))
    for f, g in ((174.5, .8), (175.5, .4), (349, .42), (350.5, .2), (523.5, .2), (698, .07), (1047, .03)):
        x += g * np.sin(2 * np.pi * f * t + f)
    return x * (1 + .10 * np.sin(2 * np.pi * 1.5 * t) + .05 * np.sin(2 * np.pi * 6 * t))


def laser_tease_clicks():
    x = np.zeros(s.samples(0.20))
    for at, f, g in ((0, 1568, .85), (.115, 2093, 1)):
        s.place(x, s.modes(.07, ((f, .011, .8), (f * 2.41, .005, .32), (f * .5, .008, .3))), s.samples(at), g)
    return s.edges(x)


def laser_escape_zip():
    n = s.samples(0.17)
    t = np.arange(n) / SR
    ph = 2 * np.pi * np.cumsum(720 * 2 ** (1.75 * (t / t[-1]) ** .8)) / SR
    x = np.sin(ph) + .16 * np.sin(2 * ph)
    return s.edges(x * s.curve(n, (0, 0), (.15, 1), (1, 0)), .003, .03)


# ---- pounce and rewards


def pounce_puff():
    """Playful 'hff' with a low push of effort beneath it."""
    r = np.random.default_rng(180)
    n = s.samples(0.21)
    air = s.moving_noise(n, r, lambda f, p: s.peaks(
        f, ((900 - 250 * p, 260, 1), (1900 - 400 * p, 380, .6), (3600, 900, .22))) * s.band(f, 300, 9000), 512)
    env = s.curve(n, (0, 0), (.12, 1), (.4, .5), (1, 0))
    f0 = s.curve(n, (0, 260), (.3, 330), (1, 210))
    voiced = s.throat(f0, _mouth(420, 620, 1500, .2), env, r, 1.4, .1)
    return s.edges(air * env + .30 * voiced, .003, .04)


def _sparkle(x, at, midi, gain, rng, dur=.7):
    s.place(x, s.glock(midi, dur, rng), s.samples(at), gain)
    s.place(x, s.marimba(midi - 12, dur, rng), s.samples(at), gain * .55)


def almost_chime():
    """Bright rising fourth, C to F, with a few quiet sparks between toes."""
    r = np.random.default_rng(190)
    x = np.zeros(s.samples(0.95))
    _sparkle(x, 0, 84, .75, r)
    _sparkle(x, .105, 89, 1, r, .84)
    for at, m in ((.19, 96), (.25, 93), (.31, 98), (.38, 101)):
        s.place(x, s.glock(m, .35, r), s.samples(at), .10)
    return s.edges(x, .001, .2)


def chain_tick(i):
    r = np.random.default_rng(200 + i)
    note = (77, 79, 81, 84, 86)[i]
    x = s.bar(note, .24, r, .085, (1, 2.0, 5.2), (1, .22, .07), .05)
    return s.edges(x, .001, .08)


def biscuit_crunch():
    """Two crumbly bites under three ascending ticks."""
    r = np.random.default_rng(210)
    x = np.zeros(s.samples(0.55))
    for bite, count in ((0, 16), (.15, 12)):
        for k in range(count):
            dur = r.uniform(.006, .016)
            n = s.samples(dur)
            f = r.uniform(900, 2900)
            grain = s.noise(n, r, f * .7, f * 1.4, 2) * np.exp(-np.arange(n) / SR / (dur / 3))
            s.place(x, s.edges(grain, .0006, .002), s.samples(bite + abs(r.normal(0, .028))), r.uniform(.08, .20))
        s.place(x, s.drum(210, .08, r, .35, .2, .02, .2), s.samples(bite))
    for i, note in enumerate((81, 84, 89)):
        s.place(x, s.bar(note, .28, r, .10, (1, 2, 5.2), (1, .2, .06), .03), s.samples(.05 + .085 * i), .42)
    return s.edges(x, .001, .1)


def zoomies_flourish():
    """Harp-like run up F pentatonic into a warm chord with a tambourine shimmer."""
    r = np.random.default_rng(220)
    x = np.zeros(s.samples(1.35))
    for i, m in enumerate((65, 67, 69, 72, 74, 77, 79, 81, 84)):
        s.place(x, s.pluck(m, .5, r, .3, 2600, .2, (), .03), s.samples(.034 * i), .50 + .015 * i)
    for m, g in ((65, .45), (72, .4), (77, .5), (81, .42), (84, .42)):
        s.place(x, s.marimba(m, .9, r), s.samples(.32), g)
        s.place(x, s.pluck(m, .95, r, .45, 2400, .2, (), .02), s.samples(.32), g * .7)
    s.place(x, s.glock(89, .95, r), s.samples(.32), .35)
    for i in range(7):
        s.place(x, s.tambourine(r, .9 - .1 * i), s.samples(.32 + .058 * i), .28)
    return s.edges(x, .001, .35)


# ---- clutter


def prop_bonk(i):
    r = np.random.default_rng(230 + i)
    t = _t(0.22)
    x = s.drum((205, 168)[i], 0.22, r, 1, .45, .042, .10, 900)
    return s.edges(x + .10 * s.noise(len(t), r, 200, 900, 1) * np.exp(-t / .03), .003, .04)


def shoe_clack(i):
    """Hollow foam clog: airy mid modes, heel then toe."""
    x = np.zeros(s.samples(0.20))
    f = (520, 455)[i]
    for at, k, g in ((0, 1, 1), ((.058, .072)[i], 1.17, .55)):
        s.place(x, s.modes(.12, ((f * k, .020, 1), (f * k * 1.83, .011, .5), (f * k * 3.1, .005, .24),
                                 (f * k * .52, .016, .4))), s.samples(at), g)
    return s.edges(x)


def toy_squeak(i):
    r = np.random.default_rng(250 + i)
    n = s.samples((.24, .20)[i])
    f0 = s.curve(n, *(((0, 780), (.3, 1290), (.5, 1210), (.62, 940), (1, 1120)), ((0, 1180), (.35, 1370), (1, 830)))[i])
    formants = lambda p: ((1250, 420, 1), (2700, 520, .42), (4300, 600, .10))
    env = s.curve(n, (0, 0), (.1, 1), (.48, .85), (.6, .5), (.72, .7), (1, 0))
    return s.throat(f0, formants, env, r, 1.1, .10, .004)


# ---- Ozzie at the finish


def ozzie_bark():
    """One proud small-dog 'ruff': growly lead-in, open vowel, quick close."""
    r = np.random.default_rng(260)
    n = s.samples(0.25)
    f0 = s.curve(n, (0, 300), (.22, 430), (.42, 610), (.62, 540), (1, 290))
    env = s.curve(n, (0, 0), (.10, .28), (.22, .40), (.34, 1), (.60, .75), (1, 0))
    bark = s.throat(f0, _mouth(520, 1080, 2150, .42), env, r, .85, .22, .014, .35)
    x = np.zeros(s.samples(0.36))
    s.place(x, bark, 0)
    t = _t(.16)  # breath leaves after the mouth closes
    s.place(x, s.edges(s.noise(len(t), r, 500, 1700, 1) * np.exp(-t / .035), .02), s.samples(.19), .035)
    return s.edges(x, .002, .05)


def ozzie_pant_loop():
    """Eight happy breaths in 2.4 s, wrapped so the last tail meets the first."""
    r = np.random.default_rng(270)
    x = np.zeros(s.samples(2.4))
    for i in range(8):
        at = .3 * i + r.uniform(0, .012)
        n = s.samples(.165)
        out = s.moving_noise(n, r, lambda f, p: s.peaks(
            f, ((820 - 120 * p, 210, 1), (1650 - 150 * p, 300, .6), (3100, 600, .14))) * s.band(f, 350, 8000), 512)
        s.place(x, s.edges(out * s.curve(n, (0, 0), (.25, 1), (1, 0)), .01, .02), s.samples(at), r.uniform(.85, 1), True)
        n = s.samples(.12)
        back = s.moving_noise(n, r, lambda f, p: s.peaks(
            f, ((1250 + 200 * p, 260, .8), (2500, 420, .6), (4200, 700, .12))) * s.band(f, 500, 8000), 512)
        s.place(x, s.edges(back * s.curve(n, (0, 0), (.6, 1), (1, 0)), .01, .02), s.samples(at + .165), r.uniform(.38, .48), True)
    return x
