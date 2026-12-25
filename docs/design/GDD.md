# Lazer Chaser

*Milestone 1 · Playable prototype · Godot 4.8 / GDScript*

## 1. Concept

Ozzie is a little dog with a big opinion about the red dot skittering across his living room. An off-screen person sweeps a laser pointer past the couch and around an ottoman, pausing just long enough to tempt him. Steer Ozzie with paws sliding on terracotta tile, cut across the dot's route, and pounce when he's close. Each good pounce earns an “Almost!” as the dot slips away. Earn three before the timer runs out and Ozzie gets a victory belly flop.

**Genre and format.** Single-player, top-down 2D arcade chase. A fixed overhead view keeps the dog, the furniture and the next turn visible together. Godot drawing primitives cover the prototype art and poses.

**Platform.** Desktop browsers only, with keyboard and mouse controls and gamepad support via the browser Gamepad API. Use a single-threaded Godot Web export with WebGL and the Compatibility renderer.

**Ozzie.** A small, compact dog with short legs and a slightly scruffy, curly all-white coat, like a bichon/poodle mix. His soft folded ears disappear into the fluff. Give him round dark eyes, a dark nose, and a faint tan-rust tint around the muzzle. His fluffy plume tail curls up over his back and starts wagging before the rest of him moves. He takes each miss personally for about half a second. Read his heading from the nose and his silhouette from the plume. Use [Ozzie’s portrait](../../assets/pup-portrait.png) as the likeness reference and a candidate for the app icon. The prototype silhouette uses his coat and tail without accessories.

## 2. Core loop

Watch the dot and its next waypoint, steer through open floor or cut around furniture, brake if you're about to overshoot, and tap Pounce when the range ring lights up. The dot pulls away on straight runs. Use the chevron to cut across the room and meet it at a turn, a short pause, or the next leg. Pounce can score as soon as a dot is active, including on its first moving tick. On a successful pounce the dot winks out, the score increases by one, and the next sweep starts from a marked spot. A miss costs 0.45 s of pounce recovery. Furniture blocks movement, so bad lines cost time. The third point wins and timeout with fewer than three points ends the run. Results show “Three almosts!” or “The dot got away”, score out of three, time left, and a one-action retry.

The fun comes from reading a turn and arriving one step ahead of the dot, then watching Ozzie commit his whole body to a red light that escapes every time. Players can pounce on the move or use the dot's pauses to line up a cleaner approach.

| Time from start | Example cutoff run |
| --- | --- |
| 0–2.72 s | The first dot moves immediately. Aim from (105, 425) toward (421, 266), then (580, 260), using the gap between the couch and ottoman. |
| 2.72–4.18 s | Cut southeast toward (840, 485). Brake at tick 244 and pounce as the dot starts across the bottom of the room from (850, 470). Point one scores at tick 251 near (810, 460). |
| 4.18–7.80 s | The diamond marks (160, 360). Start up the east side of the ottoman toward (569, 256), then cross west past the couch front to (265, 190). |
| 7.80–10.23 s | Turn east toward (770, 270) as the dot starts its run along the couch front. Brake at tick 590 and pounce on the leg from (740, 160) toward (770, 460). Point two scores at tick 614 near (752, 267). |
| 10.23–13.27 s | The diamond marks (860, 140). Start toward (645, 415) on the open east side of the ottoman. At tick 698 turn northeast toward (865, 100), Brake at tick 786 and meet the dot coming down from (890, 100). Point three scores at tick 796 near (846, 127). |
| After 13.27 s | The timer freezes on the win with 31.73 s left. Retry after the lunge and finish pose. If a pounce window passes, lead the next visible turn or resume pursuit. |

Times are cumulative from the §3 60 Hz cutoff reproduction. Each sweep change follows a score.

## 3. Arena and mechanics

