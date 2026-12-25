extends Node3D
## Runs the game: title, the opening leap, a 60 second chase, the finish and
## the recap. Reads input, then ticks the director, tricks and score in order.

signal state_changed(state: State)

const RoomLayout: GDScript = preload("res://scripts/room_layout.gd")
const AssetLibrary: GDScript = preload("res://scripts/asset_library.gd")
const CompatLook: GDScript = preload("res://scripts/compat_look.gd")
const LivingRoom: GDScript = preload("res://scripts/living_room.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")
const OzzieVisual: GDScript = preload("res://scripts/ozzie_visual.gd")
const Laser: GDScript = preload("res://scripts/laser.gd")
const ChaseDirector: GDScript = preload("res://scripts/chase_director.gd")
const ChaseFlow: GDScript = preload("res://scripts/chase_flow.gd")
const TrickTracker: GDScript = preload("res://scripts/trick_tracker.gd")
const FollowCamera: GDScript = preload("res://scripts/follow_camera.gd")
const Hud: GDScript = preload("res://scripts/hud.gd")
const HudArt: GDScript = preload("res://scripts/hud_art.gd")
const AudioDirector: GDScript = preload("res://scripts/audio_director.gd")
const LooseProp: GDScript = preload("res://scripts/loose_prop.gd")
const SaveData: GDScript = preload("res://scripts/save_data.gd")

enum State { READY, OPENING, PLAYING, FINISHING, RECAP }

const RUN_SECONDS: float = 60.0
const OPENING_WINDUP: float = 0.16
const OPENING_LEAP_SPEED: float = 2.8
const FINISH_SETTLE_LIMIT: float = 1.6
const RECAP_DELAY: float = 1.7
## Ignores a jump pressed in the same breath as the recap opening.
const RETRY_GUARD: float = 0.35
const KICK_REACH: float = 0.40
const WARM_UP_DISTANCE: float = 16.0

const CALLOUT_COLORS: Dictionary[RoomLayout.Family, Color] = {
	RoomLayout.Family.OVER: Color("ffe9a8"),
	RoomLayout.Family.UNDER: Color("b9f1ea"),
	RoomLayout.Family.AROUND: Color("ffc7b0"),
}

var state: State = State.READY
var time_left: float = RUN_SECONDS
var flow: ChaseFlow = ChaseFlow.new()
var tricks: TrickTracker = TrickTracker.new()
var save_data: SaveData = SaveData.new()
var assets: AssetLibrary = AssetLibrary.new()
## Off while a test or the autoplay bot steers.
var read_input: bool = true
var last_run: Dictionary = {}
## Browser players click the page first, so there a click starts too.
var click_starts: bool = OS.has_feature("web")

var _state_time: float = 0.0
var _leap_queued: bool = false
var _pounce_learned: bool = false
var _settled: bool = false
var _settle_time: float = 0.0
var _page: JavaScriptObject
var _page_callback: JavaScriptObject

@onready var room: LivingRoom = %LivingRoom
@onready var ozzie: Ozzie = %Ozzie
@onready var ozzie_visual: OzzieVisual = $Ozzie/OzzieVisual
@onready var laser: Laser = %Laser
@onready var laser_tip: Node3D = %LaserTip
@onready var director: ChaseDirector = %ChaseDirector
@onready var camera: FollowCamera = %FollowCamera
@onready var hud: Hud = %Hud
@onready var sound: AudioDirector = %AudioDirector


func _ready() -> void:
	save_data.load_file()
	room.build(assets)
	ozzie_visual.setup(ozzie, assets, $Effects)
	camera.setup(ozzie)
	director.setup(ozzie, room.furniture)
	director.random.randomize()
	tricks.setup(ozzie, room.furniture)
	sound.setup(assets, laser_tip)
	_connect_signals()
	_apply_settings()
	hud.apply_settings(
		save_data.music_level, save_data.effects_level, save_data.reduced_motion
	)
	if OS.has_feature("web"):
		_watch_page()
	_enter_ready()
	if CompatLook.active():
		_warm_up()


## Browsers compile a shader the first time it is drawn, which would stall the
## chase. So everything is drawn once at the title, faintly or behind the wall.
func _warm_up() -> void:
	room.warm_up()
	# In view of the title camera, which has to be in place, but behind the wall.
	await get_tree().process_frame
	var hidden_spot: Vector3 = (
		camera.global_position - camera.global_basis.z * WARM_UP_DISTANCE
	)
	ozzie_visual.warm_up(hidden_spot)
	laser.warm_up(hidden_spot)
	hud.warm_up(true)
	for frame: int in LivingRoom.WARM_UP_FRAMES:
		await get_tree().process_frame
	if state == State.READY:
		hud.warm_up(false)


