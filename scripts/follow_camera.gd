extends Camera3D
## Fixed-yaw 3/4 follow camera from GDD_3D section 2. It looks a little toward
## the laser and pulls back far enough to keep both subjects on screen.

const YAW: float = deg_to_rad(12.0)
const PITCH: float = deg_to_rad(38.0)
const FIELD_OF_VIEW: float = 48.0
const BASE_DISTANCE: float = 6.4
const MAX_DISTANCE: float = 8.5
const LEAD_FRACTION: float = 0.35
const LEAD_LIMIT: float = 1.25
const AIM_HEIGHT: float = 0.30
const FOLLOW_TIME: float = 0.14
const SAFE_FRAME: float = 0.80
const START_BLEND: float = 0.6

## The title shot sits low and close, like the concept painting.
const TITLE_YAW: float = deg_to_rad(-24.0)
const TITLE_PITCH: float = deg_to_rad(23.0)
const TITLE_DISTANCE: float = 3.05
const TITLE_AIM: Vector3 = Vector3(-1.35, 0.50, -2.35)
const FINISH_PITCH: float = deg_to_rad(25.0)
const FINISH_DISTANCE: float = 2.9

enum Shot { TITLE, FOLLOW, FINISH }

var shot: Shot = Shot.TITLE
var reduced_motion: bool = false

var _subject: Node3D
var _focus: Vector3 = TITLE_AIM
var _ground: float = 0.0
var _yaw: float = TITLE_YAW
var _pitch: float = TITLE_PITCH
var _distance: float = TITLE_DISTANCE
var _blend: float = 1.0
var _blend_from: Vector4 = Vector4.ZERO
var _blend_focus: Vector3 = Vector3.ZERO
var _nudge: float = 0.0
var _pull: float = 1.0
var _drift: float = 0.0


func setup(subject: Node3D) -> void:
	_subject = subject
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fov = FIELD_OF_VIEW
	near = 0.1
	far = 60.0


## Camera-relative steering uses the play yaw at all times.
static func steer(input: Vector2) -> Vector3:
	return (Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, YAW)).limit_length(1.0)


func show_title(instant: bool = true) -> void:
	_change_shot(Shot.TITLE, instant)


func start_follow(instant: bool = false) -> void:
	_change_shot(Shot.FOLLOW, instant)


func show_finish() -> void:
	_change_shot(Shot.FINISH, false)


## The finish shot leans back toward the middle of the room, so a side wall
## never ends up between the camera and Ozzie.
func finish_yaw() -> float:
	return clampf(-_subject.global_position.x / 6.0, -1.0, 1.0) * deg_to_rad(32.0)


func landing_nudge() -> void:
	if not reduced_motion:
		_nudge = 1.0


func _change_shot(next: Shot, instant: bool) -> void:
	shot = next
	_blend = 1.0 if instant else 0.0
	_blend_from = Vector4(_yaw, _pitch, _distance, 0.0)
	_blend_focus = _focus
	if instant and _subject != null:
		_focus = _subject.global_position
		_ground = 0.0


## `airborne` and `zoomies` widen the shot slightly.
func follow(laser: Vector3, airborne: bool, zoomies: bool, delta: float) -> void:
	if _subject == null:
		return
	var at: Vector3 = _subject.get_global_transform_interpolated().origin
	_drift += delta
	_nudge = maxf(_nudge - delta / 0.16, 0.0)
	_blend = minf(_blend + delta / START_BLEND, 1.0)

	var wanted_yaw: float = YAW
	var wanted_pitch: float = PITCH
	var wanted_distance: float = BASE_DISTANCE
	var wanted_focus: Vector3 = at
	match shot:
		Shot.TITLE:
			wanted_yaw = TITLE_YAW + sin(_drift * 0.35) * 0.02
			wanted_pitch = TITLE_PITCH
			wanted_distance = TITLE_DISTANCE
			wanted_focus = TITLE_AIM
		Shot.FOLLOW:
			var lead: Vector3 = laser - at
			lead.y = 0.0
			wanted_focus = at + (lead * LEAD_FRACTION).limit_length(LEAD_LIMIT)
			# Ignore most of the jump, follow a little of the height gained.
			_ground = lerpf(_ground, clampf(at.y, 0.0, 0.8) * 0.35, minf(delta * 4.0, 1.0))
			wanted_focus.y = _ground + AIM_HEIGHT
			var pull: float = 1.0
			if not reduced_motion:
				pull += (0.04 if airborne else 0.0) + (0.08 if zoomies else 0.0)
			_pull = lerpf(_pull, pull, minf(delta * 6.0, 1.0))
			wanted_distance = _framing_distance(wanted_focus, at, laser) * _pull
		Shot.FINISH:
			wanted_yaw = finish_yaw() + sin(_drift * 0.4) * 0.05
			wanted_pitch = FINISH_PITCH
			wanted_distance = FINISH_DISTANCE
			wanted_focus = at + Vector3.UP * 0.25

	if _blend < 1.0:
		var ease_in: float = smoothstep(0.0, 1.0, _blend)
		_yaw = lerp_angle(_blend_from.x, wanted_yaw, ease_in)
		_pitch = lerpf(_blend_from.y, wanted_pitch, ease_in)
		_distance = lerpf(_blend_from.z, wanted_distance, ease_in)
		_focus = _blend_focus.lerp(wanted_focus, ease_in)
	else:
		_yaw = wanted_yaw
		_pitch = wanted_pitch
		_distance = lerpf(_distance, wanted_distance, 1.0 - exp(-delta * 4.5))
		_focus = _focus.lerp(wanted_focus, 1.0 - exp(-delta / FOLLOW_TIME))

	var basis_now: Basis = Basis.from_euler(Vector3(-_pitch, _yaw, 0.0))
	var dip: float = sin(_nudge * PI) * 0.08
	global_transform = Transform3D(
		basis_now, _focus + basis_now.z * _distance + Vector3.DOWN * dip
	)
	if shot == Shot.FINISH:
		# Slide the frame so the recap card has the right side.
		h_offset = lerpf(h_offset, 0.68, minf(delta * 4.0, 1.0))
	else:
		h_offset = lerpf(h_offset, 0.0, minf(delta * 8.0, 1.0))


## Smallest allowed distance that keeps both points in the middle of the view.
func _framing_distance(focus: Vector3, first: Vector3, second: Vector3) -> float:
	var view: Basis = Basis.from_euler(Vector3(-PITCH, YAW, 0.0))
	var tall: float = tan(deg_to_rad(FIELD_OF_VIEW) * 0.5) * SAFE_FRAME
	var size: Vector2 = get_viewport().get_visible_rect().size
	var wide: float = tall * (size.x / maxf(size.y, 1.0))
	var distance: float = BASE_DISTANCE
	for point: Vector3 in [first + Vector3.UP * 0.3, second]:
		var local: Vector3 = (point - focus) * view
		distance = maxf(distance, absf(local.x) / wide + local.z)
		distance = maxf(distance, absf(local.y) / tall + local.z)
	return minf(distance, MAX_DISTANCE)
