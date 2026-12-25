#!/usr/bin/env python3
"""Build the 3D Lazer Chaser music and effects.

    python3 tools/audio/build_audio_pack.py            # everything
    python3 tools/audio/build_audio_pack.py paw almost # names containing a word

Needs Python 3.9+, numpy, and ffmpeg with libvorbis for the music.
Output is deterministic for a given numpy and ffmpeg version.
"""

import os
import subprocess
import sys
import wave
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

import music
import sfx
import synth as s

OUT = Path(__file__).resolve().parents[2] / "assets" / "audio"
PEAK_CEILING = s.db(-3.0)
MUSIC_LUFS = -20.0

# name: (render, target loudest-400 ms LUFS, loops, trigger)
CUES = {}


def cue(name, render, lufs, trigger, loop=False):
    CUES[name] = (render, lufs, loop, trigger)


for i in range(3):
    cue(f"paw_tile_{i+1:02}", lambda i=i: sfx.paw_tile(i), -31, "Paw contact on tile, alternate the three")
for i in range(3):
    cue(f"paw_rug_{i+1:02}", lambda i=i: sfx.paw_rug(i), -33, "Paw contact on the rug, alternate the three")
for i in range(3):
    cue(f"paw_upholstery_{i+1:02}", lambda i=i: sfx.paw_upholstery(i), -34, "Paw contact on couch, pillow, blanket or ottoman")
cue("jump_spring", sfx.jump_spring, -25, "Jump or vault takeoff, blanket rebound")
cue("ozzie_yip_01", lambda: sfx.ozzie_yip(0), -23, "About 1 in 4 jumps, layered on `jump_spring`")
cue("ozzie_yip_02", lambda: sfx.ozzie_yip(1), -23, "Alternate yip")
cue("land_cushion", sfx.land_cushion, -24, "Landing on upholstery or blanket, recap belly-flop")
cue("land_tile", sfx.land_tile, -26, "Landing on tile or a wooden top")
cue("duck_whoosh", sfx.duck_whoosh, -27, "Entering any low tunnel, manual or automatic")
cue("turn_squeak_01", lambda: sfx.turn_squeak(0), -28, "Qualifying tight turn")
cue("turn_squeak_02", lambda: sfx.turn_squeak(1), -28, "Alternate tight turn")
cue("laser_hum_loop", sfx.laser_hum_loop, -36, "Always on at the laser tip while it is visible", True)
cue("laser_tease_clicks", sfx.laser_tease_clicks, -22, "Tease starts. Highest-priority effect")
cue("laser_escape_zip", sfx.laser_escape_zip, -26, "Dot flicks away after a pounce or tease timeout")
cue("pounce_puff", sfx.pounce_puff, -24, "Accepted pounce input")
cue("almost_chime", sfx.almost_chime, -19, "Successful tease pounce (ALMOST!)")
for i in range(5):
    cue(f"chain_tick_{i+1:02}", lambda i=i: sfx.chain_tick(i), -24,
        ("Trick at combo ×1", "Trick at combo ×2", "Trick at combo ×3", "Trick at combo ×4", "Trick at combo ×5")[i])
cue("biscuit_crunch", sfx.biscuit_crunch, -21, "Golden biscuit pickup")
cue("zoomies_flourish", sfx.zoomies_flourish, -18, "Zoomies burst begins, once")
cue("prop_bonk_01", lambda: sfx.prop_bonk(0), -26, "Pillow or furniture bump")
cue("prop_bonk_02", lambda: sfx.prop_bonk(1), -26, "Alternate bump")
cue("shoe_clack_01", lambda: sfx.shoe_clack(0), -27, "Croc struck or landing")
cue("shoe_clack_02", lambda: sfx.shoe_clack(1), -27, "Alternate clack")
cue("toy_squeak_01", lambda: sfx.toy_squeak(0), -26, "Bone toy struck")
cue("toy_squeak_02", lambda: sfx.toy_squeak(1), -26, "Alternate toy squeak")
cue("ozzie_pant_loop", sfx.ozzie_pant_loop, -29, "Recap and title idle", True)
cue("ozzie_bark", sfx.ozzie_bark, -19, "Recap, once, on the final chord of `music_finish_cadence`")

MUSIC = {
    "music_chase_base_loop": (True, "Starts at the title or run start, runs continuously"),
    "music_chase_zoomies_loop": (True, "Runs in phase with the base at silence, faded up for Zoomies"),
    "music_finish_cadence": (False, "Replaces both loops at Time!"),
}


def pcm16(x):
    # Fixed-seed triangular dither keeps quiet tails smooth.
    r = np.random.default_rng(16)
    dither = (r.random(x.shape) - r.random(x.shape)) / 32768 * 0.5
    return np.clip(np.round((x + dither) * 32767), -32768, 32767).astype("<i2")


def finish_effect(x, target, loop):
    if loop:
        x = x - np.mean(x)
    else:
        # Sub-sonic trim, then restore the silent edges.
        n = len(x)
        f = np.fft.rfftfreq(n * 2, 1 / s.SR)
        x = np.fft.irfft(np.fft.rfft(x, n * 2) * s.band(f, 45, 16000, 2), n * 2)[:n]
        x = s.edges(x, 0.0008, 0.006)
        x -= np.mean(x) * np.hanning(n) / np.mean(np.hanning(n))
    x = x * s.db(target - s.momentary(np.tile(x, 2) if loop else x))
    return x * min(1.0, PEAK_CEILING / np.max(np.abs(x)))


def write_wav(path, x):
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(s.SR)
        w.writeframes(pcm16(x).tobytes())


def write_ogg(path, x):
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(s.SR), "-ac", "2", "-i", "-",
         "-c:a", "libvorbis", "-q:a", "7", "-fflags", "+bitexact", "-flags:a", "+bitexact",
         "-map_metadata", "-1", str(path)],
        input=x.astype("<f4").tobytes(), check=True)


MUSIC_PARTS = {"music_chase_base_loop": music.base, "music_chase_zoomies_loop": music.zoomies,
               "music_finish_cadence": music.finish}


def render_music(name):
    return MUSIC_PARTS[name]()


def build_effect(name):
    render, target, loop, _ = CUES[name]
    write_wav(OUT / f"{name}.wav", finish_effect(render(), target, loop))
    return f"{name}.wav"


def main():
    words = sys.argv[1:]
    wanted = lambda name: not words or any(w in name for w in words)
    # Cues are independent and separately seeded, so parallel order cannot change them.
    with ProcessPoolExecutor(min(8, os.cpu_count() or 1)) as pool:
        tracks = pool.map(render_music, MUSIC) if any(wanted(n) for n in MUSIC) else None
        for done in pool.map(build_effect, [n for n in CUES if wanted(n)]):
            print(done)
        if tracks:
            tracks = dict(zip(MUSIC, tracks))
            # One gain for all three keeps the written balance between them.
            gain = s.db(MUSIC_LUFS - s.loudness(tracks["music_chase_base_loop"]))
            for name, x in tracks.items():
                x = x - np.mean(x, axis=0) if MUSIC[name][0] else x
                write_ogg(OUT / f"{name}.ogg", s.soft_limit(x * gain))
                print(f"{name}.ogg")


if __name__ == "__main__":
    main()