Use 60 Hz physics and a fixed 960 × 540 logical frame in the 1920 × 1080 target window with `canvas_items` stretch. Fit and center the frame with uniform scaling and letterbox as needed. The scaffold uses a 1920 × 1080 base viewport with `expand`. Fit the logical frame inside that viewport, anchor the HUD to the frame and inverse-transform pointer coordinates into it.

The playable floor rectangle is (40, 76)–(920, 512). Solid, axis-aligned furniture rectangles are the couch at (318, 76)–(646, 169) and the ottoman at (435, 290)–(525, 350). All positions use logical pixels with origin at upper left. The couch meets the top wall across its full back edge. Draw that rear edge square so the floor does not suggest a passage. Ozzie’s collision circle stays inside the floor and slides along obstacles. Furniture has no health, knockback or physics props.

| Parameter | Initial value and rules |
| --- | --- |
| Start | Ozzie center (105, 425), facing east, velocity zero, score 0/3, pounce ready, timer 45.00 s. Opening preview is 0 ticks. Begin without a diamond and move the dot on play tick 1. |
| Run and turn | Target velocity is normalized movement direction × input strength × 225 px/s. Move the current velocity vector toward the target at 2,000 px/s² with directional input and 1,200 px/s² with no input. Normalize digital diagonals. Use collision-adjusted velocity after sliding. Face the velocity when its speed is at least 12 px/s, otherwise retain facing. |
| Brake | While held, use a 140 px/s top speed and move velocity toward the new target at 3,000 px/s², including when there is no directional input. |
| Size and range | Ozzie has a 14 px radius collider. The dot has a 7 px radius red disc and moves along the listed floor routes. After movement, Pounce is in range at a center distance of 52 px or less, provided the center-to-center line does not intersect either solid rectangle. |
| Pounce | Accept a fresh primary press on any tick with an active dot and zero recovery and commitment. Every accepted press resolves as a hit or miss and plays the pounce. Check range and line of sight once, after normal movement and dot advancement on the press tick. Pounce is omnidirectional. Snap Ozzie’s facing toward the dot on any accepted press, keeping the current facing if their centers coincide. A hit scores immediately and ends the sweep. A miss starts 27 ticks (0.45 s) of recovery. Holding Pounce, or pressing while it is unavailable, queues no attempt. |
| Commitment | For the next 11 ticks (about 0.18 s), play the pounce pose and lock facing, steering and Brake. Each tick, move in the latched facing direction at 180 px/s on a hit or 105 px/s on a miss, using the same circle and slide collisions as running. Resume normal acceleration from the collision-adjusted velocity on the last lunge tick. The lunge never scores a second time or turns a miss into a hit. |
| Sweep | Spawn at the first waypoint and move on the first active tick. Move at constant stage speed and snap when the remaining segment is within one tick of travel (allow a 0.000001 px float tolerance). Discard unused travel on arrival. Count the dwell on the subsequent ticks, then depart on the tick after the last dwell tick. Loop from the last waypoint to the first. Use the first waypoint’s dwell on loop arrival. Skip that dwell on the initial spawn. |
| Next sweep | After points one and two, hide the old dot and show the next route’s spawn diamond for the configured 39 ticks (0.65 s). Ozzie and the clock keep moving, including the hit lunge. Clear recovery and show “Next sweep” while the diamond is the only target cue. Pounce becomes available when a dot is present. Spawn and move the new dot on the tick immediately after preview. |
| Outcomes | On each play tick, advance Ozzie and the sweep or preview, resolve a pounce, then decrement the clock by one tick. When a miss sets recovery, begin counting down on subsequent ticks, allowing a fresh press 27 ticks after the miss. A third point on the final tick wins. Freeze the timer and scoring at the winning tick, finish the 11-tick lunge, then show the belly flop and win panel. Otherwise zero time ends the run and preserves the score. Round the HUD clock up to whole seconds. Pause freezes movement, cues, cooldown, preview and clock. Retry restores all starting values, including waypoint index and visual state. |

### Sweep tuning