func _connect_signals() -> void:
	ozzie.jumped.connect(_on_jumped)
	ozzie.bounced.connect(_on_bounced)
	ozzie.landed.connect(_on_landed)
	ozzie.skidded.connect(_on_skidded)
	ozzie.low_changed.connect(_on_low_changed)
	ozzie.pounced.connect(_on_pounced)
	ozzie.footstep.connect(sound.play_step)
	director.tease_started.connect(_on_tease_started)
	director.tease_ended.connect(_on_tease_ended)
	director.almost.connect(_on_almost)
	director.so_close.connect(_on_so_close)
	tricks.trick.connect(_on_trick)
	flow.zoomies_started.connect(_on_zoomies_started)
	flow.zoomies_ended.connect(_on_zoomies_ended)
	flow.full_chain.connect(_on_full_chain)
	for prop: LooseProp in room.props:
		prop.bumped.connect(_on_prop_bumped)
	hud.resume_pressed.connect(set_paused.bind(false))
	hud.restart_pressed.connect(restart)
	hud.quit_pressed.connect(func() -> void: get_tree().quit())
	hud.music_level_changed.connect(_on_music_level)
	hud.effects_level_changed.connect(_on_effects_level)
	hud.reduced_motion_changed.connect(_on_reduced_motion)


# --- State -------------------------------------------------------------------


func _set_state(next: State) -> void:
	state = next
	_state_time = 0.0
	state_changed.emit(next)


func _enter_ready() -> void:
	_reset_world()
	camera.show_title()
	hud.show_title(save_data.best_score)
	sound.play_title()
	_set_state(State.READY)


## Starts the first run from the title, or a new one from anywhere.
func start_run() -> void:
	if state != State.READY:
		_reset_world()
	hud.show_play()
	sound.play_run()
	camera.start_follow()
	ozzie_visual.crouch()
	_set_state(State.OPENING)


func restart() -> void:
	if get_tree().paused:
		set_paused(false)
	start_run()


func set_paused(paused: bool) -> void:
	if paused and state not in [State.OPENING, State.PLAYING]:
		return
	get_tree().paused = paused
	hud.show_pause(paused)
	sound.set_paused(paused)
	_leap_queued = false


