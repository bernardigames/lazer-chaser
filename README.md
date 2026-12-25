# Lazer Chaser

A game made with Godot 4.8 and statically typed GDScript. Ozzie, a small white
dog, has 45 seconds to pounce on a laser dot three times. The game runs from the
title through play and pause to a win or timeout, with a HUD, sound cues and
retry. The design is in `docs/design/GDD.md` and the visual identity in
`docs/design/branding.md`.

## Requirements

- Godot 4.8 (standard build), available as `godot` on your `PATH`
- A GPU with Vulkan, Direct3D 12 or Metal support. The project uses the
  **Forward+** renderer.

Run all commands below from the repository root.

## Open the project

```sh
godot --editor --path .
```

Or choose **Import** in the Godot Project Manager and select `project.godot`.

After a fresh clone, import the assets once before running from the command
line (opening the editor does this too):

```sh
godot --headless --path . --import
```

The first import of a fresh clone logs errors about the UI theme and fonts,
because Godot loads them before it has imported them. Any later run is clean.

## Run the game

```sh
godot --path .
```

Start, resume and retry with Space, gamepad A or a click on the button. Pounce
with Space or gamepad A while the ring around Ozzie is solid. Each hit moves on
to the next sweep. In debug builds, press **N** during play to skip to the next
sweep without scoring.

The release target is the web, which uses the Compatibility renderer. To run
with it on the desktop, add `--rendering-method gl_compatibility`.

Headless smoke run, which quits after 60 frames:

```sh
godot --headless --path . --quit-after 60
```

Godot exits with 0 here even if scripts log errors, so check the output for
`ERROR` lines.

## Tune the game

The run length, speeds, accelerations, radii, input and audio thresholds and room geometry are all in
`scripts/chase_tuning.tres`. Edit it in the inspector or as text; no code
changes are needed. `scripts/tuning.gd` documents each value.

### Edit the dot's routes

The `sweeps` list in the same file holds the routes in play order. Each is a
`Sweep` resource (`scripts/sweep.gd`):

| Property | Meaning |
| --- | --- |
| `waypoints` | Route in logical pixels. The dot spawns on the first point and loops from the last back to it. |
| `speed` | Travel speed in px/s |
| `segment_speeds` | Optional. One speed per waypoint, for the segment leaving it. Replaces `speed`. |
| `dwell_ticks` | Pause at each waypoint, one entry per waypoint, in 1/60 s ticks |
| `preview_ticks` | How long the spawn diamond shows before the dot appears. 0 skips it. |

Run the tests after changing routes. `test_shipped_routes_are_valid` names every
waypoint and segment that comes closer to a wall or furniture than the whole
dot's radius: `dot_radius` + `dot_rim_width` + `dot_edge_width`, 11 px. The game logs the same messages at startup and does not
start the dot until they are fixed.

### Run flow

The `Run` node (`scripts/run.gd`) owns the state (`TITLE`, `PLAYING`, `PAUSED`,
`WON`, `TIMED_OUT`) and the clock, and emits `state_changed(state)`. It comes
after `Pounce` in the tree, so a point on the last tick beats the timeout. The
`won` signal comes on the scoring tick, and the `WON` state once Ozzie halts.

Pausing pauses the scene tree. The title and results do not: they halt Ozzie and
stop the sweeps, so the last label and ripple can finish. Every node with run
state has a `reset()` or `restart()` that `Run.start_run()` calls. New run state
needs the same.

`scenes/hud.tscn` and `scenes/panels.tscn` only read this state. Fonts, colors and
button styles are in `scenes/ui_theme.tres`.

### Pounce signals

Other nodes can connect to the `Pounce` node in `scenes/main.tscn`
(`scripts/pounce.gd`):

| Signal | Emitted |
| --- | --- |
| `pounce_started(hit: bool)` | On every accepted press |
| `point_scored(total: int)` | After `pounce_started(true)` |
| `pounce_missed` | After `pounce_started(false)` |
| `recovery_finished` | When Ozzie can pounce again after a miss |
| `won` | After the last `point_scored`. Ozzie finishes his lunge, then halts. |

For continuous state, read `score`, `recovery_ticks_left`, `can_score()` and
`has_won()`.

### Logical frame

Gameplay runs in a 960 × 540 logical frame. `scripts/main.gd` fits it to the
window through the viewport's canvas transform, so keep gameplay nodes unscaled
and use logical pixels.

## Run the tests

```sh
godot --headless --path . -s tests/run_tests.gd
```

The exit code is 0 if all tests pass and 1 otherwise.

To add tests, create a `test_*.gd` file anywhere under `tests/`:

```gdscript
extends "res://tests/base_test.gd"


func test_addition() -> void:
	check_eq(1 + 1, 2, "sum")
```

- Each `test_*` method runs on a fresh node inside the scene tree. Nodes added
  with `add_child()` are freed afterwards.
- Tests may use `await`. A test that takes over 10 seconds fails.
- Movement, sweep and pounce tests read their expectations from `chase_tuning.tres`, so
  they keep passing when speeds and routes are re-tuned.
- `tests/test_gdd.gd` is the exception. It compares the routes with the tables in
  `docs/design/GDD.md` and replays the document's example run tick by tick, so it
  fails until a re-tune is also reflected in the document and the replay's values.
- A test also fails if any error is logged while it runs, including
  `push_error()`, or if it makes no checks.

## Folder layout

| Path | Contents |
| --- | --- |
| `project.godot` | Project settings and input map |
| `scenes/` | Scenes (`.tscn`); `main.tscn` is the entry point |
| `scripts/` | GDScript files and `chase_tuning.tres` |
| `assets/art/`, `assets/audio/`, `assets/fonts/` | Game assets |
| `tests/` | Test runner, base class and `test_*.gd` suites |
| `docs/` | Documentation; hidden from Godot by `.gdignore` |

Commit the `.uid` and `.import` files that Godot creates next to scripts and
assets. Put exported builds in `build/`, which Git ignores.

## Input actions

| Action | Keyboard / mouse | Gamepad (Xbox names) |
| --- | --- | --- |
| `move_left`, `move_right`, `move_up`, `move_down` | WASD, arrow keys | Left stick, D-pad |
| `pointer_steer` | Hold left mouse button on the floor | – |
| `action_primary` | Space | A |
| `ui_accept` (panel buttons) | Space, Enter | A |
| `action_secondary` (Brake) | Shift | X |
| `pause` | Esc | Start |

Steering priority is keyboard or D-pad, then stick, then pointer.
The panel buttons act when the press is released. `action_primary` pounces. It needs a fresh press each time: holding it does not
repeat, and presses during recovery or a preview are dropped. `pause` also resumes.

Input hints show the device used last. `scripts/active_input.gd` tracks it, and
`scripts/input_glyph.gd` holds the bindings that are drawn. Update that table
when you change the input map.

Keys are bound by physical position, so WASD works on any keyboard layout.
