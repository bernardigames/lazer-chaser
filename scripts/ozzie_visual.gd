extends Node2D
## Placeholder Ozzie, drawn facing right and centered on his torso. The node is
## rotated to his facing. Final character art replaces this script.

enum Pose { RUN, STRETCH, SPLAY }

const FUR_COLOR: Color = Color("#FFF8EF")
const MUZZLE_COLOR: Color = Color("#D9AF93")
const FACE_COLOR: Color = Color("#251A1A")
const OUTLINE_COLOR: Color = Color("#33251F")
const OUTLINE_WIDTH: float = 2.0

## Fur tufts as (x, y, radius). Together they span about 42 × 34 px.
const TAIL: Array[Vector3] = [Vector3(-13, -2, 5), Vector3(-15, 3, 4), Vector3(-10, 4, 4)]
const BODY: Array[Vector3] = [
	Vector3(-3, -7, 8), Vector3(-3, 7, 8), Vector3(-6, 0, 9), Vector3(3, 0, 11),
]
const HEAD: Array[Vector3] = [Vector3(10, 0, 8), Vector3(7, -7, 4), Vector3(7, 7, 4)]
const MUZZLE: Vector3 = Vector3(14, 0, 4)
const NOSE: Vector3 = Vector3(17.5, 0, 2.5)
const EYES: Array[Vector3] = [Vector3(11, -4, 1.5), Vector3(11, 4, 1.5)]
const SPLAYED_PAWS: Array[Vector3] = [
	Vector3(9, -14, 4), Vector3(9, 14, 4), Vector3(-10, -14, 4), Vector3(-10, 14, 4),
]
## Length along the facing, and width across it.
const POSE_SCALES: Dictionary[Pose, Vector2] = {
	Pose.RUN: Vector2.ONE,
	Pose.STRETCH: Vector2(1.3, 0.8),
	Pose.SPLAY: Vector2(0.9, 1.1),
}

var pose: Pose = Pose.RUN:
	set(value):
		if value == pose:
			return
		pose = value
		scale = POSE_SCALES[pose]
		queue_redraw()


func _draw() -> void:
	if pose == Pose.SPLAY:
		_draw_tufts(SPLAYED_PAWS)
	_draw_tufts(BODY)
	_draw_tufts(HEAD)
	# The plume curls up over his back, so it is drawn last.
	_draw_tufts(TAIL)
	_draw_spot(MUZZLE, MUZZLE_COLOR)
	_draw_spot(NOSE, FACE_COLOR)
	for eye: Vector3 in EYES:
		_draw_spot(eye, FACE_COLOR)


func _draw_tufts(tufts: Array[Vector3]) -> void:
	for tuft: Vector3 in tufts:
		_draw_spot(tuft + Vector3(0, 0, OUTLINE_WIDTH), OUTLINE_COLOR)
	for tuft: Vector3 in tufts:
		_draw_spot(tuft, FUR_COLOR)


func _draw_spot(spot: Vector3, color: Color) -> void:
	draw_circle(Vector2(spot.x, spot.y), spot.z, color)
