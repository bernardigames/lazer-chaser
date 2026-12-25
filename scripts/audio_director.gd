extends Node
## Plays the cue pack described in assets/audio/README.md. Every lookup may
## come back empty, in which case that cue is simply silent.

const AssetLibrary: GDScript = preload("res://scripts/asset_library.gd")

const BEAT: float = 60.0 / 112.0
const LAYER_SILENT_DB: float = -60.0
const DUCK_DB: float = -4.0
## When the last chord of the finish cadence lands.
const CADENCE_CHORD: float = 2.143
const VOICES: int = 10
## Longer than one mix of the slowest driver (4096 frames at 44.1 kHz).
const MIX_WAIT_MSEC: int = 130

## Cues with interchangeable takes, never the same one twice in a row.
const VARIANTS: Dictionary[StringName, Array] = {
	&"paw_tile": ["paw_tile_01", "paw_tile_02", "paw_tile_03"],
	&"paw_rug": ["paw_rug_01", "paw_rug_02", "paw_rug_03"],
	&"paw_soft": ["paw_upholstery_01", "paw_upholstery_02", "paw_upholstery_03"],
	&"yip": ["ozzie_yip_01", "ozzie_yip_02"],
	&"turn_squeak": ["turn_squeak_01", "turn_squeak_02"],
	&"prop_pillow": ["prop_bonk_01", "prop_bonk_02"],
	&"prop_shoe": ["shoe_clack_01", "shoe_clack_02"],
	&"prop_bone": ["toy_squeak_01", "toy_squeak_02"],
}
## Cues that sound natural with a little random pitch.
const LOOSE_PITCH: Array[StringName] = [
	&"paw_tile", &"paw_rug", &"paw_soft", &"turn_squeak", &"prop_pillow", &"prop_shoe",
	&"prop_bone",
]

var music_level: float = 1.0
var effects_level: float = 1.0
## Stems asked for but not found on disk.
var missing: PackedStringArray = []

var _assets: AssetLibrary
var _music: AudioStreamPlayer
var _layers: AudioStreamSynchronized
var _finish: AudioStreamPlayer
var _pant: AudioStreamPlayer
var _tease: AudioStreamPlayer
var _hum: AudioStreamPlayer3D
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _last_take: Dictionary[StringName, int] = {}
var _burst_wanted: bool = false
var _layer_db: float = LAYER_SILENT_DB
var _duck_left: float = 0.0
var _duck_db: float = 0.0
var _bark_wait: float = -1.0
var _music_bus: int = -1
var _effects_bus: int = -1


func setup(assets: AssetLibrary, laser_tip: Node3D) -> void:
	_assets = assets
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_bus = _ensure_bus(&"Music")
	_effects_bus = _ensure_bus(&"SFX")
	_music = _player(&"Music")
	_finish = _player(&"Music")
	_pant = _player(&"SFX")
	_tease = _player(&"SFX")
	for index: int in VOICES:
		_voices.append(_player(&"SFX"))
	_hum = AudioStreamPlayer3D.new()
	_hum.bus = &"SFX"
	_hum.unit_size = 6.0
	_hum.max_distance = 30.0
	_hum.process_mode = Node.PROCESS_MODE_PAUSABLE
	laser_tip.add_child(_hum)
	_hum.stream = _find("laser_hum_loop")
	_finish.stream = _find("music_finish_cadence")
	_pant.stream = _find("ozzie_pant_loop")
	_tease.stream = _find("laser_tease_clicks")
	_build_music()
	set_levels(music_level, effects_level)


## Lets go of every stream, so nothing is still loaded when the engine exits.
func _exit_tree() -> void:
	var players: Array[AudioStreamPlayer] = [_music, _finish, _pant, _tease]
	players.append_array(_voices)
	for player: AudioStreamPlayer in players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	if is_instance_valid(_hum):
		_hum.stop()
		_hum.stream = null
	_layers = null
	if _assets != null:
		_assets.release_sounds()
	_wait_for_mixer()


## The audio server only drops a stopped sound on its next mix. Quitting before
## that leaks it, so hold on for that one mix: at most a tenth of a second.
func _wait_for_mixer() -> void:
	var give_up: int = Time.get_ticks_msec() + MIX_WAIT_MSEC
	var since: float = AudioServer.get_time_since_last_mix()
	while Time.get_ticks_msec() < give_up:
		OS.delay_msec(2)
		var now: float = AudioServer.get_time_since_last_mix()
		if now < since:
			# The mix has begun. Let it finish.
			OS.delay_msec(4)
			return
		since = now


func set_levels(music: float, effects: float) -> void:
	music_level = music
	effects_level = effects
	AudioServer.set_bus_volume_linear(_effects_bus, effects)
	AudioServer.set_bus_mute(_effects_bus, effects <= 0.001)
	AudioServer.set_bus_mute(_music_bus, music <= 0.001)


func play_title() -> void:
	_bark_wait = -1.0
	_finish.stop()
	_start(_music)
	_start(_pant)
	_start(_hum)


func play_run() -> void:
	_bark_wait = -1.0
	_finish.stop()
	_pant.stop()
	_burst_wanted = false
	_layer_db = LAYER_SILENT_DB
	if not _music.playing:
		_start(_music)
	_start(_hum)


