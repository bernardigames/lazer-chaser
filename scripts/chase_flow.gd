extends RefCounted
## Score, combo, hot streak and Zoomies meter. Pure rules, no scene access.
## Numbers come from GDD_3D section 1, "Chase Flow and ZOOMIES".

signal combo_changed(combo: int)
signal zoomies_started
signal zoomies_ended
signal full_chain
signal streak_broken

const RoomLayout: GDScript = preload("res://scripts/room_layout.gd")

const HOT_DISTANCE: float = 3.0
const HOT_MIN_SPEED: float = 1.0
const HOT_POINTS: float = 10.0
const HOT_METER: float = 4.0
const STREAK_GRACE: float = 1.5
const TRICK_POINTS: int = 50
const TRICK_METER: float = 12.0
const CHAIN_METER: float = 10.0
const COMBO_TIME: float = 4.0
const MAX_COMBO: int = 5
const ALMOST_POINTS: int = 75
const ALMOST_METER: float = 15.0
const BISCUIT_METER: float = 15.0
const METER_MAX: float = 100.0
const ZOOMIES_TIME: float = 5.0

var combo: int = 1
var meter: float = 0.0
var zoomies_left: float = 0.0
var hot: bool = false
var streak: float = 0.0
var longest_streak: float = 0.0
var zoomies_bursts: int = 0
var almosts: int = 0
var tricks: Dictionary[String, int] = {}

var _points: float = 0.0
var _combo_left: float = 0.0
var _last_family: RoomLayout.Family = RoomLayout.Family.NONE
var _chain: Array[RoomLayout.Family] = []
var _cold_time: float = 0.0


func reset() -> void:
	combo = 1
	meter = 0.0
	zoomies_left = 0.0
	hot = false
	streak = 0.0
	longest_streak = 0.0
	zoomies_bursts = 0
	almosts = 0
	tricks.clear()
	_points = 0.0
	_combo_left = 0.0
	_last_family = RoomLayout.Family.NONE
	_chain.clear()
	_cold_time = 0.0


func score() -> int:
	return floori(_points + 0.0001)


func in_zoomies() -> bool:
	return zoomies_left > 0.0


## Combo plus the Zoomies bonus level.
func multiplier() -> int:
	return combo + (1 if in_zoomies() else 0)


## 0 to 1. During a burst it counts down.
func meter_fraction() -> float:
	return zoomies_left / ZOOMIES_TIME if in_zoomies() else meter / METER_MAX


## Fraction of the combo window left.
func combo_fraction() -> float:
	return _combo_left / COMBO_TIME if combo > 1 else 0.0


func tick(delta: float, gap: float, speed: float, freeze_grace: bool) -> void:
	if in_zoomies():
		zoomies_left = maxf(zoomies_left - delta, 0.0)
		if zoomies_left <= 0.0:
			zoomies_ended.emit()
	if _combo_left > 0.0:
		_combo_left -= delta
		if _combo_left <= 0.0:
			_break_combo()

	hot = gap <= HOT_DISTANCE and speed > HOT_MIN_SPEED
	if hot:
		_cold_time = 0.0
		streak += delta
		longest_streak = maxf(longest_streak, streak)
		_points += HOT_POINTS * delta * multiplier()
		_add_meter(HOT_METER * delta)
	elif not freeze_grace:
		_cold_time += delta
		if _cold_time > STREAK_GRACE and (streak > 0.0 or combo > 1):
			streak = 0.0
			_break_combo()
			streak_broken.emit()


## Pays a completed traversal and returns the points awarded.
func add_trick(family: RoomLayout.Family, label: String) -> int:
	if _last_family != RoomLayout.Family.NONE and family != _last_family:
		_raise_combo()
	_last_family = family
	_combo_left = COMBO_TIME
	tricks[label] = tricks.get(label, 0) + 1
	var pay: int = TRICK_POINTS * multiplier()
	_points += pay
	_add_meter(TRICK_METER)

	_chain.append(family)
	if _chain.size() > 3:
		_chain.remove_at(0)
	if _chain == [RoomLayout.Family.OVER, RoomLayout.Family.UNDER, RoomLayout.Family.AROUND]:
		_chain.clear()
		_add_meter(CHAIN_METER)
		full_chain.emit()
	return pay


## Pays a pounce that nearly caught the teasing dot.
func add_almost() -> int:
	almosts += 1
	_raise_combo()
	_combo_left = COMBO_TIME
	var pay: int = ALMOST_POINTS * multiplier()
	_points += pay
	_add_meter(ALMOST_METER)
	return pay


func add_biscuit() -> void:
	_add_meter(BISCUIT_METER)


## Most repeated trick, or an empty string.
func favorite_trick() -> String:
	var favorite: String = ""
	var most: int = 0
	for label: String in tricks:
		if tricks[label] > most:
			most = tricks[label]
			favorite = label
	return favorite


func trick_total() -> int:
	var total: int = 0
	for label: String in tricks:
		total += tricks[label]
	return total


func _raise_combo() -> void:
	if combo < MAX_COMBO:
		combo += 1
		combo_changed.emit(combo)


func _break_combo() -> void:
	_combo_left = 0.0
	_last_family = RoomLayout.Family.NONE
	_chain.clear()
	if combo > 1:
		combo = 1
		combo_changed.emit(combo)


func _add_meter(amount: float) -> void:
	# No refill during the burst.
	if in_zoomies():
		return
	meter = minf(meter + amount, METER_MAX)
	if meter >= METER_MAX - 0.0001:
		meter = 0.0
		zoomies_left = ZOOMIES_TIME
		zoomies_bursts += 1
		zoomies_started.emit()
