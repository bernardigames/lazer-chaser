# Lazer Chaser | The chase is the game

**Milestone 1 · Design #88 · Clara Lindqvist**  
Godot 4.8 · Forward+ desktop · Blender 5.3.1 · One living room, one dog, 60 seconds

**The moment to build first.** Ozzie springs off the teal seat, ears flying. The red dot waits in a patch of sunlight. Just as his paws come down it shoots under the coffee table. He folds low, bursts out the other side and skids around a red bag. The dot trembles. One more pounce and a shower of sparks escapes between his toes. *ALMOST!* The next turn has already begun.

Use [Option C](../../assets/concepts/concept_c_stylized_3d.png) for the opening composition, materials and corner HUD. Pull back for play. The [concept manifest](../../assets/concepts/README.md) defines the palette. This document supersedes the prototype rules for the 3D build. Success means keeping up, improvising shortcuts and making a mess. Every run finishes happily.

## 1 · A run from nose to tail

- **Ready.** Live room, Ozzie crouched on the middle cushion, laser ticking on tile. “Lazer Chaser” and “Press Space / A to chase” above the clear floor. Start pulls the camera back over 0.6 s and queues the first couch leap toward the dot. Begin timing at takeoff. Cap this first leap at 2.8 m/s until touchdown (about 1.55 m of travel), then restore normal acceleration. First-use prompts appear beside the next obstacle and disappear on use.
- **0–15 s.** Give the player the sunlit landing, a straight tunnel and a broad curve. First tease on clear floor. Let a player who takes the tabletop route keep the lead.
- **15–45 s.** Alternate the couch circuit with dining weaves, blanket rebounds and changes of direction. Offer a biscuit just off the obvious line. A good chase earns a rush of rainbow pawprints.
- **45–60 s.** Shorten the links between moves. Give a final open-floor tease with 2 s left, even on a low score. No ticking alarm.
- **Time!** Bank points on the tick. Let the current jump land or finish clearing the tunnel, then settle the dot into a little heart of sparkles. Ozzie belly-flops, tail sweeping, and pants proudly. Allow a wide shot of the scattered shoes. Show score, personal best, longest hot streak, favorite trick by count and Zoomies bursts. Save best score locally after each run. A fresh Space / A press immediately resets props, score, meter, route history and clock for the opening leap. Pause with Esc / Start freezes all timers and offers Resume or Restart.

### Follow the dot

| Action | Keyboard / mouse | Gamepad | Feel |
|---|---|---|---|
| Run | WASD or arrows | Left stick | Screen up follows camera forward projected onto the floor. Normalize diagonals, preserve analog speed. |
| Jump / vault | Space | A | One press, full arc. Hold direction to carry through or release to land on a cushion. |
| Duck / slide | Shift or Ctrl | B | Hold to scamper. At speed start with a 0.32 s skid, retaining steering. |
| Pounce | E or left click | X | Burst along input, default toward the dot. No mouse aiming required. |

Reach 4.5 m/s in 0.18 s. On release settle within 0.20 s. Turn the paws immediately, let the rump swing wide for 0.15 s on sharp reversals. Keep collision centered. A turn of at least 65° within 0.45 s above 2.8 m/s gives a squeak and a small dust fan. No brake input.

Buffer jump for 0.15 s, allow 0.12 s after leaving an edge. Feet rise 1.00 m with 8 m/s launch and 32 m/s² gravity. Same-level airtime 0.50 s, full-speed range 2.25 m. Keep air steering. When jumping into a marked lip, guide takeoff to roughly 1.05 m before the edge at full speed. For late presses within 0.75 m, lift paws alongside the face before carrying over the lip. Require clear overhead and landing space. Keep short hops onto furniture possible by easing forward speed near the chosen landing. Blanket landing adds one automatic 0.65 m rebound, steerable, rearmed after leaving the pile. A buffered jump replaces it with the full arc.

