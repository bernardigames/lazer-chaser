extends SceneTree
## Saves screenshots of a bot-played run for look-and-feel review.
##
##     godot --path . -s tests/visual_capture.gd -- <output dir> [seconds,...] [finish]
##
## Needs a display. Times are seconds into the run. The title
## is always captured. "finish" adds the finish, recap and pause screens.

const MainScene: PackedScene = preload("res://scenes/main.tscn")
const Main: GDScript = preload("res://scripts/main.gd")
const Bot: GDScript = preload("res://tests/bot_player.gd")


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var folder: String = arguments[0] if arguments.size() > 0 else "user://captures"
	var times: PackedFloat64Array = [0.35, 1.0, 1.8, 3.0, 5.0, 8.0, 12.0, 20.0, 30.0, 45.0]
	if arguments.size() > 1:
		times = arguments[1].split_floats(",")
	DirAccess.make_dir_recursive_absolute(folder)
	await process_frame
	seed(7)
	var main: Main = MainScene.instantiate()
	main.save_data.path = "user://capture_save.cfg"
	root.add_child(main)
	main.director.random.seed = 7
	var bot: Bot = Bot.new()
	root.add_child(bot)
	bot.setup(main)
	for frame: int in 40:
		await process_frame
	await _shoot(folder, "title")
	main.press_jump()
	for time: float in times:
		while main.state == Main.State.OPENING or (
			main.state == Main.State.PLAYING and Main.RUN_SECONDS - main.time_left < time
		):
			await physics_frame
		await _shoot(folder, "t%05.2f" % time)
	if arguments.size() > 2:
		# Skip ahead to the finish.
		main.time_left = minf(main.time_left, 0.05)
		while main.state != Main.State.FINISHING:
			await physics_frame
		for frame: int in 80:
			await physics_frame
		await _shoot(folder, "finish")
		while main.state != Main.State.RECAP:
			await physics_frame
		for frame: int in 70:
			await process_frame
		await _shoot(folder, "recap")
		main.press_jump()
		for frame: int in 60:
			await process_frame
		main.set_paused(true)
		await _shoot(folder, "pause")
	paused = false
	quit()


func _shoot(folder: String, label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print("saved %s at %d ms, %d fps" % [label, Time.get_ticks_msec(), Engine.get_frames_per_second()])
