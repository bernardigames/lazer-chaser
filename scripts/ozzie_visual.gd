extends Node2D
## Ozzie seen from overhead, drawn facing right and centered on his torso. The
## node is rotated to his facing. Every pose is cosmetic: collision and scoring
## never read it.
##
## Tufts and paws are circles stored as (x, y, radius).

## WIN is the belly flop. Braking squats automatically during RUN.
enum Pose { RUN, STRETCH, SPLAY, WIN }

const FUR_COLOR: Color = Color("#FFF8EF")
const MUZZLE_COLOR: Color = Color("#D9AF93")
const FACE_COLOR: Color = Color("#251A1A")
const OUTLINE_COLOR: Color = Color("#33251F")
## Soft creases between curls, so the coat still reads as white.
const CURL_COLOR: Color = Color("#D6C8BC")
## Folded ears are slightly darker than the coat, so they show against it.
const EAR_COLOR: Color = Color("#E6D8CA")
const SHADOW_COLOR: Color = Color(0.2, 0.145, 0.12, 0.16)
const OUTLINE_WIDTH: float = 2.0
const BRAKE_ACTION: StringName = &"action_secondary"

const BODY_CENTER: Vector2 = Vector2(-5, 0)
const BODY_RING: Vector2 = Vector2(7.5, 6)
const BODY_TUFTS: int = 9
const BODY_TUFT_RADIUS: float = 4.2
const HEAD_CENTER: Vector2 = Vector2(8, 0)
const HEAD_RING: Vector2 = Vector2(5, 5.8)
const HEAD_TUFTS: int = 9
const HEAD_TUFT_RADIUS: float = 3.3
const TAIL_BASE: Vector2 = Vector2(-14, 0)
## The plume relative to its base: up from the rump, then curled over his back.
const CURLED_TAIL: Array[Vector3] = [
	Vector3(-2, 1, 2.6), Vector3(-1.5, -2.5, 3), Vector3(1.5, -5, 3.2), Vector3(5.5, -4.5, 3.2),
	Vector3(8, -1.5, 2.4),
]
const STREAMING_TAIL: Array[Vector3] = [
	Vector3(-1, 0, 3), Vector3(-4, -1, 3.4), Vector3(-8, 0, 3.2), Vector3(-11, 1.5, 2.2),
]
## Curl marks on the coat, relative to the torso center.
const CURLS: Array[Vector2] = [
	Vector2(-4, 5), Vector2(1, 6.5), Vector2(4, 2.5), Vector2(-1, 2), Vector2(3, -6),
]
## Paws as front left, front right, rear left, rear right.
const PAWS: Dictionary[Pose, Array] = {
	Pose.RUN: [
		Vector3(6, -10, 3), Vector3(6, 10, 3), Vector3(-10, -11, 3), Vector3(-10, 11, 3),
	],
	Pose.STRETCH: [
		Vector3(20, -7, 3), Vector3(20, 7, 3), Vector3(-19, -6, 3), Vector3(-19, 6, 3),
	],
	Pose.SPLAY: [
		Vector3(8, -15, 3.6), Vector3(8, 15, 3.6), Vector3(-13, -15, 3.6), Vector3(-13, 15, 3.6),
	],
	Pose.WIN: [
		Vector3(15, -10, 3.4), Vector3(15, 10, 3.4), Vector3(-19, -9, 3.4), Vector3(-19, 9, 3.4),
	],
}
## Torso length along the facing, and width across it.
const POSE_SCALES: Dictionary[Pose, Vector2] = {
	Pose.RUN: Vector2.ONE,
	Pose.STRETCH: Vector2(1.3, 0.8),
	Pose.SPLAY: Vector2(0.95, 1.1),
	Pose.WIN: Vector2(1.1, 1.2),
}
const SQUAT_SCALE: Vector2 = Vector2(0.85, 1.12)
const HEAD_SHIFTS: Dictionary[Pose, float] = {
	Pose.RUN: 0.0, Pose.STRETCH: 4.0, Pose.SPLAY: -1.0, Pose.WIN: 1.0,
}

## Speed at which the gait reaches its full stride.
const FULL_STRIDE_SPEED: float = 225.0
const STRIDE_LENGTH: float = 3.5
## Stride phase in radians per pixel traveled.
const STRIDE_RATE: float = 0.09
const BOB_SCALE: float = 0.04
const IDLE_WAG_RATE: float = 5.0
const RUN_WAG_RATE: float = 16.0
const WIN_WAG_RATE: float = 22.0
const WAG_ANGLE: float = 0.22