**Forgiving tunnels.** Sweep 0.85 m ahead along movement. At a low entrance with a clear path and heading within 40° of its axis, lower the body in 0.10 s and bias up to 0.12 m toward the opening. At other angles, auto-fold before head contact whenever the low body fits. A deliberate jump with room to vault takes priority. Slide along rounded leg corners on glancing contact. Keep paws planted when resizing, stay low until the full standing volume clears, and suppress jumps into undersides. Manual duck lets players line up earlier. Both methods earn equal credit.

### Chase Flow and ZOOMIES

1. **Hot trail.** Measure distance along the recent traversable laser path to its tip, allowing shortcuts via a clear direct line. Within 3.0 m while moving above 1 m/s, earn 10 points and 4 meter units per second. Keep fractional credit internally. Accumulate hot seconds for the streak. Outside the band pause earnings, retain streak and combo for 1.5 s, then reset both. Keep earned meter. Freeze grace during a tease.
2. **Tricks.** Award 50 points and 12 meter on a completed traversal. OVER requires landing on a marked top or clearing its far edge in flight (*Couch Leap!*, *Pillow Hop!*, *Table Hop!*, *Stool Vault!*, *Blanket Bounce!*). UNDER requires entering and exiting opposite sides below a top (*Under the Table!*, *Chair Dash!*). AROUND requires a qualifying skid sweeping at least 60° around a tagged obstacle within 0.85 m of its edge (*Tight Drift!*). Accept alternate lines. One award per obstacle per pass, rearm after moving 1 m clear for 2 s. A flight crossing several overlapping tags pays once, favor the featured prop.
3. **Chain.** Start at ×1. Each trick of a different family from the previous trick within 4 s raises combo by one before payout, capped at ×5. Same-family moves refresh the window. After 4 s without a trick or successful pounce return to ×1 and clear family history. Multiply points only. A complete OVER → UNDER → AROUND chain gives an extra 10 meter and three paw flashes.
4. **Almost!** A double pulse and click signal a tease. Pounce travels up to 1.35 m over 0.20 s, with a 0.75 s cooldown. Sweep against solids, preserve duck under cover, steer at most 25° toward a visible tease. If the swept nose passes within 0.45 m of the dot during the tease or 0.15 s afterward, the dot slips away with gold-red sparks. Add one combo level, refresh its timer, award 75 multiplied points and 15 meter once per tease. Ordinary near passes trigger *So Close!* once per approach, with no penalty or forced stop. Misses flow straight back into running.
5. **Zoomies!** At 100 units automatically spend the bar over 5 s. Give +15% run speed, one extra score multiplier level above the current combo (up to ×6), rainbow prints, lifted ears and a music accent. No refill during the burst. Keep jump height, steering and assist timing predictable. Optional golden biscuits grant 15 meter each, once per run, and remain available during a burst until it ends.

## 2 · Living room blockout

Meters, Godot Y up. Floor center (0,0,0), interior X −6 to +6, Z −5 to +5, ceiling 3.2. North is −Z, east +X. Positions below are **(X,Z)** at base Y=0 unless stated. Sizes are **X × Z × Y** in world axes. Art can round corners within these volumes. Use a continuous floor collider. Cut away camera-facing walls visually, retain all boundaries.

```text
                 NORTH  −Z                         schematic
       ┌───────────────────────────────────────────────┐
       │             rear landing lane     WINDOW      │
       │ side    [  TEAL COUCH  ]  tote   shoes        │
       │             ↓ spawn                   chair   │
       │             ↓ sunlight                  ↓     │
  −X   │         [ coffee ]       open     [ dining ]  │ +X
       │          · rug ·         turn           ↓     │
       │ blanket       bone                  chair     │
       │                      stool                    │
       │               south return                    │
       └───────────────────────────────────────────────┘
                  SOUTH  +Z / camera side
```

