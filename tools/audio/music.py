"""Original chase tune: F major, 112 BPM, 4/4, 16 bars, light swing."""

import numpy as np

import synth as s
from synth import SR

BPM = 112
BEATS = 64
BEAT = 60 / BPM
LOOP_FRAMES = round(BEATS * BEAT * SR)  # 1,645,714
SWING = 0.56

CHORDS = {
    # name: strum voicing, bass root, bass alternate
    "F": ((57, 60, 65, 69), 41, 36), "Dm7": ((57, 60, 62, 65), 38, 45),
    "Bb": ((58, 62, 65, 70), 46, 41), "C7": ((58, 60, 64, 67), 48, 43),
    "Am7": ((57, 60, 64, 67), 45, 40), "Gm7": ((58, 62, 65, 67), 43, 38),
    "F/A": ((57, 60, 65, 69), 45, 41),
}
# Two half-bar chords per bar.
FORM = ["F F", "Dm7 Dm7", "Bb Bb", "C7 C7", "F F", "Am7 Am7", "Bb Bb", "C7 C7",
        "Bb Bb", "F/A F/A", "Gm7 Gm7", "C7 C7", "F F", "Dm7 Dm7", "Gm7 C7", "F C7"]

# bar: [(beat, midi, length in beats)]
LEAD = {
    0: [(0, 65, 1), (.5, 69, 1), (1, 72, 1), (2, 74, 1), (2.5, 72, 1), (3.5, 69, 1)],
    1: [(0, 74, 1), (1, 69, 1), (1.5, 72, 1), (2.5, 69, 1), (3, 65, 1)],
    2: [(0, 70, 1), (.5, 74, 1), (1, 77, 1), (2, 74, 1)],
    3: [(0, 72, 1), (3, 67, 1), (3.5, 64, 1)],
    4: [(0, 65, 1), (.5, 69, 1), (1, 72, 1), (2, 74, 1), (2.5, 72, 1), (3.5, 69, 1)],
    5: [(0, 76, 1), (1, 72, 1), (1.5, 76, 1), (2.5, 72, 1), (3, 69, 1)],
    6: [(0, 74, 1), (.5, 72, 1), (1, 70, 1), (2, 74, 1)],
    7: [(0, 72, 1), (3, 72, 1), (3.5, 70, 1)],
    9: [(2.5, 69, 1), (3, 72, 1), (3.5, 77, 1)],
    11: [(2, 72, 1), (2.5, 74, 1), (3, 76, 1), (3.5, 79, 1)],
    12: [(0, 77, 1), (.5, 69, 1), (1, 72, 1), (2, 74, 1), (2.5, 72, 1), (3.5, 69, 1)],
    13: [(0, 74, 1), (1, 69, 1), (1.5, 72, 1), (2.5, 69, 1), (3, 65, 1)],
    14: [(0, 70, 1), (.5, 74, 1), (1, 77, 1), (2, 76, 1), (2.5, 74, 1), (3, 72, 1), (3.5, 70, 1)],
    15: [(0, 69, 1), (.5, 72, 1), (1, 65, 1)],
}
WIND = {
    2: [(3, 74, .45), (3.5, 76, .45)],
    3: [(0, 79, .9), (1, 76, .45), (1.5, 74, .45), (2, 72, .9)],
    6: [(2.5, 77, .45), (3, 79, .45), (3.5, 81, .45)],
    7: [(0, 82, .9), (1, 79, .45), (1.5, 76, .45), (2, 79, .8)],
    8: [(0, 74, 1.4), (1.5, 77, .45), (2, 82, .9), (3, 81, .8)],
    9: [(0, 81, .9), (1, 77, .45), (1.5, 72, 1.0)],
    10: [(0, 82, 1.4), (1.5, 79, .45), (2, 74, .9), (3, 77, .8)],
    11: [(0, 76, 1.4), (1.5, 79, .4)],
    15: [(2, 72, .45), (2.5, 76, .45), (3, 79, .45), (3.5, 82, .4)],
}