var pose: Pose = Pose.RUN:
	set(value):
		if value == pose:
			return
		pose = value
		queue_redraw()

## Speed in px/s that drives the gait and wag. Follows a CharacterBody2D parent.
var speed: float = 0.0
var is_squatting: bool = false

var _stride_phase: float = 0.0
var _wag_phase: float = 0.0


func _process(delta: float) -> void:
	var body: CharacterBody2D = get_parent() as CharacterBody2D
	if body != null:
		speed = body.velocity.length()
		is_squatting = (
			pose == Pose.RUN and _can_brake(body) and Input.is_action_pressed(BRAKE_ACTION)
		)
	advance(delta)


## Moves the gait and tail wag on by `delta` seconds.
func advance(delta: float) -> void:
	_stride_phase = fposmod(_stride_phase + speed * STRIDE_RATE * delta, TAU)
	var wag_rate: float = lerpf(IDLE_WAG_RATE, RUN_WAG_RATE, _stride_strength())
	if pose == Pose.WIN:
		wag_rate = WIN_WAG_RATE
	_wag_phase = fposmod(_wag_phase + wag_rate * delta, TAU)
	queue_redraw()


## Bounds of the outlined silhouette in local space, without the shadow.
func get_silhouette_bounds() -> Rect2:
	var bounds: Rect2 = Rect2(BODY_CENTER, Vector2.ZERO)
	for tufts: Array[Vector3] in [_paws(), _body(), _ears(), _head(), _tail()]:
		for tuft: Vector3 in tufts:
			var reach: Vector2 = Vector2.ONE * (tuft.z + OUTLINE_WIDTH)
			bounds = bounds.merge(Rect2(Vector2(tuft.x, tuft.y) - reach, reach * 2.0))
	return bounds


func _draw() -> void:
	var paws: Array[Vector3] = _paws()
	var body: Array[Vector3] = _body()
	var ears: Array[Vector3] = _ears()
	var head: Array[Vector3] = _head()
	var tail: Array[Vector3] = _tail()

	_draw_shadow()
	# One dark pass under everything gives a continuous outline.
	for tufts: Array[Vector3] in [paws, body, ears, head, tail]:
		_draw_circles(tufts, OUTLINE_COLOR, OUTLINE_WIDTH)
	_draw_fur(paws)
	_draw_fur(body)
	_draw_curls()
	_draw_fur(head)
	_draw_ears(ears)
	_draw_face()
	# The plume curls up over his back, so it is drawn last, with its own thin
	# outline to show against the coat.
	_draw_circles(tail, OUTLINE_COLOR, 0.9)
	_draw_fur(tail)


## Ozzie ignores Brake while halted or lunging. Untyped access, because ozzie.gd
## already preloads this script.
func _can_brake(ozzie: Variant) -> bool:
	return not ozzie.is_halted and not ozzie.is_lunging()


func _stride_strength() -> float:
	return clampf(speed / FULL_STRIDE_SPEED, 0.0, 1.0)


func _body_scale() -> Vector2:
	var body_scale: Vector2 = SQUAT_SCALE if is_squatting else POSE_SCALES[pose]
	if pose == Pose.RUN:
		# Twice per stride: longer and narrower, then shorter and wider.
		var bob: float = sin(_stride_phase * 2.0) * BOB_SCALE * _stride_strength()
		body_scale += Vector2(bob, -bob)
	return body_scale


func _head_center() -> Vector2:
	var shift: float = -1.5 if is_squatting else HEAD_SHIFTS[pose]
	if pose == Pose.RUN:
		shift += sin(_stride_phase * 2.0) * 0.7 * _stride_strength()
	return HEAD_CENTER + Vector2(shift, 0)


func _paws() -> Array[Vector3]:
	var paws: Array[Vector3] = []
	paws.assign(PAWS[pose])
	if pose != Pose.RUN:
		return paws
	var swing: float = sin(_stride_phase) * STRIDE_LENGTH * _stride_strength()
	for index: int in paws.size():
		# Diagonal pairs move together.
		paws[index].x += swing if index == 0 or index == 3 else -swing
		if is_squatting:
			paws[index].x += 3.0
			paws[index].y += signf(paws[index].y) * 1.5
	return paws


func _body() -> Array[Vector3]:
	return _scallops(BODY_CENTER, BODY_RING * _body_scale(), BODY_TUFTS, BODY_TUFT_RADIUS)


