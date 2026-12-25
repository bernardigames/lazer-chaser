extends "res://tests/base_test.gd"
## Ozzie's procedural art: poses, facing, gait and size. The runner fails a test
## on any error logged while a pose is drawn.

const Ozzie: GDScript = preload("res://scripts/ozzie.gd")
const OzzieVisual: GDScript = preload("res://scripts/ozzie_visual.gd")
const OZZIE_SCENE: PackedScene = preload("res://scenes/ozzie.tscn")


func test_every_pose_draws_with_its_own_silhouette() -> void:
	var visual: OzzieVisual = OzzieVisual.new()
	add_child(visual)
	var draws: Array[int] = [0]
	visual.draw.connect(func() -> void: draws[0] += 1)
	var seen: Array[Rect2] = []
	for pose: OzzieVisual.Pose in OzzieVisual.Pose.values():
		visual.pose = pose
		draws[0] = 0
		await get_tree().process_frame
		await get_tree().process_frame
		check(draws[0] > 0, "pose %d is drawn" % pose)
		var bounds: Rect2 = visual.get_silhouette_bounds()
		check(not seen.has(bounds), "pose %d has its own silhouette" % pose)
		seen.append(bounds)


func test_ozzie_forwards_pose_and_facing() -> void:
	var ozzie: Ozzie = OZZIE_SCENE.instantiate()
	add_child(ozzie)
	var visual: OzzieVisual = ozzie.get_node("Visual")
	for pose: OzzieVisual.Pose in OzzieVisual.Pose.values():
		ozzie.set_pose(pose)
		check_eq(int(visual.pose), int(pose), "pose")
		for direction: Vector2 in [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT]:
			ozzie.facing = direction
			var nose: Vector2 = Vector2.RIGHT.rotated(visual.rotation)
			check(nose.is_equal_approx(direction), "pose %d faces %s" % [pose, direction])


func test_running_silhouette_stays_near_the_designed_size() -> void:
	var visual: OzzieVisual = OzzieVisual.new()
	visual.speed = OzzieVisual.FULL_STRIDE_SPEED
	for tick: int in 120:
		visual.advance(1.0 / 60.0)
		var bounds: Rect2 = visual.get_silhouette_bounds()
		check(absf(bounds.size.x - 42.0) <= 4.0, "length is %.1f" % bounds.size.x)
		check(absf(bounds.size.y - 34.0) <= 4.0, "width is %.1f" % bounds.size.y)
	visual.free()


func test_paws_move_only_with_speed_and_the_tail_always_wags() -> void:
	var visual: OzzieVisual = OzzieVisual.new()
	var paws: Array[Vector3] = visual._paws()
	var tail: Array[Vector3] = visual._tail()
	visual.advance(0.1)
	check(visual._paws() == paws, "paws rest while standing")
	check(visual._tail() != tail, "tail wags while standing")
	visual.speed = OzzieVisual.FULL_STRIDE_SPEED
	visual.advance(0.05)
	check(visual._paws() != paws, "paws alternate while running")
	visual.free()


func test_brake_squats_only_while_ozzie_can_brake() -> void:
	var ozzie: Ozzie = OZZIE_SCENE.instantiate()
	add_child(ozzie)
	var visual: OzzieVisual = ozzie.get_node("Visual")
	Input.action_press(OzzieVisual.BRAKE_ACTION)
	visual._process(0.0)
	check(visual.is_squatting, "squats when braking")
	ozzie.is_halted = true
	visual._process(0.0)
	check(not visual.is_squatting, "no squat while halted")
	ozzie.is_halted = false
	ozzie.start_lunge(100.0, 5)
	visual._process(0.0)
	check(not visual.is_squatting, "no squat while lunging")
	Input.action_release(OzzieVisual.BRAKE_ACTION)