Speeds, routes and dwells are **provisional — to be tuned in-engine; values live in the tuning Resource** (`scripts/chase_tuning.tres`). Keep the arena bounds, obstacles, start and shared constants in the same resource. Spawn order is deterministic. A full horizontal Ozzie-center crossing (852 px) takes 3.79 s at top Run speed. The dot gains 125–170 px/s on a straight run.

Read each table in order. The first row is the spawn and each dwell applies on arrival. Set the optional per-segment speeds array empty so every leg, including the return to spawn, uses the sweep speed. Keep the dot center at least 11 px from the floor boundary and both solid rectangles along each leg, including the return leg. The routes pass the couch front and skirt the ottoman on the open floor.

#### Sweep 1

Travel speed **360 px/s**. Preview **0 ticks**.

| Waypoint (logical px) | Dwell (ticks) |
| --- | ---: |
| (790, 420) (spawn) | 12 |
| (550, 250) | 12 |
| (880, 140) | 12 |
| (710, 140) | 12 |
| (850, 470) | 12 |
| (160, 480) | 12 |
| (230, 170) | 12 |
| (295, 187) | 12 |
| (570, 190) | 12 |
| (550, 370) | 32 |

#### Sweep 2

Travel speed **350 px/s**. Preview **39 ticks**.

| Waypoint (logical px) | Dwell (ticks) |
| --- | ---: |
| (160, 360) (spawn) | 7 |
| (390, 440) | 7 |
| (90, 480) | 7 |
| (70, 160) | 7 |
| (298, 190) | 7 |
| (668, 190) | 7 |
| (740, 160) | 7 |
| (770, 460) | 7 |
| (390, 390) | 7 |
| (415, 269) | 7 |
| (500, 250) | 20 |

#### Sweep 3

Travel speed **395 px/s**. Preview **39 ticks**.

| Waypoint (logical px) | Dwell (ticks) |
| --- | ---: |
| (860, 140) (spawn) | 13 |
| (720, 440) | 13 |
| (890, 100) | 13 |
| (800, 410) | 13 |
| (590, 230) | 13 |
| (301, 193) | 13 |
| (80, 110) | 13 |
| (110, 380) | 13 |
| (430, 420) | 13 |
| (549, 375) | 21 |

### 60 Hz design simulation

The paper model uses swept circle-and-slide collision and checks line of sight between centers against the solid rectangles. Ozzie steers from the pre-movement positions. The model advances Ozzie and the dot, then checks readiness and resolves that tick’s fresh press. Time is cumulative and includes the two previews. An idle tick has a collision-adjusted speed below 12 px/s. The proximity measure counts active-dot ticks within 150 px and reports them against the entire run, including previews.

- **Greedy.** After the start delay, use full normalized input toward the previous tick’s dot, or the spawn during preview. On the first active tick the pre-movement dot position is its spawn. No Brake. Readiness taps on the selected parity of global tick when Pounce is ready. Blind spam taps on that parity regardless of range or recovery. The no-delay baseline uses odd ticks. Repeat each policy on odd and even ticks with initial delays of 0, 6, …, 60 ticks. A delay suppresses both steering and taps.
- **Waypoint camping.** Test the Cartesian product of the three waypoint lists, 10 × 11 × 10 = 1,100 triplets. At the start of each sweep, including the first preview tick for Sweeps 2 and 3, steer to its assigned waypoint with the §4 pointer ramp and no Brake. Take the shortest visible path around the couch and ottoman expanded by 18 px, using (296, 185), (667, 185), (411, 266), (549, 266), (411, 374) and (549, 374) as optional turns. Advance past a turn within 12 px. In the moving test, tap on the sixth consecutive ready tick anywhere along the approach or while waiting. For strictly parked camping, require speed below 12 px/s throughout that streak. Both use the normal 52 px range and clear line of sight. Repeat with a one-tick reaction. Spawn-diamond camping uses the same rules with targets (790, 420), (160, 360), (860, 140).
- **Cutoff + Brake.** Use the §2 aim points with the §4 pointer ramp. Switch from an intermediate aim within 12 px at the start of a tick. Begin the next sweep’s steering on its first preview tick. Hold Brake within 58 px of the final aim in that sweep. Tap on the sixth consecutive ready tick.

