# Lazer Chaser

Ozzie, a small white dog, chases a laser dot around a sunny living room for 60
seconds. The chase is the game: the dot leads him **over** couches and tables,
**under** chairs and **around** the furniture, and always slips away at the last
moment. Keeping close and doing tricks fills the rainbow bar until the ZOOMIES
kick in. Every run ends well.

Made with Godot 4.8 and statically typed GDScript. The design is in
`docs/design/GDD_3D.md`. The earlier 2D prototype is kept in
`archive/prototype_2d/`, which Godot ignores.

## Requirements

- Godot 4.8 (standard build), available as `godot` on your `PATH`
- A GPU with Vulkan, Direct3D 12 or Metal support. The project uses the
  **Forward+** renderer. The browser build uses Compatibility (WebGL 2) instead.

Run all commands below from this folder.

## Run the game

After a fresh clone, import the assets once. Opening the editor does this too.
This first import logs four errors about the project font, because Godot loads
the font before it has imported it. Later runs are clean.

```sh
godot --headless --path . --import
```

Then:

```sh
godot --path .            # play
godot --editor --path .   # edit
godot --headless --path . --quit-after 120   # smoke test
```

Godot exits with 0 from the smoke test even if scripts log errors, so check the
output for `ERROR` lines. Add `--verbose` to list leaked objects. There should be
none.

## Play it in a browser

Export, then serve the folder with any static web server:

```sh
godot --headless --path . --export-release "Web" build/web/index.html
cd build/web
python3 -m http.server 8000      # Ctrl+C stops it
```

Open <http://localhost:8000>. Opening `index.html` directly from disk does not
work, because browsers block the loader there. The game needs a keyboard or
gamepad and a current Chrome, Edge, Firefox or Safari (16.4 or later).

The export needs the Godot 4.8 Web export templates. Install them once from the
editor (*Editor > Manage Export Templates*), or unpack `version.txt` and the two
`web_nothreads_*.zip` files from the official `.tpz` into
`~/.local/share/godot/export_templates/4.8.stable/`.

To put the game online, upload everything in `build/web`. The build is
single-threaded, so the host needs no special headers. Good to know:

- `index.wasm` is **gzipped by the export** (32 MB down to about 9 MB), so that it
  fits hosts with a 25 MiB file limit. The page unpacks it. Do not add a
  `Content-Encoding` header for it. `addons/web_build/` holds the export plugin
  that does this and `shell.html`, the loading page.
- The export prints the large file sizes and logs an error for any file over 25 MiB.
- Sound starts with the first key press or click, as browsers require. Chrome
  notes that in its console as "The AudioContext was not allowed to start".
- `F` switches fullscreen. Browsers keep Esc for leaving fullscreen, so there it does
  that before it pauses. An `<iframe>` around the game needs `allow="fullscreen"`.
- Leaving the tab pauses and mutes the game. The best score stays in the browser.

`tools/verify_web.mjs` plays the build in headless Chrome, saves screenshots to
`build/web_verify/` and fails on console errors:

```sh
npm install --global puppeteer
CHROME=$(which google-chrome-stable) NODE_PATH=$(npm root -g) node tools/verify_web.mjs --full
```

### Browser look

Forward+ is the reference look. Compatibility blends light differently, has no
per-mesh transparency and compiles shaders on first use. `compat_look.gd` holds
its own light values, `see_through.gd` fades furniture through its materials, and
`main.gd` draws every effect once behind the title. Check changes to the lighting
on a desktop in both renderers:

```sh
godot --path . --rendering-method gl_compatibility
```

## Controls

Steering is all you need. Ozzie goes over and under things by himself.

| Action | Keyboard / mouse | Gamepad (Xbox names) |
| --- | --- | --- |
| Run | WASD, arrow keys | Left stick, D-pad |
| Start, retry | Space (or click, to start in a browser) | A |
| Pounce (bonus points) | E, left click | X |
| Pause, resume | Esc | Start |
| Fullscreen on or off | F | |
| Jump early (optional) | Space | A |
| Duck early, stay low (optional) | Shift, Ctrl | B |