| Instance | Center | Size | Play surface or clearance |
|---|---|---|---|
| Couch facing south | (−2,−3.1) | 3.00 × 1.20 × 0.84 | Seat Y 0.46, arms 0.65, rear 0.20 deep backrest 0.84. Arms each 0.20 wide. Spawn (−2,−3.0) on seat. |
| Three throw pillows | (−3.0,−3.22), (−1.36,−3.24), (−0.98,−3.12) | 0.42 × 0.24 × 0.40 each | Base Y 0.46. Soft trigger for hopping, tip away on impact. |
| Walnut side table | (−4.62,−3.10) | 0.66 × 0.66 × 0.70 | Solid cabinet. Leave the 0.79 gap to couch open as a shortcut. |
| Open coffee table | (−2,−0.10) | 2.00 × 1.10 × 0.54 | Underside 0.42, four 0.10 square legs flush at corners. Clear spans 1.80 × 0.90. |
| Rug | (−2,0.10) | 3.60 × 2.80 × 0.01 | Visual only, flush top Y 0. Offset render surface 0.003 m above tile to avoid flicker. |
| Red tote | (0.55,−2.65) | 0.60 × 0.44 × 0.62 | Solid rounded bag to 0.48, straps visual only. |
| White Crocs | (2.03,−3.50), (2.33,−3.44) | 0.15 × 0.32 × 0.13 each | Loose pair, splay by ±12°. |
| Dining table | (3.60,0) | 2.10 × 1.30 × 0.78 | Underside 0.64, four 0.10 square corner legs. Clear spans 1.90 × 1.10. |
| Chairs facing table | (3.60,±1.65) | 0.80 × 0.70 × 1.00 each | Seat top 0.46, underside 0.36. Four 0.07 square corner legs, open 0.66 × 0.56. No low rails. |
| Blanket pile | (−4,2.60) | 1.50 × 1.20 × 0.28 | Soft sloped rim to springy center. |
| Ottoman | (0.20,2.85) | 1.10 × 0.90 × 0.44 | Flat landing, beveled sides. |
| Squeaky bone | (−1.90,2.05) | 0.32 × 0.13 × 0.10 | Loose, spins when nudged. |
| Window with curtains | (2.50,−5) | 3.00 × 0.16 × 1.95 | Sill Y 0.85, recess outward. |
| Optional biscuits | (−4.85,0), (4.90,2.80) | 0.22 × 0.08 × 0.12 each | Hover base Y 0.15, pickup radius 0.40. |

**Fit contract.** Ozzie’s visual length is 0.86 m. Use a rounded upright body 0.40 m across, 0.58 standing and 0.30 ducked, compressed width 0.40 throughout. Fold ears and tail into the low pose. Coffee and chair clearances leave 0.12 and 0.06 m above ducked fur. Dining alone allows standing with 0.06 m spare, keep the low gait through the paired chairs. Centerline X 3.60 passes all three. The narrowest chair span leaves 0.08 m each side, so route along Z through the wider 0.66 opening. Treat the 0.65 m chair-to-table gaps as connectors, never turn targets.

Keep ordinary drift lanes ≥1.0 m wide. Rear couch lane 1.30, west of side table 1.05, couch front to coffee 1.85, east of dining 1.35, west of blanket 1.25, south of stool 1.70. Leave the narrow side-table shortcut open and unmarked. Swept motion and soft props must preserve these paths. On a bad spawn or persistent overlap return to the last clear floor position with streak grace.

## 3 · The laser as playmate

Build a small graph of **approach, crossing, exit** markers on the blockout. Give each crossing a family, support height, allowed directions and clear approach area. Author both directions where safe. Link nearby exits to visible approaches across clear floor. Use straight segments inside tunnels, eased bends on open ground. Validate the dog’s swept width and headroom along each link. Check airborne clearance separately for vaults. The laser can climb a face that Ozzie jumps.

**Starter routes** use (X,Z) with surface height from the map. These are interchangeable pieces. Only the first departure is fixed.