func _reset_world() -> void:
	ozzie.reset()
	ozzie.controls_enabled = false
	room.reset()
	laser.reset()
	director.reset()
	flow.reset()
	tricks.reset()
	ozzie_visual.reset()
	time_left = RUN_SECONDS
	_settled = false
	_leap_queued = false
	laser.show_at(director.walker, 0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		if read_input and not get_tree().paused:
			set_paused(true)


## Browsers do not report focus to Godot, so listen to the page itself.
func _watch_page() -> void:
	_page = JavaScriptBridge.get_interface("document")
	_page_callback = JavaScriptBridge.create_callback(
		func(_arguments: Array) -> void: set_page_away(_page.hidden or not _page.hasFocus())
	)
	_page.addEventListener("visibilitychange", _page_callback)
	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	window.addEventListener("blur", _page_callback)
	window.addEventListener("focus", _page_callback)


## A hidden tab stops drawing but its sounds would loop on, so mute as well.
func set_page_away(away: bool) -> void:
	AudioServer.set_bus_mute(0, away)
	if away and not get_tree().paused:
		set_paused(true)


func _unhandled_input(event: InputEvent) -> void:
	if not read_input or event.is_echo():
		return
	if event.is_action_pressed(&"pause"):
		set_paused(true)
	elif event.is_action_pressed(&"jump"):
		press_jump()
	elif event.is_action_pressed(&"pounce"):
		if click_starts and state == State.READY and event is InputEventMouseButton:
			start_run()
		else:
			press_pounce()


func press_jump() -> void:
	match state:
		State.READY:
			start_run()
		State.PLAYING:
			ozzie.press_jump()
		State.RECAP:
			if _state_time > RETRY_GUARD:
				start_run()


func press_pounce() -> void:
	if state == State.PLAYING:
		ozzie.press_pounce()


func _physics_process(delta: float) -> void:
	_state_time += delta
	if read_input:
		ozzie.move_input = camera.steer(
			Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
		)
		ozzie.duck_held = Input.is_action_pressed(&"duck")
	match state:
		State.READY:
			_tick_ready()
		State.OPENING:
			if _state_time >= OPENING_WINDUP:
				_take_off()
		State.PLAYING:
			_tick_playing(delta)
		State.FINISHING:
			_tick_finishing(delta)
	laser.show_at(director.walker, delta)
	laser_tip.global_position = laser.tip
	sound.set_laser_speed(director.speed)


func _tick_ready() -> void:
	# The dot ticks restlessly on the tile while he waits.
	var beat: float = fmod(_state_time, 1.6)
	if beat < get_physics_process_delta_time():
		laser.double_pulse()


func _take_off() -> void:
	_set_state(State.PLAYING)
	ozzie.controls_enabled = true
	ozzie.leap(RoomLayout.SPAWN_FACING, OPENING_LEAP_SPEED)
	director.begin_chase()


func _tick_playing(delta: float) -> void:
	time_left -= delta
	director.run_progress = clampf(1.0 - time_left / RUN_SECONDS, 0.0, 1.0)
	director.meter_fraction = 1.0 if flow.in_zoomies() else flow.meter_fraction()
	if time_left <= director.FINAL_TEASE_LEAD:
		director.request_final_tease()
	director.tick(delta)
	ozzie.pounce_target = director.walker.position
	ozzie.pounce_target_teasing = director.is_teasing()
	ozzie.over_targets = director.over_targets()
	tricks.tick(delta)
	flow.tick(delta, director.gap, ozzie.horizontal_speed(), director.is_teasing())
	ozzie.zoomies = flow.in_zoomies()
	_kick_nearby_props()
	var snack: Vector3 = room.take_biscuit(ozzie.global_position)
	if snack.is_finite():
		flow.add_biscuit()
		sound.play_reward(&"biscuit_crunch")
		hud.pulse_meter()
		hud.call_out("Yum!", 0, Hud.Priority.TRICK, HudArt.GOLD)
	if time_left <= 0.0:
		_finish_run()


func _kick_nearby_props() -> void:
	var speed: float = ozzie.horizontal_speed()
	if speed < 1.2 and not ozzie.airborne:
		return
	var power: float = 1.15 if ozzie.pounce_timer > 0.0 or ozzie.skid_timer > 0.0 else 1.0
	var reach: float = KICK_REACH + (0.12 if ozzie.skid_timer > 0.0 else 0.0)
	room.kick_props(ozzie.global_position, ozzie.velocity, reach, power)


## Points are banked on the tick. Ozzie still lands or clears a tunnel first.
func _finish_run() -> void:
	time_left = 0.0
	ozzie.zoomies = false
	sound.set_burst(false)
	var is_best: bool = save_data.submit(flow.score())
	save_data.save_file()
	var favorite: String = flow.favorite_trick()
	last_run = {
		"score": flow.score(),
		"best": save_data.best_score,
		"is_best": is_best,
		"streak": flow.longest_streak,
		"favorite": favorite,
		"favorite_count": flow.tricks.get(favorite, 0),
		"tricks": flow.trick_total(),
		"almosts": flow.almosts,
		"bursts": flow.zoomies_bursts,
	}
	hud.set_prompt(&"", Vector2.ZERO)
	hud.call_out("Time!", 0, Hud.Priority.FINISH, HudArt.IVORY)
	sound.play_finish()
	_set_state(State.FINISHING)


func _tick_finishing(delta: float) -> void:
	if not _settled:
		var clear: bool = not ozzie.airborne and ozzie.can_stand()
		if clear or _state_time > FINISH_SETTLE_LIMIT:
			_settle()
		return
	if _state_time - _settle_time > RECAP_DELAY:
		hud.show_recap(last_run)
		_set_state(State.RECAP)


func _settle() -> void:
	_settled = true
	_settle_time = _state_time
	ozzie.controls_enabled = false
	# Turn to face the camera for the proud pose.
	ozzie.facing = Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, camera.finish_yaw() + 0.45)
	ozzie_visual.celebrate()
	sound.play(&"land_cushion")
	var heart: Vector3 = _heart_spot()
	director.finish(heart)
	laser.start_heart(heart, camera.finish_yaw())
	camera.show_finish()


## Clear floor beside Ozzie, on the side the recap card leaves open and with
## nothing standing between it and the finish camera.
func _heart_spot() -> Vector3:
	var at: Vector2 = Vector2(ozzie.global_position.x, ozzie.global_position.z)
	var yaw: float = camera.finish_yaw()
	var to_camera: Vector3 = Vector3(0.0, 1.5, 2.6).rotated(Vector3.UP, yaw)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for offset: Vector2 in [
		Vector2(-0.50, 0.55), Vector2(0.0, 0.80), Vector2(0.55, 0.55), Vector2(-0.80, 0.1),
		Vector2(0.75, 0.0), Vector2(0.0, -0.95),
	]:
		var spot: Vector2 = at + offset.rotated(-yaw)
		var point: Vector3 = Vector3(spot.x, 0.0, spot.y)
		var view: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			point + Vector3.UP * 0.05, point + to_camera, 1
		)
		if director.nav.is_open(spot, 0.30) and space.intersect_ray(view).is_empty():
			return point
	var open: Vector2 = director.nav.nearest_open(at)
	return Vector3(open.x, 0.0, open.y)


