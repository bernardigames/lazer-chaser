# Lazer Chaser audio pack

Music and effects for `docs/design/GDD_3D.md` section 5. Everything is original and synthesized by the scripts in `tools/audio/`. There are no samples, soundfonts or third-party recordings.

- **Music:** stereo 48 kHz Ogg Vorbis. F major, 112 BPM, 4/4, 16 bars, light swing. Plucked strings, soft bass and hand percussion, with a wooden flute answering the tune.
- **Effects:** mono 48 kHz 16-bit WAV. Chimes, ticks and the flourish use F major pentatonic, so they fit over the music at any moment.

The GDD lists cues but not filenames. The names below are the contract.

## Cue manifest

LUFS is the whole-file level for music and loops, and the loudest 400 ms for one-shots. The levels are already balanced for play at 0 dB.

<!-- manifest:start -->
| File | Duration | Loop | LUFS | Peak dBFS | Trigger |
| --- | ---: | :---: | ---: | ---: | --- |
| `music_chase_base_loop.ogg` | 34.286 s | **yes** | -20.0 | -6.2 | Starts at the title or run start, runs continuously |
| `music_chase_zoomies_loop.ogg` | 34.286 s | **yes** | -24.0 | -8.2 | Runs in phase with the base at silence, faded up for Zoomies |
| `music_finish_cadence.ogg` | 5.200 s | no | -20.6 | -4.4 | Replaces both loops at Time! |
| `paw_tile_01.wav` | 0.075 s | no | -31.0 | -7.1 | Paw contact on tile, alternate the three |
| `paw_tile_02.wav` | 0.075 s | no | -31.0 | -6.7 | Paw contact on tile, alternate the three |
| `paw_tile_03.wav` | 0.075 s | no | -31.0 | -8.3 | Paw contact on tile, alternate the three |
| `paw_rug_01.wav` | 0.095 s | no | -33.0 | -11.2 | Paw contact on the rug, alternate the three |
| `paw_rug_02.wav` | 0.095 s | no | -33.0 | -11.6 | Paw contact on the rug, alternate the three |
| `paw_rug_03.wav` | 0.095 s | no | -33.0 | -11.8 | Paw contact on the rug, alternate the three |
| `paw_upholstery_01.wav` | 0.130 s | no | -34.0 | -13.9 | Paw contact on couch, pillow, blanket or ottoman |
| `paw_upholstery_02.wav` | 0.130 s | no | -34.0 | -14.3 | Paw contact on couch, pillow, blanket or ottoman |
| `paw_upholstery_03.wav` | 0.130 s | no | -34.0 | -14.1 | Paw contact on couch, pillow, blanket or ottoman |
| `jump_spring.wav` | 0.320 s | no | -25.0 | -11.1 | Jump or vault takeoff, blanket rebound |
| `ozzie_yip_01.wav` | 0.150 s | no | -23.0 | -11.1 | About 1 in 4 jumps, layered on `jump_spring` |
| `ozzie_yip_02.wav` | 0.190 s | no | -23.0 | -10.2 | Alternate yip |
| `land_cushion.wav` | 0.380 s | no | -24.0 | -8.0 | Landing on upholstery or blanket, recap belly-flop |
| `land_tile.wav` | 0.260 s | no | -26.0 | -5.3 | Landing on tile or a wooden top |
| `duck_whoosh.wav` | 0.360 s | no | -27.0 | -13.1 | Entering any low tunnel, manual or automatic |
| `turn_squeak_01.wav` | 0.130 s | no | -28.0 | -14.3 | Qualifying tight turn |
| `turn_squeak_02.wav` | 0.160 s | no | -28.0 | -14.5 | Alternate tight turn |
| `laser_hum_loop.wav` | 2.000 s | **yes** | -37.9 | -29.9 | Always on at the laser tip while it is visible |
| `laser_tease_clicks.wav` | 0.200 s | no | -22.6 | -3.0 | Tease starts. Highest-priority effect |
| `laser_escape_zip.wav` | 0.170 s | no | -26.0 | -15.3 | Dot flicks away after a pounce or tease timeout |
| `pounce_puff.wav` | 0.210 s | no | -24.0 | -5.2 | Accepted pounce input |
| `almost_chime.wav` | 0.950 s | no | -19.0 | -9.5 | Successful tease pounce (ALMOST!) |
| `chain_tick_01.wav` | 0.240 s | no | -24.0 | -9.5 | Trick at combo ×1 |
| `chain_tick_02.wav` | 0.240 s | no | -24.0 | -9.7 | Trick at combo ×2 |
| `chain_tick_03.wav` | 0.240 s | no | -24.0 | -10.1 | Trick at combo ×3 |
| `chain_tick_04.wav` | 0.240 s | no | -24.0 | -10.5 | Trick at combo ×4 |
| `chain_tick_05.wav` | 0.240 s | no | -24.0 | -10.5 | Trick at combo ×5 |
| `biscuit_crunch.wav` | 0.550 s | no | -21.0 | -8.1 | Golden biscuit pickup |
| `zoomies_flourish.wav` | 1.350 s | no | -18.0 | -3.7 | Zoomies burst begins, once |
| `prop_bonk_01.wav` | 0.220 s | no | -26.0 | -8.2 | Pillow or furniture bump |
| `prop_bonk_02.wav` | 0.220 s | no | -26.0 | -7.7 | Alternate bump |
| `shoe_clack_01.wav` | 0.200 s | no | -27.0 | -5.9 | Croc struck or landing |
| `shoe_clack_02.wav` | 0.200 s | no | -27.0 | -6.2 | Alternate clack |
| `toy_squeak_01.wav` | 0.240 s | no | -26.0 | -16.3 | Bone toy struck |
| `toy_squeak_02.wav` | 0.200 s | no | -26.0 | -15.7 | Alternate toy squeak |
| `ozzie_pant_loop.wav` | 2.400 s | **yes** | -30.9 | -15.0 | Recap and title idle |
| `ozzie_bark.wav` | 0.360 s | no | -19.0 | -5.9 | Recap, once, on the final chord of `music_finish_cadence` |
<!-- manifest:end -->

