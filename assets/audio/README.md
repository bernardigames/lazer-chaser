# Placeholder sound effects

Cues for GDD section 6. All files are mono, 16-bit, 44.1 kHz WAV, synthesized by `tools/audio/generate_sfx.py`. No recorded or third-party audio is used.

| File | Cue | Trigger | Duration | Peak level |
| --- | --- | --- | ---: | ---: |
| `claw_taps_loop.wav` | Quick claw taps on tile (**loops**) | While Ozzie moves at least 120 px/s, including surface slides. Fade out in 0.10 s below that. | 0.72 s | -16 dBFS |
| `paw_scuff.wav` | Paw scuff | Once when Brake is pressed above 130 px/s | 0.28 s | -6 dBFS |
| `pounce_thump.wav` | Soft landing thump | Accepted pounce that scores, on input | 0.34 s | -6 dBFS |
| `pounce_thump_miss.wav` | Lighter landing thump | Accepted pounce that misses, on input | 0.20 s | -10 dBFS |
| `pointer_click.wav` | Pointer click | Each sweep spawn, including the opening | 0.13 s | -6 dBFS |
| `ozzie_huff.wav` | Playful Ozzie huff | First and second points | 0.34 s | -6 dBFS |
| `result_win_bark.wav` | Win result: happy double bark | Third point, in place of the huff | 0.62 s | -6 dBFS |
| `result_timeout_huff.wav` | Timeout result: soft, sinking huff | Timer ends before three points | 0.70 s | -6 dBFS |

The loop and the miss thump are quieter on purpose.

GDD section 6 (`docs/design/GDD.md`) is the source of truth for trigger thresholds. If this table differs, follow the GDD.

## Regenerate

From the project root, with Python 3.9+ and numpy:

```sh
python3 tools/audio/generate_sfx.py           # overwrite the WAV files here
python3 tools/audio/generate_sfx.py --check   # measure the files without writing
```

Output is deterministic. Each cue is one function with its settings at the top. Peak levels are in the `CUES` table. After a change, update the table above and let Godot re-import.

## Godot import settings

Keep the `.import` files. They hold the loop setting, and Godot's default does not loop these files.

| Setting | `claw_taps_loop.wav` | All other files |
| --- | --- | --- |
| Loop Mode | Forward (`edit/loop_mode=2`) | Disabled (`edit/loop_mode=1`) |
| Compress Mode | PCM (`compress/mode=0`) | PCM (`compress/mode=0`) |
