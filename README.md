# Lazer Chaser

A game made with Godot 4.8 and statically typed GDScript. The main scene
currently shows the living room with a controllable placeholder Ozzie and the
laser dot running its sweeps. There is no pounce, scoring or HUD yet. The design is in `docs/design/GDD.md`.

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

## Run the game

```sh
godot --path .
```

The dot loops each sweep until the sweep is ended. In debug builds, press **N**
to skip to the next one.

Headless smoke run, which quits after 60 frames:

```sh
godot --headless --path . --quit-after 60
```

Godot exits with 0 here even if scripts log errors, so check the output for
`ERROR` lines.

## Tune the game

Speeds, accelerations, radii, input thresholds and room geometry are all in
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
waypoint off the floor and every segment that passes through furniture, allowing
for the dot's radius. The game logs the same messages at startup and does not
start the dot until they are fixed.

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
- Movement and sweep tests read their expectations from `chase_tuning.tres`, so
  they keep passing when speeds and routes are re-tuned.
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
| `action_secondary` (Brake) | Shift | X |
| `pause` | Esc | Start |

Steering priority is keyboard or D-pad, then stick, then pointer.
`action_primary` and `pause` are bound but do nothing yet.

Keys are bound by physical position, so WASD works on any keyboard layout.