class Mix:
    """Stereo dry bus plus reverb send on the musical grid."""

    def __init__(self, frames, seed, wrap):
        self.dry, self.send = np.zeros((frames, 2)), np.zeros((frames, 2))
        self.wrap = wrap
        self.rng = np.random.default_rng(seed)

    def add(self, beat, sound, gain, position, wet=0.12, human=0.004):
        whole, frac = divmod(beat, 1)
        frac = frac * 2 * SWING if frac < 0.5 else SWING + (frac - 0.5) * 2 * (1 - SWING)
        late = 0.0 if human == 0 else abs(self.rng.normal(0, human))
        at = round(((whole + frac) * BEAT + min(late, 0.012)) * SR)
        stereo = s.pan(sound, position) * gain
        s.place(self.dry, stereo, at, 1.0, self.wrap)
        s.place(self.send, stereo, at, wet, self.wrap)

    def render(self):
        return self.dry + s.room(self.send, self.rng, self.wrap)


def strum(mix, beat, notes, vel, gain, down=True):
    order = notes if down else notes[::-1]
    for i, note in enumerate(order):
        mix.add(beat, np.concatenate([np.zeros(i * s.samples(0.009)),
                s.ukulele(note, 0.55, mix.rng, vel * mix.rng.uniform(.85, 1))]), gain, -0.38, 0.14, 0.002)


def base():
    mix = Mix(LOOP_FRAMES, 89, True)
    r = mix.rng
    for b, names in enumerate(FORM):
        first, second = (CHORDS[c] for c in names.split())
        t = b * 4
        bridge = 8 <= b < 12
        for half, (notes, root, alt) in ((0, first), (2, second)):
            changed = half and first is not second
            strum(mix, t + half + 1, notes, 0.8, 0.105)
            strum(mix, t + half + 1.5, notes[1:], 0.5, 0.065, False)
            mix.add(t + half, s.bass(root if not half or changed else alt, 0.72, r), 0.36, 0, 0.03, 0.002)
            # Guitar picks between the strums; the bridge opens into a rolling figure.
            picks = ((0, 0), (.5, 2), (1, 1), (1.5, 3)) if bridge else ((0, 0), (.5, 2))
            for off, i in picks:
                mix.add(t + half + off, s.guitar(notes[i], 1.1, r, r.uniform(.6, .8)), 0.14, 0.36, 0.15)
        if b % 2:
            nxt = CHORDS[FORM[(b + 1) % 16].split()[0]][1]
            mix.add(t + 3.5, s.bass(nxt + (2 if nxt < 45 else -2), 0.3, r, 0.7), 0.30, 0, 0.03, 0.002)
        # Hand percussion stays under the paws: soft drum, finger tap, light shaker.
        for beat, f0, v in ((0, 92, 1), (1.5, 185, .4), (2, 92, .75), (2.5, 92, .45), (3, 185, .6)):
            mix.add(t + beat, s.drum(f0, 0.26, r, v), 0.17, 0.08 if f0 < 100 else 0.22, 0.10, 0.003)
        for i in range(8):
            v = (0.55, 1.0)[i % 2] * r.uniform(.8, 1)
            mix.add(t + i / 2, s.shaker(0.10, r, v), 0.075, 0.5, 0.05, 0.003)
    for b, notes in LEAD.items():
        for beat, note, _ in notes:
            v = r.uniform(.78, .95) + (0.05 if beat % 1 == 0 else 0)
            mix.add(b * 4 + beat, s.pizzicato(note, 0.7, r, v), 0.36, -0.10, 0.20)
            if b in (4, 5, 6, 12, 13, 14):  # marimba warms the repeats
                mix.add(b * 4 + beat, s.marimba(note, 0.8, r, v * .8), 0.17, 0.18, 0.18)
    for b, notes in WIND.items():
        for beat, note, length in notes:
            mix.add(b * 4 + beat, s.flute(note, length * BEAT, r, r.uniform(.85, 1)), 0.135, 0.24, 0.32)
    return mix.render()