| Reproduction | Wins | Total time | Detail |
| --- | ---: | ---: | --- |
| Cutoff + Brake | 1/1 | 13.27 s | Points at ticks 251, 614 and 796. Within 150 px on 327/796 ticks (41.1%). |
| Same cutoff steering without Brake | 1/1 | 19.33 s | Point three moves to a later pass. Within 150 px on 273/1,160 ticks (23.5%). |
| Greedy with readiness, baseline | 1/1 | 12.28 s | Points at 7.65, 9.22 and 12.28 s. |
| Greedy readiness family | 22/22 | 12.27–12.30 s | Median 12.28 s. |
| Greedy blind spam, baseline | 1/1 | 28.88 s | Points at 13.08, 17.02 and 28.88 s. |
| Greedy blind-spam family | 22/22 | 19.95–34.32 s | Median 34.08 s. |
| Waypoint camp, moving, six-tick reaction | 1,100/1,100 | 10.17 s best, 20.26 s median | 78 beat the cutoff. 53 finished before baseline greedy readiness. |
| Waypoint camp, parked, six-tick reaction | 1,100/1,100 | 11.18 s best, 21.95 s median | 28 beat the cutoff. 15 finished before baseline greedy readiness. |
| Waypoint camp, moving / parked, one-tick reaction | 1,100/1,100 each | 9.33 / 10.45 s best | Medians 18.75 / 21.31 s. |
| Spawn diamond, moving / parked, six-tick reaction | 1/1 each | 23.95 s each | 13.13 s idle. Both one-tick runs took 23.70 s. |

At six ticks the fastest moving camp aimed for (790, 420) → (668, 190) → (800, 410). The fastest parked run used (160, 480) → (390, 440) → (800, 410). Spawn parking lost to the cutoff and the greedy readiness baseline. Most camp triplets also lost to the greedy readiness baseline. Some memorized camps beat the cutoff, and the fastest camps broke 12 s. Greedy readiness ran faster than the intended playtest range. Across both greedy families, 9/44 landed in 24–32 s, the central band of the §7 first-time pursuer target of roughly 22–34 s. This set had no timeouts. Direct pursuit can still snag on furniture when the target pulls a player into a solid.

Within 65 px of either furniture footprint, the dot spends roughly 32%, 37% and 21% of each full lap, including dwells. The two previews still allow movement and the hit lunge. Changing the cutoff’s reaction from one to 15 consecutive ready ticks produced wins in 12.13–23.35 s. First-active-tick fixtures beside each spawn scored on a fresh eligible press. In separate out-of-range fixtures, a fresh press produced the ordinary miss and recovery.

### Playtest tuning plan

- If camping wins too often, move the early intercept and arrival dwell away from the repeatable camp window. Check the Sweep 1 return approach to its spawn, the Sweep 2 couch-front crossing, and Sweep 3’s opening leg from the next diamond. Test both six-tick and immediate reactions at full readiness after each change.
- If greedy pursuit is too strong, move a forgiving turn or short dwell off the direct chase line and toward an approach that rewards switching sides of the ottoman. If greedy pursuit is too weak, extend one readable dwell on open floor or soften the exit speed from that turn. Check both tap cadences and record furniture stalls and missed windows.
- Play the cutoff on pointer and gamepad before refining numbers. Record time spent near the dot, use of Brake, points and retries. If players spend too much time crossing away from the dot, adjust the order of the couch-front and ottoman legs before changing Ozzie’s speed.

## 4. Controls