func _head() -> Array[Vector3]:
	var center: Vector2 = _head_center()
	var tufts: Array[Vector3] = _scallops(center, HEAD_RING, HEAD_TUFTS, HEAD_TUFT_RADIUS)
	tufts.append(Vector3(center.x + 7.0, 0, 3.8))
	return tufts


## Each folded ear is a flap from its root to a tip that flops with the pose.
func _ears() -> Array[Vector3]:
	var tip: Vector2 = Vector2(-4, 2.5)
	match pose:
		Pose.STRETCH:
			tip = Vector2(-6.5, 0)
		Pose.SPLAY:
			tip = Vector2(1, 5)
		Pose.WIN:
			tip = Vector2(-2, 4)
	var root: Vector2 = _head_center() + Vector2(-1, 6.5)
	var ears: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		for along: float in [0.0, 0.35, 0.7, 1.0]:
			var spot: Vector2 = root + tip * along
			ears.append(Vector3(spot.x, spot.y * side, lerpf(1.9, 2.5, along)))
	return ears


func _tail() -> Array[Vector3]:
	var shape: Array[Vector3] = STREAMING_TAIL if pose == Pose.STRETCH else CURLED_TAIL
	var wag: float = sin(_wag_phase) * WAG_ANGLE
	if pose == Pose.SPLAY:
		# Flopped to one side.
		wag -= 1.1
	var tufts: Array[Vector3] = []
	for tuft: Vector3 in shape:
		var spot: Vector2 = TAIL_BASE + Vector2(tuft.x, tuft.y).rotated(wag)
		tufts.append(Vector3(spot.x, spot.y, tuft.z))
	return tufts


## A ring of tufts around a core that fills the middle.
func _scallops(center: Vector2, ring: Vector2, count: int, radius: float) -> Array[Vector3]:
	var tufts: Array[Vector3] = [Vector3(center.x, center.y, minf(ring.x, ring.y) + 1.5)]
	for index: int in count:
		var spot: Vector2 = center + Vector2.from_angle(TAU * index / count) * ring
		tufts.append(Vector3(spot.x, spot.y, radius))
	return tufts


func _draw_shadow() -> void:
	# Always below him on screen, whichever way he faces.
	var offset: Vector2 = Vector2(0, 4).rotated(-global_rotation)
	var length: float = _body_scale().x * 1.35
	for radius: float in [15.0, 13.0]:
		draw_set_transform(offset, 0.0, Vector2(length, 1.0))
		draw_circle(Vector2.ZERO, radius, SHADOW_COLOR)
	draw_set_transform(Vector2.ZERO)


## White fur with a thin soft rim that separates overlapping parts.
func _draw_fur(tufts: Array[Vector3]) -> void:
	_draw_circles(tufts, CURL_COLOR, 0.0)
	_draw_circles(tufts, FUR_COLOR, -0.9)


func _draw_curls() -> void:
	for index: int in CURLS.size():
		var spot: Vector2 = BODY_CENTER + CURLS[index] * _body_scale()
		var start: float = index * 2.1
		draw_arc(spot, 1.7, start, start + 4.0, 10, CURL_COLOR, 0.9)


func _draw_ears(ears: Array[Vector3]) -> void:
	_draw_circles(ears, OUTLINE_COLOR, 0.9)
	_draw_circles(ears, EAR_COLOR, 0.0)


func _draw_face() -> void:
	var center: Vector2 = _head_center()
	draw_circle(center + Vector2(7.2, 0), 3.4, MUZZLE_COLOR)
	draw_circle(center + Vector2(9.6, 0), 2.1, FACE_COLOR)
	for side: float in [-1.0, 1.0]:
		var eye: Vector2 = center + Vector2(3.4, 3.7 * side)
		match pose:
			Pose.WIN:
				# Happily closed.
				draw_arc(eye + Vector2(-1, 0), 1.8, -PI / 2.0, PI / 2.0, 8, FACE_COLOR, 1.3)
			Pose.SPLAY:
				# Squeezed shut.
				draw_line(eye + Vector2(-1.6, -1.6), eye + Vector2(1.6, 1.6), FACE_COLOR, 1.3)
				draw_line(eye + Vector2(-1.6, 1.6), eye + Vector2(1.6, -1.6), FACE_COLOR, 1.3)
			_:
				draw_circle(eye, 1.7, FACE_COLOR)


func _draw_circles(circles: Array[Vector3], color: Color, growth: float) -> void:
	for circle: Vector3 in circles:
		draw_circle(Vector2(circle.x, circle.y), circle.z + growth, color)