def zoomies():
    """Percussion lift. Shares the grid and frame count with base()."""
    mix = Mix(LOOP_FRAMES, 90, True)
    r = mix.rng
    for b, names in enumerate(FORM):
        t = b * 4
        for i in range(16):
            v = (0.8, 0.35, 0.6, 0.4)[i % 4] * r.uniform(.85, 1)
            mix.add(t + i / 4, s.shaker(0.075, r, v), 0.13, -0.5, 0.05, 0.002)
        for beat in (1, 3):
            mix.add(t + beat, s.clap(r), 0.36, -0.12, 0.22, 0.002)
        for i in range(8):
            mix.add(t + i / 2, s.tambourine(r, (0.4, 0.9)[i % 2]), 0.13, 0.55, 0.10, 0.002)
        conga = ((0, 196, .9), (.75, 262, .6), (1.5, 262, .9), (2, 196, .7), (2.75, 262, .55),
                 (3, 330, .6), (3.5, 262, .9))
        for beat, f0, v in conga:
            mix.add(t + beat, s.drum(f0, 0.24, r, v, .12, .075, .16, 2400), 0.17, 0.32, 0.12, 0.002)
        if b % 4 == 3:  # little tumble into the next phrase
            for i, f0 in enumerate((330, 330, 262, 262, 196, 196)):
                mix.add(t + 2.5 + i / 4, s.drum(f0, 0.2, r, .6 + i * .06, .12, .07, .16, 2400), 0.16, 0.3 - i * .12, 0.14, 0)
        for half, chord in zip((0, 2), names.split()):  # bouncing tuned blocks
            notes = CHORDS[chord][0]
            for off, i in ((0, 1), (.5, 3), (.75, 2), (1.5, 3)):
                mix.add(t + half + off, s.marimba(notes[i] + 12, 0.35, r, .7), 0.115, -0.3, 0.12, 0.002)
    return mix.render() * s.db(3)


def finish():
    """Two-beat Gm7, two-beat C7, then home to F. F lands at beat 4 (2.143 s)."""
    mix = Mix(s.samples(5.2), 91, False)
    r = mix.rng
    for beat, name in ((0, "Gm7"), (2, "C7"), (4, "F")):
        notes, root, _ = CHORDS[name]
        strum(mix, beat, notes, .85, 0.13)
        if beat < 4:
            strum(mix, beat + 1, notes, .7, 0.10)
        mix.add(beat, s.bass(root, 2.0 if beat == 4 else .9, r), 0.38, 0, 0.04, 0)
        mix.add(beat, s.drum(92, 0.3, r), 0.17, 0.05, 0.1, 0)
    for beat, note in ((0, 70), (.5, 74), (1, 77), (2, 76), (2.5, 79), (3, 76), (3.5, 72), (4, 77)):
        mix.add(beat, s.pizzicato(note, .8, r, .9), 0.36, -0.1, 0.2)
        mix.add(beat, s.marimba(note, .9, r, .8), 0.18, 0.18, 0.2)
    for beat, note, length in ((2, 70, 1.9), (4, 69, 2.6)):
        mix.add(beat, s.flute(note + 12, length * BEAT, r), 0.10, 0.24, 0.35)
    for i, note in enumerate((53, 60, 65, 69, 72, 77)):  # final rolled chord
        mix.add(4, np.concatenate([np.zeros(i * s.samples(.035)), s.guitar(note, 2.4, r, .7)]), 0.15, .3, .22, 0)
    mix.add(5, s.glock(89, 1.6, r, .8), 0.06, 0.4, 0.4, 0)
    out = mix.render()
    # Fade out, then leave true silence so the codec has nothing to cut off.
    fade, rest = s.samples(1.0), s.samples(0.08)
    out[-fade - rest:-rest] *= s.curve(fade, (0, 1), (1, 0))[:, None]
    out[-rest:] = 0
    return out
