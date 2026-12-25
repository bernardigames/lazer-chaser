# Lazer Chaser · Living room art

[Ozzie](./_previews/ozzie.png) · [Nine actions](./_previews/actions.png) · [Opening leap](./_previews/living_room.png) · [Furniture](./_previews/furniture.png) · [Small props](./_previews/details.png)

GLB 2.0, one unit per meter, Godot +Y up and −Z forward. Each imported scene has a root and an art child named after the file stem. Keep the accompanying Godot 4.8 `.glb.import` settings for embedded images, predictable names and clip loops. Rotate the couch and north chair 180° around Y. Geometry is visual only. Use the [GDD](../../docs/design/GDD_3D.md) volumes for collision.

| File | Width × depth × height (m) | Triangles | Origin and integration |
|---|---|---:|---|
| ozzie.glb | 0.40 × 0.86 × 0.58 | 31,484 | Paw plane, see rig below |
| floor_tile.glb | 0.50 × 0.50 × 0.02 | 12 | Top center, rotate in quarter turns |
| rug.glb | 3.60 × 2.80 × 0.01 | 76 | Top center, place at Y 0.003 |
| wall.glb | 1.00 × 0.10 × 3.20 | 36 | Base, repeat with skirting facing inward |
| window.glb | 3.00 × 0.16 × 1.95 | 2,732 | Sill center at Y 0.85, turn drapes into room |
| couch_teal.glb | 3.00 × 1.20 × 0.84 | 7,928 | Base, Back fades independently of Seat_1 through Seat_3 |
| throw_pillow.glb | 0.42 × 0.24 × 0.40 | 1,096 | Center at Y 0.66 on couch, turn 180° for linen reverse |
| coffee_table.glb | 2.00 × 1.10 × 0.54 | 1,336 | Base, Top above 0.42, Leg_1 through Leg_4 |
| side_table.glb | 0.66 × 0.66 × 0.70 | 1,076 | Base, solid walnut cabinet |
| dining_table.glb | 2.10 × 1.30 × 0.78 | 1,828 | Base, Top above 0.64, Leg_1 through Leg_4 |
| dining_chair.glb | 0.80 × 0.70 × 1.00 | 1,536 | Base, Seat from 0.36 to 0.46, separate Back |
| blanket_pile.glb | 1.50 × 1.20 × 0.28 | 3,836 | Base, compress both folds together on rebound |
| ottoman.glb | 1.10 × 0.90 × 0.44 | 1,348 | Base, scale art vertically on impact |
| tote_red.glb | 0.60 × 0.44 × 0.62 | 1,452 | Base, handles above 0.48 are decorative |
| croc_white.glb | 0.15 × 0.32 × 0.13 | 1,194 | Center at Y 0.065, instance twice with ±12° splay |
| bone_toy.glb | 0.32 × 0.13 × 0.10 | 696 | Center at Y 0.05, loose toy |
| biscuit.glb | 0.22 × 0.08 × 0.12 | 372 | Center at Y 0.21 for hover, spin around Y |

## Ozzie

Find `AnimationPlayer` directly under the imported root. The skeleton is at `ozzie/OzzieRig/Skeleton3D` relative to that root, with skinned mesh `Ozzie_Coat`. Use bone attachments for `NoseMarker`, `Marker_Fore_L`, `Marker_Fore_R`, `Marker_Hind_L`, `Marker_Hind_R`. The nose rests at Z −0.43. The rig includes Head, Jaw, Ear_L, Ear_R, Tail and Plume.

The [action sheet](./_previews/actions.png) reads left to right in these rows. All clips are in place at 30 fps. The controller owns translation, jump height, cadence and blending.

| First | Second | Third |
|---|---|---|
| idle_pant · 2 s loop | run · 0.40 s loop | scamper_low · 0.333 s loop |
| jump · 0.20 s | air · 0.60 s loop | land · 0.233 s |
| skid · 0.333 s | pounce · 0.20 s | belly_flop · 1.50 s |

Blend to scamper_low within 0.10 s. The complete low loop measures at most 0.297 m high and 0.399 m wide. Fur and ears extend beyond rest bounds during leaps. Use low movement under cover even when pouncing. Mirror skid for the opposite turn. The last clip settles into a prone pant.

## Rebuild

Run from the game repository with Blender 5.3.1. Keep the import settings beside regenerated binaries. The texture builder uses Blender's bundled NumPy. The previews use Cycles and reimport the exported models. The small-prop sheet enlarges some pieces for inspection.

```sh
for step in ozzie room check_pose preview; do
    blender --background --factory-startup --python-exit-code 1 --python "tools/blender/$step.py" || exit 1
done
```