## The base loop hands over to the cadence. The bark sits on its last chord.
func play_finish() -> void:
	_burst_wanted = false
	_hum.stop()
	_music.stop()
	_start(_finish)
	_bark_wait = CADENCE_CHORD


func set_burst(active: bool) -> void:
	_burst_wanted = active


func set_paused(paused: bool) -> void:
	_music.stream_paused = paused
	_finish.stream_paused = paused
	_pant.stream_paused = paused


func play(cue: StringName, volume_db: float = 0.0) -> void:
	var stem: String = String(cue)
	if VARIANTS.has(cue):
		var takes: Array = VARIANTS[cue]
		var take: int = randi() % takes.size()
		if take == _last_take.get(cue, -1):
			take = (take + 1) % takes.size()
		_last_take[cue] = take
		stem = takes[take]
	var stream: AudioStream = _find(stem)
	if stream == null:
		return
	var voice: AudioStreamPlayer = _free_voice()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = randf_range(0.96, 1.04) if LOOSE_PITCH.has(cue) else 1.0
	voice.play()


## Tease clicks have their own voice, so nothing can cut them off.
func play_tease() -> void:
	_start(_tease)


func play_step(surface: StringName) -> void:
	match surface:
		&"rug":
			play(&"paw_rug")
		&"soft":
			play(&"paw_soft")
		_:
			play(&"paw_tile")


func play_landing(surface: StringName, impact: float) -> void:
	var quiet: float = lerpf(-9.0, 0.0, clampf(impact / 8.0, 0.0, 1.0))
	play(&"land_cushion" if surface == &"soft" else &"land_tile", quiet)


func play_jump() -> void:
	play(&"jump_spring")
	if randf() < 0.25:
		play(&"yip")


func play_combo_tick(combo: int) -> void:
	play(StringName("chain_tick_%02d" % clampi(combo, 1, 5)))


func play_full_chain() -> void:
	for index: int in 3:
		get_tree().create_timer(0.07 * (index + 1), false).timeout.connect(
			play_combo_tick.bind(index + 3)
		)


## Lowers the music briefly so a reward can shine.
func play_reward(cue: StringName) -> void:
	play(cue)
	var stream: AudioStream = _find(String(cue))
	_duck_left = stream.get_length() * 0.7 if stream != null else 0.0


func set_laser_speed(speed: float) -> void:
	_hum.pitch_scale = lerpf(1.0, 1.15, clampf(speed / 6.5, 0.0, 1.0))


func _process(delta: float) -> void:
	if _music == null:
		return
	_duck_left = maxf(_duck_left - delta, 0.0)
	var duck_rate: float = 4.0 / 0.03 if _duck_left > 0.0 else 4.0 / 0.25
	_duck_db = move_toward(_duck_db, DUCK_DB if _duck_left > 0.0 else 0.0, duck_rate * delta)
	AudioServer.set_bus_volume_db(
		_music_bus, linear_to_db(maxf(music_level, 0.0001)) + _duck_db
	)
	_update_layer(delta)
	if _bark_wait > 0.0 and not get_tree().paused:
		_bark_wait -= delta
		if _bark_wait <= 0.0:
			play(&"ozzie_bark")
			_start(_pant)


## The Zoomies percussion enters on a beat and leaves over one beat.
func _update_layer(delta: float) -> void:
	if _layers == null or _layers.stream_count < 2:
		return
	if _burst_wanted and _layer_db < 0.0:
		var phase: float = fmod(_music.get_playback_position(), BEAT)
		if phase < delta * 1.5 or _layer_db > LAYER_SILENT_DB:
			_layer_db = 0.0
	elif not _burst_wanted and _layer_db > LAYER_SILENT_DB:
		_layer_db = maxf(_layer_db - delta * 60.0 / BEAT, LAYER_SILENT_DB)
	_layers.set_sync_stream_volume(1, _layer_db)


func _build_music() -> void:
	var base: AudioStream = _find("music_chase_base_loop")
	var burst: AudioStream = _find("music_chase_zoomies_loop")
	if base == null:
		return
	# One synchronized stream keeps both layers sample-locked.
	_layers = AudioStreamSynchronized.new()
	_layers.stream_count = 2 if burst != null else 1
	_layers.set_sync_stream(0, base)
	if burst != null:
		_layers.set_sync_stream(1, burst)
		_layers.set_sync_stream_volume(1, LAYER_SILENT_DB)
	_music.stream = _layers


func _find(stem: String) -> AudioStream:
	var stream: AudioStream = _assets.sound(stem)
	if stream == null and not missing.has(stem):
		missing.append(stem)
	return stream


func _start(player: Node) -> void:
	if player.get(&"stream") != null:
		player.call(&"play")


func _player(bus: StringName) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func _free_voice() -> AudioStreamPlayer:
	for offset: int in VOICES:
		var index: int = (_next_voice + offset) % VOICES
		if not _voices[index].playing:
			_next_voice = (index + 1) % VOICES
			return _voices[index]
	_next_voice = (_next_voice + 1) % VOICES
	return _voices[_next_voice]


func _ensure_bus(bus: StringName) -> int:
	var index: int = AudioServer.get_bus_index(bus)
	if index >= 0:
		return index
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)
	AudioServer.add_bus()
	index = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus)
	AudioServer.set_bus_send(index, &"Master")
	return index