| Action | Keyboard / mouse | Gamepad | Input action |
| --- | --- | --- | --- |
| Steer | WASD or arrows. Hold left mouse button on the floor as an alternative. | Left stick or D-pad | `move_left`, `move_right`, `move_up`, `move_down`; add `pointer_steer` for left mouse |
| Pounce | Space | A / south face button | `action_primary` |
| Brake | Hold Shift | Hold X / west face button | `action_secondary` |
| Pause / unpause | Esc | Start / Menu | `pause` |
| Start / resume / retry | Space or click the focused panel button | A / south face button | `action_primary` or standard button activation |

Use keyboard/D-pad direction first, then stick, then pointer. The stick uses a radial 0.20 dead zone with linear remapping of the remaining magnitude to 0–1. For pointer steering, clamp the target to legal floor bounds for Ozzie's center, stop requesting movement within 6 px, and ramp input strength from zero at 6 px to full at 48 px. Furniture stays solid when a pointer target lies behind or inside it. Consume UI clicks and panel confirmation presses through release so they cannot steer or pounce into play. Discard pointer steering when it leaves the logical frame or a panel opens. Re-arm on a fresh floor press. A held, valid floor press remains armed when keyboard, D-pad, or stick temporarily takes movement priority. Resume steering toward the current pointer target on the next tick with no higher-priority direction.

Track active input for glyphs independently of steering priority. Default to Keyboard. Switch on a fresh mapped keyboard key, mouse button press, mapped gamepad or D-pad press, or deliberate analog or pointer motion. For analog motion, use a stick entering the active range above 0.20 or changing across one tick by at least 0.10 in raw vector length of the difference while active. For the pointer, use at least 3 logical px of movement in one tick while a valid floor press is held. Idle, hold and release events alone do not switch glyphs. Use the latest mapped press when multiple devices press in the same physics tick. When stick or pointer motion contributes a same-tick tie, prefer the steering device if it is among the tied devices. Otherwise use Keyboard → Gamepad → Mouse. Mouse mode shows the left-button steer glyph and retains Space and Shift for Pounce and Brake. Keyboard mode shows directional keys, Space and Shift. Gamepad mode shows stick or D-pad, south and west face glyphs.

## 5. Prototype scope

**IN**

- One living room with two solid obstacles, three scripted sweeps of one dot, and a repeatable 45-second run.
- Ozzie's run, skid, brake, pounce, and score feedback. Fixed camera and procedural Godot visuals.
- Start, pause, timeout, win, retry, and readable keyboard, pointer and gamepad controls.
- Short sound cues with equivalent visual feedback. A WebGL playtest build for desktop browsers.

**OUT**

- Additional rooms, wall-climbing dots, randomized routes, stamina, destructible props, and a visible laser-pointer operator.
- Campaign progression, persistent scores, multiplayer and native desktop, console or mobile exports.
- Sprite rigs, voiceover, and soundtrack.

## 6. Art and audio

Treat the room as a warm, uncluttered cartoon seen overhead. Use Godot primitives, chunky silhouettes, rounded corners and a square ceramic tile grid. Use a fixed camera with zero shake. Draw floor and route cues first, then furniture and the range ring, then Ozzie and the dot, with the HUD on top. Keep visible furniture within its collision footprint and range cues legible beside it. Use centered pivots for Ozzie's body and the dot. Center Ozzie's collision on his torso and turn the nose, ears and tail silhouette with the body. Cosmetic pose offsets have no effect on collision or scoring.