# --- Presentation -------------------------------------------------------------


func _process(delta: float) -> void:
	camera.follow(laser.tip, ozzie.airborne, ozzie.zoomies, delta)
	var subjects: Array[Vector3] = [
		ozzie.global_position + Vector3.UP * 0.28, laser.tip + Vector3.UP * 0.02,
	]
	room.update_view(camera.global_position, subjects, delta)
	if state == State.READY or state == State.RECAP:
		return
	hud.update_play(
		flow.score(), flow.meter_fraction(), flow.in_zoomies(), flow.multiplier(),
		flow.combo_fraction(), flow.streak, time_left, flow.hot, delta
	)
	var head: Vector3 = ozzie.get_global_transform_interpolated().origin + Vector3.UP * 0.62
	hud.place_callout(_on_screen(head), _on_screen(laser.tip), delta)
	_update_prompt()


func _on_screen(point: Vector3) -> Vector2:
	if camera.is_position_behind(point):
		return Vector2.ZERO
	return camera.unproject_position(point)


## Vaults and ducks happen by themselves, so the pounce is the only key worth
## teaching. It shows at the dot until he has tried it once.
func _update_prompt() -> void:
	if state == State.PLAYING and director.is_teasing() and not _pounce_learned:
		hud.set_prompt(&"pounce", _on_screen(laser.tip + Vector3.UP * 0.3))
	else:
		hud.set_prompt(&"", Vector2.ZERO)


# --- Events -------------------------------------------------------------------


func _on_jumped() -> void:
	sound.play_jump()


func _on_bounced() -> void:
	sound.play(&"jump_spring")
	room.squash(&"blanket")


func _on_landed(surface: StringName, impact: float, furniture_id: StringName) -> void:
	sound.play_landing(surface, impact)
	room.squash(furniture_id)
	if impact > 5.0:
		camera.landing_nudge()


func _on_skidded(_turn_sign: float) -> void:
	sound.play(&"turn_squeak")


func _on_low_changed(is_low: bool) -> void:
	if is_low and state == State.PLAYING:
		sound.play(&"duck_whoosh")


func _on_pounced(_direction: Vector3) -> void:
	_pounce_learned = true
	sound.play(&"pounce_puff")


func _on_tease_started(_at: Vector3) -> void:
	laser.double_pulse()
	sound.play_tease()


func _on_tease_ended(caught: bool) -> void:
	if not caught:
		sound.play(&"laser_escape_zip")


func _on_almost(at: Vector3) -> void:
	var points: int = flow.add_almost()
	laser.escape_sparks(at)
	sound.play(&"laser_escape_zip")
	sound.play_reward(&"almost_chime")
	hud.call_out("ALMOST!", points, Hud.Priority.ALMOST, Color("ffd9a0"))
	hud.pulse_meter()


func _on_so_close(_at: Vector3) -> void:
	hud.call_out("So close!", 0, Hud.Priority.TRICK, HudArt.IVORY)


func _on_trick(family: RoomLayout.Family, label: String, _id: StringName) -> void:
	if state != State.PLAYING:
		return
	var points: int = flow.add_trick(family, label)
	hud.call_out(label, points, Hud.Priority.TRICK, CALLOUT_COLORS[family])
	hud.pulse_meter()
	sound.play_combo_tick(flow.combo)


func _on_zoomies_started() -> void:
	sound.set_burst(true)
	sound.play_reward(&"zoomies_flourish")
	hud.call_out("ZOOMIES!", 0, Hud.Priority.ZOOMIES, Color("ffd45e"))


func _on_zoomies_ended() -> void:
	sound.set_burst(false)


func _on_full_chain() -> void:
	hud.flash_chain()
	sound.play_full_chain()


func _on_prop_bumped(prop: LooseProp, strength: float) -> void:
	if prop.kind == &"pillow" and ozzie.airborne:
		tricks.note_pillow()
	if state == State.PLAYING or state == State.FINISHING:
		sound.play(StringName("prop_%s" % prop.kind), lerpf(-10.0, 0.0, strength))


func _apply_settings() -> void:
	sound.set_levels(save_data.music_level, save_data.effects_level)
	camera.reduced_motion = save_data.reduced_motion
	laser.reduced_motion = save_data.reduced_motion
	ozzie_visual.reduced_motion = save_data.reduced_motion


func _on_music_level(level: float) -> void:
	save_data.music_level = level
	_apply_settings()
	save_data.save_file()


func _on_effects_level(level: float) -> void:
	save_data.effects_level = level
	_apply_settings()
	save_data.save_file()


func _on_reduced_motion(enabled: bool) -> void:
	save_data.reduced_motion = enabled
	_apply_settings()
	save_data.save_file()
