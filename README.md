# Lazer Chaser

A game made with Godot 4.8 and statically typed GDScript. The project is
currently an empty foundation: the main scene only shows the title.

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

Headless smoke run, which quits after 60 frames:

```sh
godot --headless --path . --quit-after 60
```

Godot exits with 0 here even if scripts log errors, so check the output for
`ERROR` lines.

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
- A test also fails if any error is logged while it runs, including
  `push_error()`, or if it makes no checks.

## Folder layout

| Path | Contents |
| --- | --- |
| `project.godot` | Project settings and input map |
| `scenes/` | Scenes (`.tscn`); `main.tscn` is the entry point |
| `scripts/` | GDScript files |
| `assets/art/`, `assets/audio/`, `assets/fonts/` | Game assets |
| `tests/` | Test runner, base class and `test_*.gd` suites |
| `docs/` | Documentation; hidden from Godot by `.gdignore` |

Commit the `.uid` and `.import` files that Godot creates next to scripts and
assets. Put exported builds in `build/`, which Git ignores.

## Input actions

| Action | Keyboard | Gamepad (Xbox names) |
| --- | --- | --- |
| `move_left`, `move_right`, `move_up`, `move_down` | WASD, arrow keys | Left stick, D-pad |
| `action_primary` | Space | A |
| `action_secondary` | Shift | X |
| `pause` | Esc | Start |

Keys are bound by physical position, so WASD works on any keyboard layout.
