extends GutTest


func before_each() -> void:
	CallDirector.reset()
	CallDirector.registered_calls.clear()
	MissionDirector.reset()
	MissionDirector.scene_changes_enabled = false
	GameState.reset()
	Career.persist = false


func after_each() -> void:
	CallDirector.reset()
	CallDirector.registered_calls.clear()
	MissionDirector.reset()
	MissionDirector.scene_changes_enabled = true
	GameState.reset()
	Career.persist = true


func test_station_intro_callback_rescue_and_reservoir_in_order() -> void:
	var station: PackedScene = load(MissionDirector.STATION_SCENE) as PackedScene
	var world: Node3D = station.instantiate() as Node3D
	add_child_autofree(world)
	var setup: DispatchSetup = world.get_node("DispatchSetup") as DispatchSetup
	setup.set_process(false)
	var intro: OpeningIntro = setup.get_node_or_null("OpeningIntro") as OpeningIntro
	assert_not_null(intro)
	if intro == null:
		return
	setup._pace_calls(2.1)
	assert_eq(CallDirector.current_state, CallDirector.CallState.IDLE)
	intro._finish()
	setup._pace_calls(2.1)
	assert_eq(CallDirector.active_call_id, OpeningCalls.CRASH)
	CallDirector._on_call_missed()
	assert_eq(CallDirector.opening_callback, OpeningCalls.CRASH)
	CallDirector.request_opening_callback()
	assert_eq(CallDirector.current_state, CallDirector.CallState.CONNECTED)
	CallDirector.request_hangup_call()
	assert_eq(CallDirector.opening_callback, OpeningCalls.CRASH, "hangup before location is recoverable")
	CallDirector.request_opening_callback()
	_choose(&"where")
	_choose(&"lights")
	_choose(&"end_units")
	CallDirector.dialogue_runner.tick(14.0)
	assert_eq(CallDirector.current_state, CallDirector.CallState.ASSESSMENT)
	CallDirector.request_classify_call(OpeningCalls.CRASH, &"prank")
	assert_eq(MissionDirector.mission_kind, &"assist")
	assert_true(MissionDirector.deploy())
	assert_eq(MissionDirector.objective_text, "Go to the marked driver.")
	MissionDirector.complete_assist()
	assert_true(MissionDirector.extract())
	assert_string_contains(MissionDirector.opening_report, "Driver stabilized")
	setup._pace_calls(2.1)
	assert_eq(CallDirector.active_call_id, OpeningCalls.RESERVOIR)
	CallDirector.request_answer_call(OpeningCalls.RESERVOIR)
	_choose(&"where")
	_choose(&"tech_record")
	CallDirector.dialogue_runner.tick(14.0)
	CallDirector.request_hangup_call()
	CallDirector.request_classify_call(OpeningCalls.RESERVOIR, &"paranormal")
	assert_true(CallDirector.opening_investigation_pending)
	assert_eq(MissionDirector.state, MissionDirector.State.IDLE)
	CallDirector.resolve_opening_investigation(true)
	assert_eq(MissionDirector.mission_kind, &"investigate")
	assert_true(MissionDirector.deploy())
	var lake: PackedScene = load(MissionDirector.LAKE_HOUSE) as PackedScene
	var lake_world: Node3D = lake.instantiate() as Node3D
	add_child_autofree(lake_world)
	var lake_events: LakeHouseEvents = lake_world.get_node("Encounter/LakeHouseEvents") as LakeHouseEvents
	assert_false(lake_events.remains.enabled)
	MissionDirector.discover_lake_basement()
	assert_true(lake_events.remains.enabled)
	lake_events.remains._complete_burial(1)
	assert_eq(MissionDirector.state, MissionDirector.State.SECURED)
	assert_true(MissionDirector.extract())
	assert_string_contains(MissionDirector.opening_report, "remains laid to rest")
	assert_string_contains(MissionDirector.opening_report, "1987 archive")
	assert_false(CallDirector.opening_in_progress())


func test_early_extraction_does_not_award_investigation_success() -> void:
	var report: Dictionary = MissionDirector.score_mission(&"investigate", 0, 0, 0, 0, 0, false)
	var xp: int = report["xp"]
	assert_lt(xp, 0)


func test_both_opening_graphs_validate_for_demo_and_full_game() -> void:
	for folder: String in ["shift1", "demo"]:
		for id: StringName in [OpeningCalls.CRASH, OpeningCalls.RESERVOIR]:
			var call: CallData = load("res://data/calls/%s/%s.tres" % [folder, id]) as CallData
			assert_not_null(call)
			var result: Dictionary = CallValidator.validate(call)
			var errors: PackedStringArray = result["errors"]
			assert_eq(errors.size(), 0, "%s: %s" % [id, errors])


func _choose(target: StringName) -> void:
	CallDirector.dialogue_runner.tick(14.0)
	var node: DialogueNode = CallDirector.dialogue_runner.current_node
	if node != null:
		for index: int in node.choices.size():
			var choice: DialogueChoice = node.choices[index]
			if choice.next == target and choice.required_class == &"":
				CallDirector.request_dialogue_choice(index)
				assert_eq(CallDirector.dialogue_runner.current_node_id, target)
				return
	fail_test("Could not reach %s" % target)
