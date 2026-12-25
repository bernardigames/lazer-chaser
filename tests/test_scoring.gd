extends "res://tests/base_test.gd"
## Rules from GDD_3D "Chase Flow and ZOOMIES".

const ChaseFlow: GDScript = preload("res://scripts/chase_flow.gd")
const Family: Dictionary = RoomLayout.Family


func test_three_family_chain_then_tease_pays_the_gdd_example() -> void:
	var flow: ChaseFlow = ChaseFlow.new()
	check_eq(flow.add_trick(Family.OVER, "Couch Leap!"), 50, "first trick at x1")
	check_eq(flow.add_trick(Family.UNDER, "Under the Table!"), 100, "second family at x2")
	check_eq(flow.add_trick(Family.AROUND, "Tight Drift!"), 150, "third family at x3")
	check_eq(flow.add_almost(), 300, "successful tease at x4")
	check_eq(flow.score(), 600, "total")
	check_near(flow.meter, 12.0 * 3.0 + 10.0 + 15.0, 0.001, "meter includes the chain bonus")


func test_same_family_refreshes_without_raising_combo() -> void:
	var flow: ChaseFlow = ChaseFlow.new()
	flow.add_trick(Family.UNDER, "a")
	flow.add_trick(Family.OVER, "b")
	flow.tick(3.0, 1.0, 4.0, false)
	check_eq(flow.add_trick(Family.OVER, "b"), 100, "same family stays at x2")
	flow.tick(3.0, 1.0, 4.0, false)
	check_eq(flow.combo, 2, "window was refreshed")
	flow.tick(1.1, 1.0, 4.0, false)
	check_eq(flow.combo, 1, "combo ends after four quiet seconds")
	check_eq(flow.add_trick(Family.UNDER, "a"), 50, "family history was cleared")


func test_combo_caps_at_five_and_zoomies_adds_a_sixth() -> void:
	var flow: ChaseFlow = ChaseFlow.new()
	for index: int in 5:
		flow.add_almost()
	check_eq(flow.combo, 5, "cap")
	while not flow.in_zoomies():
		flow.add_biscuit()
	check_eq(flow.multiplier(), 6, "burst bonus level")


func test_hot_trail_pays_ten_points_and_four_meter_a_second() -> void:
	var flow: ChaseFlow = ChaseFlow.new()
	for index: int in 120:
		flow.tick(1.0 / 60.0, 2.9, 4.0, false)
	check_eq(flow.score(), 20, "two hot seconds")
	check_near(flow.meter, 8.0, 0.01, "meter")
	check_near(flow.longest_streak, 2.0, 0.01, "streak")
	for index: int in 60:
		flow.tick(1.0 / 60.0, 3.1, 4.0, false)
	check_eq(flow.score(), 20, "no pay outside the band")
	check_near(flow.streak, 2.0, 0.01, "streak survives a short gap")
	flow.tick(0.1, 1.0, 0.5, false)
	check(not flow.hot, "standing still is not hot")


func test_streak_and_combo_reset_after_grace_but_meter_stays() -> void:
	var flow: ChaseFlow = ChaseFlow.new()
	flow.add_trick(Family.OVER, "a")
	flow.add_trick(Family.UNDER, "b")
	flow.tick(0.5, 1.0, 4.0, false)
	var meter: float = flow.meter
	flow.tick(1.4, 5.0, 4.0, false)
	check_eq(flow.combo, 2, "inside the grace")
	flow.tick(5.0, 5.0, 4.0, true)
	flow = ChaseFlow.new()
	flow.add_trick(Family.OVER, "a")
	flow.add_trick(Family.UNDER, "b")
	flow.tick(0.5, 1.0, 4.0, false)
	flow.tick(1.0, 5.0, 4.0, true)
	flow.tick(1.0, 5.0, 4.0, true)
	check(flow.streak > 0.0, "a tease freezes the grace")
	flow.tick(1.6, 5.0, 4.0, false)
	check_eq(flow.combo, 1, "combo reset")
	check_near(flow.streak, 0.0, 0.0, "streak reset")
	check_near(flow.meter, meter, 0.001, "meter kept")


func test_zoomies_starts_by_itself_lasts_five_seconds_and_never_refills() -> void:
	var flow: ChaseFlow = ChaseFlow.new()
	var started: Array[int] = [0]
	var ended: Array[int] = [0]
	flow.zoomies_started.connect(func() -> void: started[0] += 1)
	flow.zoomies_ended.connect(func() -> void: ended[0] += 1)
	for index: int in 7:
		flow.add_biscuit()
	check_eq(started[0], 1, "burst at 100 units")
	check_near(flow.meter_fraction(), 1.0, 0.001, "bar is full")
	flow.add_trick(Family.OVER, "a")
	flow.tick(4.9, 1.0, 4.0, false)
	check(flow.in_zoomies(), "still bursting")
	flow.tick(0.1, 9.0, 4.0, false)
	check_eq(ended[0], 1, "burst over")
	check_near(flow.meter, 0.0, 0.0, "nothing was refilled during the burst")


func test_favorite_trick_and_reset() -> void:
	var flow: ChaseFlow = ChaseFlow.new()
	check_eq(flow.favorite_trick(), "", "no tricks yet")
	flow.add_trick(Family.OVER, "Couch Leap!")
	flow.add_trick(Family.AROUND, "Tight Drift!")
	flow.add_trick(Family.AROUND, "Tight Drift!")
	check_eq(flow.favorite_trick(), "Tight Drift!", "most repeated")
	flow.reset()
	check_eq(flow.score(), 0, "score")
	check_eq(flow.combo, 1, "combo")
	check_eq(flow.trick_total(), 0, "tricks")