**Over.** Run into the couch, ottoman, side table or blanket pile and he leaps or
bounces over it.

**Under.** Run at the coffee table, dining table or a dining chair and he ducks
through. He goes over instead when the laser is on top or its route leads across
the top, when a leg blocks the way in, or when you press jump.

He only leaps when steered firmly into something. Brushing past, standing still
and walls never set it off, and neither does anything while duck is held. Both
kinds of move score the same whether automatic or manual. Prompts follow the last
device used.

## Scoring

| What | Points | Bar |
| --- | --- | --- |
| Stay within 3 m of the dot while moving | 10 per second | 4 per second |
| Trick: Over, Under or Around | 50 | 12 |
| Pounce while the dot teases (*ALMOST!*) | 75 | 15 |
| Over, Under and Around in a row | – | 10 |
| Golden biscuit | – | 15 |

Points are multiplied by the combo, ×1 to ×5. It grows when the next trick is
from another family, or with an *ALMOST!*, and lasts 4 seconds. At 100 the bar
starts a 5 second ZOOMIES burst: +15% speed and one more combo level.

The best score and settings are saved in `user://lazer_chaser_3d.cfg`.

## Run the tests

```sh
godot --headless --path . -s tests/run_tests.gd
godot --headless --path . -s tests/run_tests.gd -- test_ozzie pause   # by name
```

The exit code is 0 only if every test passes. The game clock runs 12 times
faster with the normal physics step. To add tests, create `tests/test_*.gd`
extending `res://tests/base_test.gd`. Each `test_*` method gets a fresh node and
may use `await`. A test also fails if any error is logged while it runs, after
30 seconds, or if it makes no checks. `boot_game()` starts the real game with a
throwaway save file.

`tests/bot_player.gd` plays full runs. With `use_jump = false` it only steers.
`tests/test_auto_moves.gd` covers the automatic moves one obstacle at a time.

`tests/visual_capture.gd` saves screenshots of a scripted run. It needs a display:

```sh
godot --path . -s tests/visual_capture.gd -- /tmp/captures 1,5,12,30 finish
```

## How it fits together

`scenes/main.tscn` holds the whole game. `scripts/main.gd` owns the run states
(`READY`, `OPENING`, `PLAYING`, `FINISHING`, `RECAP`) and ticks the rest in order.

| Script | Job |
| --- | --- |
| `room_layout.gd` | **All measurements**: furniture, collision blocks, clearances, props, trick labels |
| `living_room.gd`, `loose_prop.gd` | Builds colliders and art from that table, fades cover, knockable props |
| `ozzie.gd`, `ozzie_visual.gd` | Movement, automatic vault and duck. Animation, dust, prints and trail |
| `vault_finder.gd` | Finds the furniture he is about to run into and how high it is |
| `chase_director.gd` | Picks the next set piece, keeps the lead, teases, comes back for a lost player |
| `chase_routes.gd`, `room_nav.gd`, `surface_walker.gd` | Set pieces, open-floor links, and moving the dot over real surfaces |
| `sunlight.gd`, `compat_look.gd`, `see_through.gd` | Light setup, its Compatibility version, and fading furniture |
| `trick_tracker.gd`, `chase_flow.gd` | Detects tricks from real movement. Score, combo and ZOOMIES rules |
| `laser.gd`, `follow_camera.gd`, `hud.gd`, `hud_art.gd` | Beam and dot, camera, HUD and cards |
| `audio_director.gd` | Music layers and sound cues |
| `fullscreen_toggle.gd` | F for fullscreen on desktop. In a browser `shell.html` does it |
| `asset_library.gd`, `fallback_art.gd` | Loads models and sounds by file name, with stand-ins for missing ones |

To move furniture, edit `room_layout.gd` and check the routes in
`chase_routes.gd`. `tests/test_layout.gd` and `tests/test_director.gd` report
wrong clearances and blocked routes.

Models and sounds are found by the file names in the design document. See
`assets/models/README.md` and `assets/audio/README.md`. Missing files are
replaced by simple shapes or silence.

Commit the `.uid` and `.import` files that Godot creates next to scripts and
assets. Put exported builds in `build/`, which Git ignores.