- **Sunbeam.** Seat → (−2,−1.45) → coffee entrance (−2,−0.85) → exit (−2,0.75). If Ozzie jumps, skim up the near face and across the top to the same exit. Stretch east to (0.55,0.80), then north to (0.55,−1.85). Curl around the tote via (1.35,−2.65) to (0.55,−3.45). Mirror the curve if approaching from the other side.
- **Dining dash.** From the tote take (2.60,−2.95) → (3.60,−2.80) → (3.60,2.80) through both chairs and table. If the player cuts out sideways, switch at table center toward (5.25,0) and hook around the southeast leg. Never ask for a sideways turn beneath a chair.
- **Soft landing.** From (2,2.85) cross the stool to (−1.45,2.85), spring off the blanket at (−4,2.60), then run north along X −4.55. Bend around the south and west of the side table via (−4.62,−2.15), (−5.48,−3.10), (−4.62,−4.12). Turn down the rear lane to (−2,−4.35), vault the couch back and dive toward the rug. For a gentler return approach the seat from the front instead.

### Decisions in motion

- **Choose.** At each exit prefer the next family in OVER → UNDER → AROUND, then a fresh prop close to Ozzie’s heading. Randomly choose among the best two safe links, excluding the last two crossings when possible. If he takes a shortcut, intercept his new heading at a reachable exit. Commit through the crossing once within 1.2 m of its entrance. Give roughly 1 s of visible approach before a new jump or tight turn.
- **Lead.** Target 2.1 m ahead along the route. Start at Ozzie’s forward speed plus 2 times the gap shortfall in meters per second, easing changes over 0.20 s. Clamp between 0.6 and 5.6 m/s initially. Raise the cap by up to 0.6 with run progress and 0.6 with meter fraction (full during Zoomies). At less than 0.7 m dart toward the next safe marker. Above 3.5 m abandon the next challenge, circle within a 0.35 m patch and drift back into view. If Ozzie stops or turns away for 1 s, coax him from clear floor nearby. Never teleport across furniture or penalize a detour.
- **Tease.** Every 6–8 s early, 4–6 s at high energy, look for clear floor 1.0–1.5 m ahead with room to escape. Wiggle for 0.45 s, shorten to 0.35 s late. On pounce or timeout flick away along a validated exit. Occasionally climb a visible wall to Y 0.35, trace a small hook and drop to the same lane. Keep walls out of pounce checks and required paths.
- **Project.** Sample the intended surface by layer and normal. Traverse connected faces at edges, selecting floor explicitly under tables. Place a 0.09 m white-hot disc 0.005 m above the surface, magenta-red halo 0.24 m, thin diagonal translucent beam from upper screen right and a short fading trail. Clip the beam at obstructions, resume as a short grazing glint under cover. Preserve the dot against the red tote with an ivory outer ring. Use emissive art with restrained glow, no moving shadow light.

### Camera and legibility

Perspective follow from the south, slightly east, 12° yaw off south, 38° downward pitch, 48° vertical field of view, starting distance 6.4 m. Fixed yaw. Aim 35% from Ozzie toward the laser, capped at 1.25 m of lead, plus 0.30 m above ground. Ease horizontal follow over 0.14 s, filter out most jump height. Widen to 8.5 m as needed to keep both subjects inside the middle 80% of the frame, including near walls. Pull back 4% on a leap and 8% for Zoomies. Use one small 0.08 s landing nudge, no continuous shake.

Fade an intervening tabletop, seat or couch back to a faint stippled silhouette when it hides either subject. Keep legs, ground shadows and the exit readable. Restore over 0.18 s once clear. Reduced motion removes nudges, speed zoom and long trails. Retain framing, pulse rings, text and audio cues.

## 4 · Art and production manifest

**Look through Ozzie’s eyes first.** Match the [portrait](../../assets/pup-portrait.png) for the pink-tan nose, bangs and dark eyes, [side](../../assets/reference/ozzie_side.jpg) for the plume curling over his back, [top](../../assets/reference/ozzie_top.jpg) for the long torso and [front](../../assets/reference/ozzie_front.jpg) for short paws and scale beside the tote. Sculpt overlapping ivory curl clusters with apricot recesses, folded floppy ears, a dark mouth and bright eye catches. Keep the nose and eyes visible at gameplay distance. Animate the ears trailing at takeoff and the tail catching up on turns.

