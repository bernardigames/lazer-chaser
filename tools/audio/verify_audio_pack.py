#!/usr/bin/env python3
"""Measure the delivered files. Exits 1 if any check fails.

    python3 tools/audio/verify_audio_pack.py            # check and print
    python3 tools/audio/verify_audio_pack.py --readme   # also refresh the README table
"""

import json
import subprocess
import sys

import numpy as np

import build_audio_pack as pack
import music
import synth as s

README = pack.OUT / "README.md"
START, END = "<!-- manifest:start -->", "<!-- manifest:end -->"


def probe(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-show_streams", "-of", "json", str(path)],
                         capture_output=True, check=True).stdout
    return json.loads(out)["streams"][0]


def decode(path, channels):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").astype(float).reshape(-1, channels)


def seam(x):
    """Wrap step and wrap curvature against the file's own 99.9th percentile."""
    y = np.concatenate([x[-2400:], x[:2400]])
    d1, d2 = np.abs(np.diff(y, axis=0)), np.abs(np.diff(y, 2, axis=0))
    r1 = np.percentile(np.abs(np.diff(x, axis=0)), 99.9)
    r2 = np.percentile(np.abs(np.diff(x, 2, axis=0)), 99.9)
    return max(np.max(d1[2399]) / r1, np.max(d2[2398:2400]) / r2)


def main():
    rows, bad, decoded = [], [], {}
    cues = [(n + ".ogg", 2, loop, use) for n, (loop, use) in pack.MUSIC.items()]
    cues += [(n + ".wav", 1, loop, use) for n, (_, _, loop, use) in pack.CUES.items()]
    print(f"{'file':32}{'sec':>8}{'peak':>8}{'true pk':>9}{'LUFS':>7}{'DC':>10}{'seam':>6}")
    for name, channels, loop, use in cues:
        path = pack.OUT / name
        fail = lambda why: bad.append(f"{name}: {why}")
        if not path.exists():
            fail("missing")
            continue
        info = probe(path)
        if int(info["sample_rate"]) != s.SR:
            fail("not 48 kHz")
        if info["channels"] != channels:
            fail("wrong channel count")
            continue
        if info["codec_name"] != ("vorbis" if channels == 2 else "pcm_s16le"):
            fail("wrong codec")
        x = decode(path, channels)
        decoded[name] = x
        n = len(x)
        peak = 20 * np.log10(np.max(np.abs(x)) + 1e-12)
        # 4x oversampled peak catches overs between samples.
        spec = np.fft.rfft(x, axis=0)
        true = 20 * np.log10(np.max(np.abs(np.fft.irfft(spec, n * 4, axis=0))) * 4 + 1e-12)
        dc = float(np.max(np.abs(np.mean(x, axis=0))))
        lufs = s.loudness(x) if loop or channels == 2 else s.momentary(x)
        join = seam(x) if loop else None
        if peak < -40:
            fail("near silent")
        if max(peak, true) > -0.5:
            fail("peak above -0.5 dBFS")
        if dc > 0.001:
            fail(f"DC offset {dc:.5f}")
        if loop and join > 1.0:
            fail(f"loop seam {join:.2f}")
        if not loop:
            # Vorbis smears a trace of the first attack backwards, so allow -46 dBFS there.
            if max(np.max(np.abs(x[0])), np.max(np.abs(x[-1]))) > (0.005 if channels == 2 else 0.002):
                fail("starts or ends off zero")
            onset = np.argmax(np.max(np.abs(x), axis=1) > 0.1 * np.max(np.abs(x))) / s.SR
            if onset > 0.035:
                fail(f"late onset {onset*1000:.0f} ms")
            if channels == 1 and n / s.SR > 1.5:
                fail("effect too long")
        if name.startswith("music_chase") and n != music.LOOP_FRAMES:
            fail(f"{n} frames, expected {music.LOOP_FRAMES}")
        print(f"{name:32}{n/s.SR:8.3f}{peak:8.1f}{true:9.1f}{lufs:7.1f}{dc:10.6f}" + (f"{join:6.2f}" if loop else ""))
        rows.append(f"| `{name}` | {n/s.SR:.3f} s | {'**yes**' if loop else 'no'} | {lufs:.1f} | {peak:.1f} | {use} |")
    layers = [decoded.get(f"music_chase_{k}_loop.ogg") for k in ("base", "zoomies")]
    if all(x is not None for x in layers) and len(layers[0]) == len(layers[1]):
        both = 20 * np.log10(np.max(np.abs(sum(layers))))
        print(f"base + zoomies: peak {both:.1f} dBFS, {s.loudness(sum(layers)):.1f} LUFS")
        if both > -0.5:
            bad.append("base + zoomies together clip")
    if "--readme" in sys.argv:
        text = README.read_text()
        head, rest = text.split(START)
        table = "\n".join(["| File | Duration | Loop | LUFS | Peak dBFS | Trigger |",
                           "| --- | ---: | :---: | ---: | ---: | --- |", *rows])
        README.write_text(f"{head}{START}\n{table}\n{END}{rest.split(END)[1]}")
    print("\n".join(["", "FAILED", *bad]) if bad else f"\nPASS: {len(rows)} files")
    sys.exit(bool(bad))


if __name__ == "__main__":
    main()
