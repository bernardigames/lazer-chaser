extends "res://tests/base_test.gd"
## The measured blockout from GDD_3D section 2, checked on live colliders.

const LivingRoom: GDScript = preload("res://scripts/living_room.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")


func _ray_height(main: Main, at: Vector2, from: float) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(at.x, from, at.y), Vector3(at.x, -0.5, at.y), 1
	)
	var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(query)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


func _underside(main: Main, at: Vector2) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(at.x, 0.05, at.y), Vector3(at.x, 2.0, at.y), 1
	)
	var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(query)
	return (hit["position"] as Vector3).y if not hit.is_empty() else INF


func test_play_surfaces_match_the_gdd() -> void:
	var main: Main = boot_game()
	await steps(3)
	for line: Array in [
		["couch seat", Vector2(-2, -3.0), 0.46], ["couch back", Vector2(-2, -3.6), 0.84],
		["couch arm", Vector2(-3.4, -3.0), 0.65], ["side table", Vector2(-4.62, -3.1), 0.70],
		["coffee table", Vector2(-2, -0.1), 0.54], ["tote", Vector2(0.55, -2.65), 0.48],
		["dining table", Vector2(3.6, 0), 0.78], ["north chair", Vector2(3.6, -1.6), 0.46],
		["south chair", Vector2(3.6, 1.6), 0.46], ["blanket", Vector2(-4, 2.6), 0.28],
		["ottoman", Vector2(0.2, 2.85), 0.44], ["floor", Vector2(1.6, 1.6), 0.0],
		["rug", Vector2(-2.0, 1.2), 0.0],
	]:
		check_near(_ray_height(main, line[1], 2.0), line[2], 0.012, line[0])


func test_undersides_leave_the_gdd_clearance() -> void:
	var main: Main = boot_game()
	await steps(3)
	for line: Array in [
		["coffee table", Vector2(-2, -0.1), 0.42], ["dining table", Vector2(3.6, 0), 0.64],
		["north chair", Vector2(3.6, -1.6), 0.36], ["south chair", Vector2(3.6, 1.6), 0.36],
	]:
		check_near(_underside(main, line[1]), line[2], 0.012, "%s underside" % line[0])
	check_near(Ozzie.STAND_HEIGHT, 0.58, 0.0, "standing body")
	check_near(Ozzie.LOW_HEIGHT, 0.30, 0.0, "ducked body")
	check_near(Ozzie.BODY_RADIUS, 0.20, 0.0, "body half width")


func test_room_is_enclosed_and_spawn_is_on_the_seat() -> void:
	var main: Main = boot_game()
	await steps(3)
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	for direction: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var from: Vector3 = Vector3(1.6, 1.4, 1.6)
		var hit: Dictionary = space.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, from + direction * 20.0, 1)
		)
		check(not hit.is_empty(), "wall toward %s" % direction)
		var at: Vector3 = hit["position"]
		var side: float = absf(at.x) if direction.x != 0.0 else absf(at.z)
		check_near(side, 6.0 if direction.x != 0.0 else 5.0, 0.02, "interior face %s" % direction)
	check(main.ozzie.global_position.distance_to(RoomLayout.SPAWN) < 0.03, "spawn")
	check(main.ozzie.can_stand(), "spawn is clear")


func test_loose_props_fly_never_block_and_reset_exactly() -> void:
	var main: Main = await boot_sandbox(Vector3(1.6, 0, 1.6))
	check_eq(main.room.props.size(), 6, "three pillows, two shoes and a bone")
	var homes: Array[Transform3D] = []
	for prop: RigidBody3D in main.room.props:
		homes.append(prop.global_transform)
		check(prop.collision_layer & main.ozzie.collision_mask == 0, "%s never blocks" % prop.name)
	for round_index: int in 2:
		for prop: RigidBody3D in main.room.props:
			var from: Vector3 = prop.global_position + Vector3(0.25, 0, 0.25)
			main.room.kick_props(from, Vector3(-3, 0, -3), 0.5, 1.0)
		await seconds(0.35)
		for prop: RigidBody3D in main.room.props:
			check(prop.displacement() > 0.05, "%s tumbled" % prop.name)
		await seconds(3.0)
		for prop: RigidBody3D in main.room.props:
			check(prop.global_position.y > -0.05, "%s stayed on the floor" % prop.name)
			check(prop.linear_velocity.length() < 0.3, "%s settled" % prop.name)
		main.room.reset()
		await steps(4)
		for index: int in main.room.props.size():
			var prop: RigidBody3D = main.room.props[index]
			check(prop.global_position.distance_to(homes[index].origin) < 0.01, "%s is home" % prop.name)
			check(prop.global_basis.is_equal_approx(homes[index].basis), "%s is upright" % prop.name)
			check(prop.linear_velocity.length() < 0.05, "%s is still" % prop.name)


func test_props_sleep_until_touched() -> void:
	var main: Main = boot_game()
	await seconds(2.0)
	for prop: RigidBody3D in main.room.props:
		check(prop.get("displacement").call() < 0.02, "%s has not crept" % prop.name)


func test_running_through_the_shoes_scatters_them() -> void:
	var main: Main = boot_game()
	await steps(2)
	main.start_run()
	await seconds(0.3)
	main.ozzie.reset()
	main.ozzie.controls_enabled = true
	main.ozzie.global_position = Vector3(1.0, 0, -3.45)
	main.ozzie.move_input = Vector3.RIGHT
	await seconds(0.6)
	check(main.ozzie.global_position.x > 2.9, "the shoes did not slow him down")
	for prop: RigidBody3D in main.room.props:
		if prop.kind == &"shoe":
			check(prop.displacement() > 0.2, "%s flew" % prop.name)


func test_biscuits_are_taken_once_and_come_back() -> void:
	var main: Main = boot_game()
	await steps(2)
	var spot: Vector3 = RoomLayout.biscuit_positions()[0]
	check_eq(main.room.biscuits_left(), 2, "two treats")
	check(main.room.take_biscuit(Vector3(spot.x + 0.3, 0, spot.z)).is_finite(), "picked up")
	check(not main.room.take_biscuit(Vector3(spot.x, 0, spot.z)).is_finite(), "only once")
	check_eq(main.room.biscuits_left(), 1, "one left")
	main.room.reset()
	check_eq(main.room.biscuits_left(), 2, "both back")