| Element | Palette | Readability and motion |
| --- | --- | --- |
| Room | Terracotta tile `#AC7056`, grout `#935B46`, boundary `#6A4838` | Draw 64 × 64 px matte square tiles clipped to the floor, with 2 px grout lines anchored to (40, 76). Draw a solid 12 px perimeter outside the floor. The inner edge of the wall meets the floor boundary. |
| Furniture | Couch `#465A69`, ottoman `#625477`, edges `#2E2734` | Rounded fronts with dark footprint edges. Keep decorative cushions inside the silhouettes. |
| Ozzie | Fur `#FFF8EF`, folded ears `#E6D8CA`, curl seams `#D6C8BC`, muzzle tint `#D9AF93`, eyes and nose `#251A1A`, outline `#33251F` | Roughly 42 × 34 px silhouette, including the back-curled plume. Use a continuous 2 px dark outline, rounded tufts, a low soft contact shadow and short paws that alternate during the run. Keep the rust tint local to the muzzle. Wag the plume, squat for Brake, stretch into the pounce, splay the paws on a miss, and hold a belly flop on a win. |
| Dot and route | Hot core `#FFD8DF`, laser red `#FF344F`, rim `#FFF7EB`, dark edge `#310B19` | Draw a 5 px radius hot center inside the 7 px radius red disc. Add the continuous 2 px light rim and 2 px dark edge outside the red disc. Center the hollow chevron at the destination waypoint, with its tip aligned from the segment origin toward the destination. Use a 12 px wide × 10 px long chevron with a 2 px light stroke and 1 px dark keyline. During dwell draw it at the following waypoint, aimed along the outgoing segment. Hide it whenever its center is 28 px or less from the dot center. Preview shows only a 16 × 16 px hollow diamond centered on the spawn, with the same 2 px light stroke and 1 px dark keyline. |
| Range and feedback | Ring `#FFF7EB`, edge `#36202A` | Draw a 1 px dashed ring with a 52 px radius centered on Ozzie during the sweep. When pounce can score, draw the ring as a 3 px solid line and show “Pounce!” in the HUD. Hide the ring in preview. Show “Almost!” with one local 0.25 s ripple on a point. Show “Miss!” briefly on a miss and suppress readiness during recovery. Avoid full-screen flashes. |
| HUD | Strip `#28222A`, text `#FFF7EB`, secondary `#E1CBD0` | Use rect (40, 12)–(920, 60), 48 px high, with a 4 px gap before the top wall. Put “Almosts 0/3” at the left, whole-second countdown at the right, and the current pounce state in the center. Show “Next sweep” during the diamond preview and “Get close, then pounce” with the active glyph while a dot is live and there is no readiness or recovery. Show a short recovery fill after a miss. Prioritize “Pounce!” over the hint when ready. Show the Brake binding on the start panel. |

Contrast uses sRGB relative luminance at full opacity. Ozzie’s coat against tile is **3.83:1**, and his outline against tile is **3.65:1**. The hot center, light rim and dark edge against tile are **3.10:1**, **3.79:1** and **4.37:1**. The red band gives the dot its laser hue. Against Ozzie’s coat, the red band is **3.40:1** and the edge is **16.71:1**. Keep the rim continuous over Ozzie’s dark markings, where it contrasts **16.57:1** against the dot’s own edge. Grout against tile is **1.36:1**.

| Sound cue | Trigger |
| --- | --- |
| Quick claw taps on tile | Quiet loop while Ozzie moves at least 182 px/s, including surface slides. Fade out in 0.10 s below threshold. |
| Paw scuff | Once when Brake is pressed above 198 px/s. |
| Soft landing thump | Every accepted pounce on input, with a lighter version on a miss. |
| Pointer click | Each sweep spawn, including the opening. |
| Playful Ozzie huff | Each point. On the third point, use the win cue in its place. |
| Short result cue | Happy bark on win, soft huff on timeout. |

Use short, low-volume placeholder cues. Use mono WAV for clips, looping only the claw taps. Freeze or mute gameplay audio while paused and stop loops at results. Name files and Input Map actions in `snake_case` and scene nodes in `PascalCase`. No sprite imports are required.

Browser audio starts only after the first user gesture, the press that activates Start on the title screen.

### Decisions for Development

