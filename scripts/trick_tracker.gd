extends RefCounted
## Watches how Ozzie really moves and reports Over, Under and Around tricks.
## The laser's plan does not matter, so improvised lines count just the same.

signal trick(family: RoomLayout.Family, label: String, furniture_id: StringName)

const RoomLayout: GDScript = preload("res://scripts/room_layout.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")

const REARM_DISTANCE: float = 1.0
const REARM_TIME: float = 2.0
const AROUND_REACH: float = 0.85
const AROUND_SWEEP: float = deg_to_rad(60.0)
const TOP_SLACK: float = 0.05


## One obstacle's progress toward each kind of trick.
class Watch:
	var item: RoomLayout.Furniture
	var above: bool = false
	var inside: bool = false
	## Side Ozzie entered from: +-1 for X faces, +-2 for Z faces.
	var entry_side: int = 0
	var outside: Vector3 = Vector3.INF
	var sweep: float = 0.0
	var bearing: float = 0.0
	var tracking: bool = false
	var skid: bool = false
	## Cleared once he has kept 1 m away for 2 s.
	var paid: Dictionary[RoomLayout.Family, bool] = {}
	var away_time: float = 0.0

	func _init(furniture: RoomLayout.Furniture) -> void:
		item = furniture


var _ozzie: Ozzie
var _watches: Array[Watch] = []
var _flight_paid: bool = false
var _flight_jumped: bool = false
var _pillow_hit: bool = false


func setup(ozzie: Ozzie, furniture: Array[RoomLayout.Furniture]) -> void:
	_ozzie = ozzie
	for item: RoomLayout.Furniture in furniture:
		_watches.append(Watch.new(item))
	ozzie.jumped.connect(_on_jumped)
	ozzie.bounced.connect(_on_bounced)
	ozzie.landed.connect(_on_landed)
	ozzie.skidded.connect(_on_skidded)


func reset() -> void:
	for index: int in _watches.size():
		_watches[index] = Watch.new(_watches[index].item)
	_flight_paid = false
	_flight_jumped = false
	_pillow_hit = false


## A pillow went flying during this jump.
func note_pillow() -> void:
	_pillow_hit = true


func tick(delta: float) -> void:
	var at: Vector3 = _ozzie.global_position
	for watch: Watch in _watches:
		_track_over(watch, at)
		_track_under(watch, at)
		_track_around(watch, at)
		if watch.item.edge_distance(at) >= REARM_DISTANCE:
			watch.away_time += delta
			if watch.away_time >= REARM_TIME:
				watch.paid.clear()
		else:
			watch.away_time = 0.0


func _track_over(watch: Watch, at: Vector3) -> void:
	if watch.item.over_label.is_empty():
		return
	var clear_above: bool = (
		_ozzie.airborne
		and _flight_jumped
		and watch.item.contains(at)
		and at.y >= watch.item.over_height - TOP_SLACK
	)
	if watch.above and not clear_above and _ozzie.airborne and not watch.item.contains(at):
		_pay_over(watch)
	watch.above = clear_above


func _pay_over(watch: Watch) -> void:
	if _flight_paid:
		return
	var label: String = watch.item.over_label
	if watch.item.id == &"couch" and _pillow_hit:
		label = "Pillow Hop!"
	if _pay(watch, RoomLayout.Family.OVER, label):
		_flight_paid = true


func _track_under(watch: Watch, at: Vector3) -> void:
	if watch.item.under_label.is_empty():
		return
	var low: bool = at.y < watch.item.underside - 0.2
	var inside: bool = low and watch.item.contains(at)
	if inside and not watch.inside:
		watch.entry_side = _side_of(watch.item, watch.outside)
	elif watch.inside and not inside:
		if low and _side_of(watch.item, at) == -watch.entry_side:
			_pay(watch, RoomLayout.Family.UNDER, watch.item.under_label)
	if not inside:
		watch.outside = at
	watch.inside = inside


static func _side_of(item: RoomLayout.Furniture, point: Vector3) -> int:
	if not point.is_finite():
		return 0
	var x: float = (point.x - item.position.x) / (item.size.x * 0.5)
	var z: float = (point.z - item.position.z) / (item.size.z * 0.5)
	return int(signf(x)) if absf(x) > absf(z) else int(signf(z)) * 2


func _track_around(watch: Watch, at: Vector3) -> void:
	if not watch.item.around:
		return
	var near: bool = (
		not _ozzie.airborne
		and not watch.item.contains(at)
		and watch.item.edge_distance(at) <= AROUND_REACH
	)
	if not near:
		watch.tracking = false
		watch.sweep = 0.0
		watch.skid = false
		return
	var bearing: float = atan2(at.x - watch.item.position.x, at.z - watch.item.position.z)
	if watch.tracking:
		watch.sweep += angle_difference(watch.bearing, bearing)
	watch.tracking = true
	watch.bearing = bearing
	if watch.skid and absf(watch.sweep) >= AROUND_SWEEP:
		_pay(watch, RoomLayout.Family.AROUND, "Tight Drift!")
		watch.sweep = 0.0
		watch.skid = false


## One award per obstacle and family on each pass.
func _pay(watch: Watch, family: RoomLayout.Family, label: String) -> bool:
	if watch.paid.get(family, false):
		return false
	watch.paid[family] = true
	watch.away_time = 0.0
	trick.emit(family, label, watch.item.id)
	return true


func _find(id: StringName) -> Watch:
	for watch: Watch in _watches:
		if watch.item.id == id:
			return watch
	return null


func _on_jumped() -> void:
	_flight_paid = false
	_flight_jumped = true
	_pillow_hit = false


func _on_bounced() -> void:
	_flight_paid = true
	_flight_jumped = true
	_pay(_find(&"blanket"), RoomLayout.Family.OVER, "Blanket Bounce!")


func _on_landed(_surface: StringName, _speed: float, furniture_id: StringName) -> void:
	var watch: Watch = _find(furniture_id)
	if watch != null and _flight_jumped and not watch.item.over_label.is_empty():
		if furniture_id != &"blanket" and _ozzie.global_position.y >= watch.item.over_height - TOP_SLACK:
			_pay_over(watch)
	_flight_jumped = false


func _on_skidded(_turn_sign: float) -> void:
	for watch: Watch in _watches:
		if watch.tracking:
			watch.skid = true