Honey light #FFE7B8 enters from the northeast window toward the couch landing. Use one shadowed directional sun, broad warm ambient fill, soft contact shading and a faint tapered shaft with sparse dust. Break up 0.50 m sandstone tiles #C79B74 with subtle mottling and shallow grout. Contrast chunky teal #529190 stitched cushions, walnut #6A4834 legs, woven diamond pillows, faded burgundy rug border and rumpled cream/peach blanket. Keep the red #DD3B2C tote matte with cobalt #2A5CA8 loops. Reserve peak brightness for the #FF3B4E dot. Favor broad bevel highlights, shared rough materials and painted variation. Avoid strand fur, simulated cloth and full-room volumetrics.

**Export contract.** Each row is one file in `game/assets/models/`. Dimensions are imported local width × depth × height in meters. Triangle caps are per instance after triangulation. Apply scale and rotation, export at unit scale, verify Y up and local forward −Z in Godot. Rotate the couch and north chair 180° to face south. Use base-center origins for architecture and furniture, geometric centers for moving props and pickups (add half height to map base), paw-plane center for Ozzie. Window origin centered on sill. Parent art under gameplay roots. Author simple collision separately from visual meshes. Name roots by file stem, movable parts descriptively, clips exactly as below.

| GLB | Dimensions | Max triangles | Art / motion |
|---|---|---:|---|
| `ozzie.glb` | 0.40 × 0.86 × 0.58 | 32,000 | One rig, jaw, ears, tail chain, paw and nose markers |
| `floor_tile.glb` | 0.50 × 0.50 × 0.02 | 24 | Base Y −0.02, top at Y 0, batch 24 × 20, vary UV orientation |
| `rug.glb` | 3.60 × 2.80 × 0.01 | 80 | Base Y −0.01, top at Y 0, woven border, no collision |
| `wall.glb` | 1.00 × 0.10 × 3.20 | 48 | Repeat or resize panels around window opening |
| `window.glb` | 3.00 × 0.16 × 1.95 | 3,000 | Frame, sill, curtains, bright exterior card |
| `couch_teal.glb` | 3.00 × 1.20 × 0.84 | 10,000 | Three seat pads, separate back for fade |
| `throw_pillow.glb` | 0.42 × 0.24 × 0.40 | 1,200 | Plain and patterned material variants |
| `coffee_table.glb` | 2.00 × 1.10 × 0.54 | 2,000 | Separate top and four legs |
| `side_table.glb` | 0.66 × 0.66 × 0.70 | 1,600 | Rounded cabinet with wood trim |
| `dining_table.glb` | 2.10 × 1.30 × 0.78 | 2,500 | Separate top, turned legs |
| `dining_chair.glb` | 0.80 × 0.70 × 1.00 | 2,000 | Two instances, seat and back fade separately |
| `blanket_pile.glb` | 1.50 × 1.20 × 0.28 | 4,000 | Layered folds, squash on rebound |
| `ottoman.glb` | 1.10 × 0.90 × 0.44 | 1,800 | Stitched rim, brief compression |
| `tote_red.glb` | 0.60 × 0.44 × 0.62 | 1,800 | Blue handles and folded gussets |
| `croc_white.glb` | 0.15 × 0.32 × 0.13 | 1,200 | Two instances, painted vents, heel strap |
| `bone_toy.glb` | 0.32 × 0.13 × 0.10 | 800 | Butter yellow, squeaks on impact |
| `biscuit.glb` | 0.22 × 0.08 × 0.12 | 400 | Optional, golden bob and spin |

**Animation.** In-place looping `idle_pant`, `run`, `scamper_low` and `air`. One-shots `jump`, `land`, `skid`, `pounce` and `belly_flop` ending in a resting pant. Blend low within 0.10 s, sync foot contacts to speed, reuse jump for vaults, mirror skid by turn direction. Use the run with faster cadence for Zoomies. Keep root travel under player control.