- Use 36 physics ticks (0.60 s) for both “Almost!” and “Miss!”, starting on the press that resolves the pounce. Pause freezes the label countdown. Keep the labels in the room. Place “Almost!” above the dot’s catch position and “Miss!” above Ozzie’s position at the missed press. Clamp the labels inside the floor. Use one 15-tick (0.25 s) ripple at the catch position. Keep the HUD center for readiness, recovery and preview.
- Use the current placeholder stretch, miss splay and win poses until the procedural-character task (#8), which owns the final poses.
- Emit `won` and freeze the timer on the third scoring tick. Finish the 11-tick hit lunge, halt Ozzie, then start the belly flop and show the win panel.
- Show “Recovering” and the recovery fill in the HUD center while the miss cooldown is active. Keep “Miss!” above Ozzie in the room for the existing 36-tick cue.
- Show time left on both results panels in whole seconds, rounded up like the HUD clock. Show “0 s left” at zero.
- For input glyphs, use the latest mapped press when multiple devices press in the same physics tick. When stick or pointer motion contributes a same-tick tie, prefer the steering device if it is among the tied devices. Otherwise use the §4 fallback order.
- Disable Retry for the first 30 physics ticks (0.50 s at 60 Hz) after either results panel opens. Discard activations during that window and require a fresh press after Retry enables. Focus Retry when it enables.
- Keep the win panel at its normal size. If its centered position would cover any part of Ozzie’s belly flop, shift it to the side with more room at opening. Keep the panel fully on-screen and Ozzie’s full pose visible.

## 7. Milestone 1 build order

| # | Owner | Task | Depends on | Acceptance criterion |
| ---: | --- | --- | --- | --- |
| 1 | Design | Revised GDD | — | Design handoff includes routes, tuning, input mapping, presentation and QA checks. |
| 2 | Development | Godot scaffold | — | The repository-root project opens in Godot 4.8 and the headless scaffold smoke runner starts it. |
| 3 | Development | Fixed room and Ozzie controller | 1, 2 | Ozzie steers and brakes on all input schemes, slides along both obstacles, and stays inside the fitted frame. |
| 4 | Development | Dot sweeps and preview | 3 | The dot follows the tuning resource's routes at the specified speeds and dwell times, with visible waypoint and preview markers. |
| 5 | Development | Pounce and scoring | 4 | An eligible in-range tap scores once and replaces the sweep, while an out-of-range or occluded tap starts the specified recovery. |
| 6 | Design | App icon, title/logo treatment and UI font | 1 | Review the portrait as an icon candidate, hand off the chosen icon and title/logo treatment, and specify a licensed UI font with readable in-game numerals and glyph labels. |
| 7 | Development | Run flow and HUD | 5, 6 | Start, pause, three-point win, timeout and retry work with keyboard and mouse or with a gamepad, with timer and pounce state visible. |
| 8 | Development | Procedural character and feedback | 7 | Ozzie, dot, readiness, misses and points read with audio muted, and enabled audio follows its cue triggers. |
| 9 | Development | Web build and smoke checks | 8 | The web export boots in a desktop browser over HTTP, and the smoke checks cover a full win, an expiry and a clean retry. |

### QA focus

- Run the web export over HTTP in desktop Chromium and Firefox. In each browser, smoke-test a full win, an expiry and a clean retry. Verify keyboard and mouse controls and gamepad input via the browser Gamepad API. Confirm that audio stays silent until the title screen Start press and that the opening sweep cue plays after it.
- Give fresh players one uncoached opening in a desktop browser on keyboard or mouse-assisted controls and one on gamepad across the test group. Record time to first pounce attempt and first point, whether the dot and readiness cue are understood, and whether players voluntarily retry. Target a first point in 5–10 s for attentive newcomers, a roughly 16–22 s finish for practiced cutoff play, and a roughly 22–34 s finish for a typical first-time pursuer.
- Repeat the §3 routes at 60 Hz, including the Brake comparison, both greedy tap cadences and the moving and parked camp comparisons. Validate all legs, including the closing segments. Check that the first dot moves on tick 1 and that the later previews each last 39 ticks. On each first active tick, test a fresh out-of-range press in normal play and an in-range, clear-LOS press with Ozzie placed beside the new dot in a test setup. Check the miss recovery and verify the 45 s budget after a missed intercept.
- Steer and click along the couch’s rear edge. Verify the couch and wall read as one closed boundary and that no pointer target invites a pass behind the couch. Check corner slides, braking and pointer/UI focus in the browser. Resize the browser window and verify that the frame stays centered and letterboxes as needed.
- In a dwell and on approach, check the chevron’s waypoint, orientation and 28 px hide distance. At fitted sizes, check the 48 px HUD and 12 px wall. Switch between keyboard, mouse and gamepad. Hold a floor press while briefly overriding it with keyboard or stick, then release the override and verify pointer steering resumes.
- Try pounces at the range threshold, across an ottoman corner, while facing away, and into a solid. Verify one scoring test at launch, the facing snap, the 11-tick steering lock and the collision slide. Try steering or braking during the lunge and holding Pounce through recovery and a round change.
- Check the room feedback locations, 36-tick labels, 15-tick catch ripple, and that the win panel waits for the final lunge to end.
- Pause midway through a dwell, preview and miss recovery. Verify each resumes with the same time remaining. Exercise timeout at zero, first and second points before expiry, the third-point final-tick tie, and clean retries from both results.
- With audio muted, verify Ozzie's silhouette, the active dot, the preview diamond, the range change, each point and the result remain distinct when the browser window is resized. At fitted 960 × 540 and 480 × 270 content sizes, check the bright red dot in motion and at dwell on bare tile, grout and over Ozzie’s coat. Verify the 2 px dark edge survives downscaling and the dot reads separately from the waypoint chevron.

## 8. Open questions and tuning risks

- Decide after the first playtest whether a new player should typically win their first 45-second run or learn the harder third sweep over a retry. Use the §3 playtest tuning plan to adjust catch windows.
- Compare pointer and gamepad overshoot around the ottoman. Adjust the pointer ramp or no-input deceleration if first-point times diverge materially.

## 9. Changelog

- ISS-1. Retuned run and dot speeds, catch radius and routes. Separated preview spawns, opened scoring at each sweep’s first long stop and checked three routes at 60 Hz against the 45 s timer.
- ISS-2. Closed the floor gap behind the couch.
- ISS-3. Specified waypoint cue geometry, HUD and wall bounds, input glyph switching, held-pointer behavior and pounce facing.
- ISS-4. Rechecked coat, outline and dot contrast against the tile palette.
- ISS-5. Added a collision-aware lunge and 11-tick steering commitment.
- Client change. Matched Ozzie’s curly white coat, plume and facial features to the portrait, changed the floor to terracotta ceramic tile and scheduled icon, logo and UI font design.
- ISS-6. Opened scoring on every active dot tick and made early presses resolve as ordinary hits or misses. Replaced the opening HUD state with range, recovery and preview cues.
- ISS-7. Retuned run and Brake speed, separated the sweeps across the room and tested cutoff, pursuit, spawn-camp and parking at 60 Hz.
- ISS-8. Matched the example walkthrough to the simulated cutoff route and score ticks.
- ISS-9. Added a bright pink-white center, a saturated red band and a thicker dark edge, and added a downscaled readability check.
- ISS-10. Extended each sweep across the room and measured moving, parked, and spawn-diamond camping at normal pounce readiness.
- ISS-11. Raised Run and Brake speeds, routed the dot beside both pieces of furniture and scaled the tile-audio thresholds.
- ISS-12. Documented the 60 Hz greedy steering and tap rules, with observed timings and win counts.
- Client change. Made the single-threaded Godot Web export with WebGL and the Compatibility renderer the sole build target. Added browser audio unlock on the title screen Start press and desktop-browser smoke checks.
- #51. Clarified HUD recovery text and input glyph ties, aligned results time with the HUD clock, and specified the Retry delay and win-panel placement.
- #65 (QA-61-2). Documented Ozzie’s folded-ear and curl-seam tints, which define those details while keeping the coat visually white.
- #73 (QA-63-2). Aligned §4’s input glyph tie-break rule with the input glyph decision in Decisions for Development.