## Playing the cues

| Cue | How |
| --- | --- |
| Chase music | Start the base and Zoomies loops on the same frame, ideally through one `AudioStreamSynchronized`. Keep both running. |
| Zoomies layer | Hold at -60 dB. On the next beat raise to 0 dB, at the end fade out over one beat (0.536 s). Never stop or restart it. |
| Finish | Stop both loops on a beat and play `music_finish_cadence`. Its final chord lands at **2.143 s**. Play `ozzie_bark` there, then start `ozzie_pant_loop`. |
| Chain ticks | Use `chain_tick_01` to `_05` for combo ×1 to ×5. For a full OVER, UNDER, AROUND chain play 03, 04, 05 at 0.07 s spacing. |
| Ducking | Lower music 4 dB under `almost_chime`, `biscuit_crunch` and `zoomies_flourish`. 0.03 s down, 0.25 s back. |
| Variants | Avoid immediate repeats. Random pitch of ±4% suits paws, bonks, clacks and squeaks. Do not pitch the chimes or ticks. |
| Props | At most one sound per body per 0.25 s. |
| Laser hum | `AudioStreamPlayer3D` on the tip. Raise pitch up to 1.15 with laser speed. |
| Priority | `laser_tease_clicks` goes above bonks and paws. |

Suggested buses are `Music` and `SFX`, both sending to `Master`, with a limiter at -1 dB on `Master`.

## Import settings

Keep the `.import` files, they carry the loop settings. The two WAV loops set `edit/loop_end` to the exact frame count (96000 and 115200). The Godot default of -1 drops the last sample and adds a small tick. The music loops use `loop=true`, `bpm=112`, `beat_count=64`, `bar_beats=4`.

## Regenerate and check

Needs Python 3.9+, numpy, and ffmpeg with libvorbis. Run from the project root.

```sh
python3 tools/audio/build_audio_pack.py               # rebuild everything
python3 tools/audio/build_audio_pack.py almost bark   # only names containing a word
python3 tools/audio/verify_audio_pack.py --readme     # check all files, refresh the manifest
```

`synth.py` holds the instruments, `music.py` the score, `sfx.py` the effects. Trigger text and target levels live in `build_audio_pack.py`. If a WAV loop changes length, update its `edit/loop_end`.

## Old 2D prototype cues

`scenes/audio_cues.tscn` still loads these, so they stay until that scene is retired: `claw_taps_loop`, `paw_scuff`, `pounce_thump`, `pounce_thump_miss`, `pointer_click`, `ozzie_huff`, `result_win_bark`, `result_timeout_huff` (mono 44.1 kHz WAV, from `tools/audio/generate_sfx.py`). Do not use them in the 3D game.