**Mess without jams.** Six loose bodies (three pillows, two shoes, one bone) sleep until struck. Sweep a small contact zone around paws and flanks on jump, landing or skid. Apply outward tumble with capped lift and spin. Pillows flop, shoes clatter, bone spins. Collide with room geometry, exclude player blocking and route queries. Sleep when settled. Reset transforms and velocities on replay. Use one 2K coat atlas and shared 1K fabric, wood and clutter sheets as starting limits.

## 5 · Sound and screen

**Audio Designer.** Original playful 112 BPM, 4/4, 16-bar seamless loop with plucked strings, soft bass, hand percussion and a short answering woodwind phrase. Deliver matching dry base and synchronized Zoomies percussion layers as stereo 48 kHz Ogg loops. Keep both running in phase, lift the extra layer on the next beat and fade out over one beat. Let the finish cadence resolve under a proud little bark. Leave room for paw rhythm.

| Cue | Trigger and character |
|---|---|
| Paws | Alternate three dry tile taps on contacts, soften on rug, muted pat on upholstery. |
| Jump / land | Short spring boing, occasional delighted yip, cushion thump or tile patter on landing. |
| Under / around | Airy cloth whoosh on entry, short rubbery squeak on a tight turn. |
| Laser | Quiet positional hum following the tip, two crisp clicks for tease, tiny zip on escape. |
| Pounce / reward | Breath puff, bright two-note Almost chime on success, ascending ticks for chain and biscuit, single Zoomies flourish. |
| Clutter / finish | Padded bonk, hollow shoe clack, toy squeak. Happy pant loop and one bark at recap. |

Short mono 48 kHz WAV effects. Limit repeated prop sounds to one per body per 0.25 s. Prioritize the tease over bonks, duck music briefly under rewards, provide independent music and effects levels.

**HUD.** At the concept’s 1344 × 756 reference size inset 40 px. Upper left glossy cream pill about 330 × 82 px with outlined paw and cyan-to-gold-to-coral rainbow fill. Paw pulses at full, prints count down the burst. Upper right matching compact pill with luminous red dot and large rounded score, small ×combo and hot seconds just below. Keep the timer small at top center, gently enlarge for the last five seconds. Scale to safe margins at other sizes. Use walnut outlines, ivory numerals and icons alongside color.

Show one floating callout at a time, just above and beside Ozzie for 0.65 s, staying clear of the laser. Prioritize *ALMOST!* then *ZOOMIES!* then tricks. Use the same cream, softly beveled treatment on title and recap cards. Keep Ozzie’s face visible beside the card. Switch prompts on last input device. No persistent control legend, catch quota or lives.

## 6 · First playable and review

1. **Programmer** builds the measured room with primitives and tests the opening leap, both coffee routes and tote skid before connecting dining and the rear return. Then add reactive choices, scoring, camera fades, recap and replay.
2. **3D Artist** delivers Ozzie and the couch, tile, coffee table, window and tote first. Lock the sunlit leap against Option C, then replace the remaining blockout in place. **Audio Designer** delivers the chase bed, paw contacts, tease and Almost first, then surface variants and burst layer.
3. **Cut first if needed** are biscuits, extra sound variants and drifting dust. Preserve all three traversal families, the expressive dog, readable dot, six knockables and instant replay. One room only.

**QA play pass.** Capture the opening leap at 16:9. Look for separation between cream fur and honey tile, a readable nose and plume, visible beam and an uncluttered landing. Run both directions through each tunnel at normal and burst speed with and without manual duck. Release duck inside, jump near a lip, turn back mid-route, ignore the laser, and scatter every loose prop. Check that the dot returns, camera reveals the exit and no prop seals a lane. Verify a three-family chain from ×1 pays 50 + 100 + 150 trick points before trail earnings, then a successful tease pays 300 at ×4. Try a full minute without pouncing. The recap should still feel like a win. Replay twice and check fresh routes, reset physics and retained best score. Ask a first-time player which obstacle they want to try differently next run.
