## Stage 2 loop: verdict → response, armory gear, armor, loadout carry-over, objective, extraction, wipe.
extends GutTest

var _world: Node3D


func _player(class_id: StringName, peer: int = 1) -> Player:
	var player: Player = (load("res://scenes/shared/player/player.tscn") as PackedScene).instantiate() as Player
	player.apply_class(ClassCatalog.get_data(class_id))
	player.peer_id = peer
	_world.add_child(player)
	player.set_physics_process(false)
	player.get_weapons().set_physics_process(false)
	return player


func _rack(kind: ArmoryItem.Kind, weapon: StringName = &"rifle") -> ArmoryItem:
	var item: ArmoryItem = ArmoryItem.new()
	item.kind = kind
	item.weapon_id = weapon
	_world.add_child(item)
	return item


func before_each() -> void:
	MissionDirector.reset()
	MissionDirector.scene_changes_enabled = false
	Career.persist = false
	Career.reset()
	Career.award(1, 5000, "test rank")   # armory racks are rank-gated; rank is covered in test_career
	_world = Node3D.new()
	add_child_autofree(_world)


func after_each() -> void:
	MissionDirector.reset()
	MissionDirector.scene_changes_enabled = true
	GameState.reset()


func test_genuine_and_ambush_verdicts_open_a_response() -> void:
	EventBus.call_classified.emit(&"call_x", &"prank")
	assert_eq(MissionDirector.state, MissionDirector.State.IDLE, "pranks do not deploy")
	EventBus.call_classified.emit(&"call_x", &"genuine")
	assert_eq(MissionDirector.state, MissionDirector.State.RESPONSE)
	assert_string_contains(MissionDirector.objective_text, "armory")
	var genuine: float = MissionDirector.difficulty
	MissionDirector.reset()
	EventBus.call_classified.emit(&"call_y", &"ambush")
	assert_gt(MissionDirector.difficulty, genuine, "ambushes are tougher")


func test_deploy_requires_response() -> void:
	assert_false(MissionDirector.deploy())
	MissionDirector.start_response(&"call_x", &"genuine")
	assert_eq(MissionDirector.selected_approach, &"silent", "solo response uses an immediate approach fallback")
	assert_true(MissionDirector.deploy())
	assert_eq(MissionDirector.state, MissionDirector.State.DEPLOYED)
	assert_eq(GameState.phase, GameState.Phase.FIELD)


func test_weapon_rack_respects_class() -> void:
	var breacher: Player = _player(&"breacher")
	var rifle: ArmoryItem = _rack(ArmoryItem.Kind.WEAPON, &"rifle")
	var smg: ArmoryItem = _rack(ArmoryItem.Kind.WEAPON, &"smg")
	assert_true(rifle._can_interact(1))
	rifle._on_interact(1)
	assert_eq(breacher.get_weapons().primary_id, &"rifle")
	assert_eq(breacher.get_weapons().primary_mag, WeaponCatalog.get_data(&"rifle").magazine_size)
	assert_false(smg._can_interact(1), "SMG is Tech only")
	assert_string_contains(smg.get_prompt_text(), "only")


func test_ammo_crate_refills() -> void:
	var tech: Player = _player(&"tech")
	tech.get_weapons().set_weapon(WeaponData.Slot.PRIMARY, &"smg")
	tech.get_weapons().primary_mag = 2
	tech.get_weapons().primary_reserve = 0
	_rack(ArmoryItem.Kind.AMMO)._on_interact(1)
	assert_eq(tech.get_weapons().primary_mag, 30)
	assert_eq(tech.get_weapons().primary_reserve, WeaponCatalog.get_data(&"smg").max_reserve)


func test_armor_absorbs_body_hits_not_head() -> void:
	var medic: Player = _player(&"medic")  # 5 % resistance
	var health: HealthComponent = medic.get_health()
	_rack(ArmoryItem.Kind.ARMOR)._on_interact(1)
	assert_eq(health.armor, HealthComponent.MAX_ARMOR)
	var taken: float = health.apply_damage(40.0, HealthComponent.HitZone.TORSO)
	assert_almost_eq(taken, 40.0 * 0.95 * (1.0 - HealthComponent.ARMOR_ABSORB), 0.01)
	assert_lt(health.armor, HealthComponent.MAX_ARMOR)
	var armor_before: float = health.armor
	health.apply_damage(10.0, HealthComponent.HitZone.HEAD)
	assert_eq(health.armor, armor_before, "head shots bypass the vest")


func test_loadout_survives_level_change() -> void:
	var breacher: Player = _player(&"breacher")
	breacher.get_weapons().set_weapon(WeaponData.Slot.PRIMARY, &"rifle")
	breacher.get_weapons().primary_mag = 11
	breacher.get_health().give_armor(60.0)
	MissionDirector.save_loadouts()
	breacher.free()
	var again: Player = _player(&"breacher")
	assert_eq(again.get_weapons().primary_id, &"rifle", "not the class default shotgun")
	assert_eq(again.get_weapons().primary_mag, 11)
	assert_eq(again.get_health().armor, 60.0)


func test_scaled_archetypes_are_harder_and_do_not_touch_the_original() -> void:
	var base: ArchetypeData = load("res://data/ai/archetypes/cultist_gunman.tres") as ArchetypeData
	var hard: ArchetypeData = EnemySpawner.scaled_archetype(base, 1.35)
	assert_ne(hard, base)
	assert_gt(hard.max_hp, base.max_hp)
	assert_gt(hard.accuracy, base.accuracy)
	assert_gt(hard.damage, base.damage)
	assert_eq(base.max_hp, 120.0)
	assert_eq(EnemySpawner.scaled_archetype(base, 1.0), base)


func test_objective_secured_then_extraction() -> void:
	MissionDirector.start_response(&"call_x", &"genuine")
	MissionDirector.deploy()
	MissionDirector.report_hostiles(3, 5)
	assert_eq(MissionDirector.hostiles_left, 3)
	assert_eq(MissionDirector.state, MissionDirector.State.DEPLOYED)
	MissionDirector.report_hostiles(0, 5)
	assert_eq(MissionDirector.state, MissionDirector.State.SECURED)
	MissionDirector._kills = 5   # the kill events the hostiles would have fired
	var trust: int = MissionDirector.public_trust
	var xp_before: int = Career.xp
	assert_true(MissionDirector.extract())
	assert_gt(MissionDirector.public_trust, trust, "clearing the scene raises public trust")
	assert_gt(Career.xp, xp_before, "the mission report awards XP")
	assert_eq(MissionDirector.state, MissionDirector.State.IDLE)
	assert_eq(GameState.phase, GameState.Phase.DISPATCH)


func test_mission_controller_extracts_team_at_van() -> void:
	var player: Player = _player(&"tech")
	var van: Marker3D = Marker3D.new()
	_world.add_child(van)
	van.global_position = Vector3(20, 0, 0)
	var controller: MissionController = MissionController.new()
	controller.extraction_point = van
	controller.start_response_if_idle = false
	_world.add_child(controller)
	MissionDirector.start_response(&"call_x", &"genuine")
	MissionDirector.deploy()
	MissionDirector.report_hostiles(0, 2)
	assert_false(controller._team_at_extraction())
	player.global_position = Vector3(19, 0, 1)
	assert_true(controller._team_at_extraction())


func test_mission_controller_ignores_entities_in_another_world() -> void:
	var local_player: Player = _player(&"tech")
	var van: Marker3D = Marker3D.new()
	_world.add_child(van)
	var controller: MissionController = MissionController.new()
	controller.extraction_point = van
	controller.start_response_if_idle = false
	_world.add_child(controller)
	controller.set_physics_process(false)
	local_player.global_position = Vector3(1, 0, 0)
	var other_viewport: SubViewport = SubViewport.new()
	other_viewport.own_world_3d = true
	add_child_autofree(other_viewport)
	var foreign_player: Player = (load("res://scenes/shared/player/player.tscn") as PackedScene).instantiate() as Player
	other_viewport.add_child(foreign_player)
	foreign_player.set_physics_process(false)
	foreign_player.global_position = Vector3(50, 0, 0)
	assert_true(controller._team_at_extraction())
	var foreign_hostile: HostileAgent = (load("res://scenes/field/enemies/hostile.tscn") as PackedScene).instantiate() as HostileAgent
	other_viewport.add_child(foreign_hostile)
	foreign_hostile.set_physics_process(false)
	foreign_hostile.runner.enabled = false
	MissionDirector.start_response(&"call_x", &"genuine")
	MissionDirector.deploy()
	controller._physics_process(0.6)
	assert_eq(MissionDirector.hostiles_total, 0)


func test_team_wipe_fails_the_mission() -> void:
	var player: Player = _player(&"medic")
	MissionDirector.start_response(&"call_x", &"genuine")
	MissionDirector.deploy()
	player.get_health().apply_damage(1000.0)
	var trust: int = MissionDirector.public_trust
	MissionDirector._process(MissionDirector.WIPE_GRACE_SEC + 0.1)
	assert_eq(MissionDirector.state, MissionDirector.State.FAILED)
	assert_eq(MissionDirector.public_trust, trust + MissionDirector.TRUST_FAILURE)


func test_deploy_door_locked_until_response() -> void:
	var door: DeployDoor = DeployDoor.new()
	_world.add_child(door)
	assert_false(door._can_interact(1))
	assert_string_contains(door.get_prompt_text(), "locked")
	MissionDirector.start_response(&"call_x", &"genuine")
	assert_true(door._can_interact(1))
	door._on_interact(1)
	assert_eq(MissionDirector.state, MissionDirector.State.DEPLOYED)


func _floor() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(20, 0.2, 20)
	shape.shape = box
	floor_body.add_child(shape)
	_world.add_child(floor_body)
	floor_body.global_position = Vector3(0, -0.1, 0)


func _clear_pickups() -> void:
	for item: WeaponPickup in WorldItems.pickups():
		WorldItems.remove(item.name)
	await wait_frames(2)


func test_returning_to_station_hands_weapons_back() -> void:
	var tech: Player = _player(&"tech")
	tech.get_weapons().set_weapon(WeaponData.Slot.PRIMARY, &"rifle")
	MissionDirector.start_response(&"call_x", &"genuine")
	MissionDirector.deploy()
	assert_false(MissionDirector.get_loadout(1).is_empty(), "gear goes into the mission")
	MissionDirector.report_hostiles(0, 3)
	MissionDirector.extract()
	assert_true(MissionDirector.get_loadout(1).is_empty(), "nothing is carried back to the station")
	tech.free()
	var back: Player = _player(&"tech")
	assert_false(back.get_weapons().has_weapon(WeaponData.Slot.PRIMARY))


func test_drop_and_pick_up_weapon() -> void:
	_floor()
	var owner_player: Player = _player(&"breacher")
	var weapons: WeaponHolder = owner_player.get_weapons()
	weapons.set_weapon(WeaponData.Slot.PRIMARY, &"shotgun")
	weapons.primary_mag = 3
	await wait_physics_frames(2)
	assert_false(weapons.host_drop(2, WeaponData.Slot.PRIMARY), "only the owner can drop")
	assert_true(weapons.host_drop(1, WeaponData.Slot.PRIMARY))
	assert_false(weapons.has_weapon(WeaponData.Slot.PRIMARY))
	var pickups: Array[WeaponPickup] = WorldItems.pickups()
	assert_eq(pickups.size(), 1)
	var pickup: WeaponPickup = pickups[0]
	assert_eq(pickup.weapon_id, &"shotgun")
	assert_eq(pickup.magazine, 3, "keeps its ammo")
	assert_almost_eq(pickup.global_position.y, 0.0, 0.05, "lands on the floor")
	assert_true(pickup._can_interact(1))
	pickup._on_interact(1)
	assert_eq(weapons.primary_id, &"shotgun")
	assert_eq(weapons.primary_mag, 3)
	await wait_seconds(0.4)
	assert_eq(WorldItems.pickups().size(), 0, "removed after pickup")


func test_pickup_swaps_with_carried_weapon() -> void:
	var owner_player: Player = _player(&"breacher")
	var weapons: WeaponHolder = owner_player.get_weapons()
	weapons.set_weapon(WeaponData.Slot.PRIMARY, &"rifle")
	var pickup_name: String = WorldItems.spawn_weapon(&"shotgun", 5, 10, Vector3(1, 0, 0), 0.0)
	var pickup: WeaponPickup = WorldItems.find(pickup_name)
	pickup._on_interact(1)
	assert_eq(weapons.primary_id, &"shotgun")
	var dropped: Array[StringName] = []
	for item: WeaponPickup in WorldItems.pickups():
		dropped.append(item.weapon_id)
	assert_true(&"rifle" in dropped, "the rifle is left on the floor")
	await wait_seconds(0.4)
	await _clear_pickups()


func test_class_restricted_pickup() -> void:
	_player(&"breacher")
	var pickup_name: String = WorldItems.spawn_weapon(&"smg", 30, 90, Vector3.ZERO, 0.0)
	assert_false(WorldItems.find(pickup_name)._can_interact(1), "SMG is Tech only")
	await _clear_pickups()


func test_jump() -> void:
	_floor()
	var player: Player = _player(&"tech")
	player.global_position = Vector3(0, 0.05, 0)
	player.get_input().enabled = false
	player.set_physics_process(true)
	await wait_physics_frames(10)
	assert_true(player.is_on_floor())
	assert_true(player.can_jump())
	var stamina_before: float = player.stamina
	player.set_physics_process(false)
	player.get_input().jump_just_pressed = true
	player._update_movement(1.0 / 60.0)
	player.get_input().jump_just_pressed = false
	assert_gt(player.velocity.y, 3.0)
	assert_lt(player.stamina, stamina_before, "jumping costs stamina")
	player.set_physics_process(true)
	var peak: float = 0.0
	for i: int in 40:
		await get_tree().physics_frame
		peak = maxf(peak, player.global_position.y)
	assert_between(peak, 0.6, 1.3, "about a metre high (%.2f)" % peak)
	player.stance = Player.Stance.CROUCH
	assert_false(player.can_jump(), "no jumping while crouched")


# --- mission kinds, scoring and early extraction -------------------------------------------------

func test_mission_kind_follows_the_hidden_truth() -> void:
	assert_eq(MissionDirector.kind_for_truth(CallData.Truth.GENUINE), &"raid")
	assert_eq(MissionDirector.kind_for_truth(CallData.Truth.DIVERSION), &"raid")
	assert_eq(MissionDirector.kind_for_truth(CallData.Truth.AMBUSH), &"ambush")
	assert_eq(MissionDirector.kind_for_truth(CallData.Truth.PRANK), &"arrest")
	assert_eq(MissionDirector.kind_for_truth(CallData.Truth.PARANORMAL), &"empty")
	assert_gt(MissionDirector.KIND_DIFFICULTY[&"ambush"], MissionDirector.KIND_DIFFICULTY[&"raid"], "ambushes are harder")


func test_dialogue_can_dispatch_the_team() -> void:
	var call: CallData = load("res://data/calls/shift1/call_willow_court.tres") as CallData
	CallDirector.register_call(call)
	EventBus.call_event.emit(call.id, &"dispatch_units")
	assert_eq(MissionDirector.state, MissionDirector.State.RESPONSE, "units were dispatched from the conversation")
	assert_eq(MissionDirector.mission_kind, &"ambush", "the caller lied: it is an ambush")
	assert_eq(MissionDirector.mission_scene, MissionDirector.SUBURB)


func test_dialogue_arrest_dispatch_opens_an_arrest_mission() -> void:
	var call: CallData = load("res://data/calls/shift1/call_lost_child.tres") as CallData
	CallDirector.register_call(call)
	EventBus.call_event.emit(call.id, &"dispatch_arrest")
	assert_eq(MissionDirector.state, MissionDirector.State.RESPONSE)
	assert_eq(MissionDirector.mission_kind, &"arrest")
	assert_string_contains(MissionDirector.objective_for_kind(&"arrest"), "arrest")


func test_highway_crash_opens_noncombat_rescue_at_its_reported_location() -> void:
	var call: CallData = load("res://data/calls/shift1/call_highway_crash.tres") as CallData
	CallDirector.register_call(call)
	MissionDirector.start_response(call.id, &"genuine")
	assert_eq(MissionDirector.mission_scene, MissionDirector.OVERPASS)
	assert_eq(MissionDirector.mission_kind, &"assist")
	assert_eq(MissionDirector.mission_name(), call.caller_location_name)
	assert_true(MissionDirector.deploy())
	assert_eq(MissionDirector.state, MissionDirector.State.DEPLOYED)
	MissionDirector.report_hostiles(0, 0)
	assert_eq(MissionDirector.state, MissionDirector.State.DEPLOYED, "zero enemies do not auto-complete a rescue")
	MissionDirector.complete_assist()
	assert_eq(MissionDirector.state, MissionDirector.State.SECURED)
	assert_string_contains(MissionDirector.objective_text, "police van")
	assert_true(MissionDirector.extract())
	assert_eq(MissionDirector.state, MissionDirector.State.IDLE)


func test_rescue_rewards_completion_and_penalizes_early_departure() -> void:
	var done: Dictionary = MissionDirector.score_mission(&"assist", 0, 0, 0, 0, 0, true)
	var abandoned: Dictionary = MissionDirector.score_mission(&"assist", 0, 0, 0, 0, 0)
	var completed_xp: int = done["xp"]
	var completed_trust: int = done["trust"]
	var abandoned_xp: int = abandoned["xp"]
	var abandoned_trust: int = abandoned["trust"]
	assert_gt(completed_xp, 0)
	assert_gt(completed_trust, 0)
	assert_lt(abandoned_xp, 0)
	assert_lt(abandoned_trust, 0)


func test_reservoir_and_barn_calls_use_existing_maps() -> void:
	assert_eq(MissionDirector.CALL_MISSIONS[&"call_drowned_voice"], MissionDirector.PUMP_STATION)
	assert_eq(MissionDirector.CALL_MISSIONS[&"call_barn_fire"], MissionDirector.FARMHOUSE)


func test_verdict_xp_rewards_the_truth() -> void:
	CallDirector.call_history[&"call_test"] = {"truth": CallData.Truth.PRANK}
	var before: int = Career.xp
	EventBus.call_classified.emit(&"call_test", &"prank")
	assert_eq(Career.xp, before + MissionDirector.XP_CORRECT_VERDICT)
	before = Career.xp
	EventBus.call_classified.emit(&"call_test", &"genuine")
	assert_eq(Career.xp, maxi(before + MissionDirector.XP_WRONG_VERDICT, 0))
	CallDirector.call_history.erase(&"call_test")


func test_score_mission_rewards_scale_with_the_result() -> void:
	var full: Dictionary = MissionDirector.score_mission(&"raid", 5, 5, 0, 0, 0)
	var partial: Dictionary = MissionDirector.score_mission(&"raid", 5, 4, 0, 0, 0)
	var one_left: Dictionary = MissionDirector.score_mission(&"raid", 5, 4, 0, 0, 0)
	var none: Dictionary = MissionDirector.score_mission(&"raid", 5, 0, 0, 0, 0)
	var full_xp: int = full["xp"]
	var partial_xp: int = partial["xp"]
	var none_xp: int = none["xp"]
	assert_gt(full_xp, partial_xp, "clearing everything pays best")
	assert_gt(partial_xp, 0, "leaving one suspect still pays")
	var one_left_xp: int = one_left["xp"]
	assert_eq(partial_xp, one_left_xp)
	assert_lt(none_xp, 0, "leaving without engaging costs XP")
	var arrests: Dictionary = MissionDirector.score_mission(&"raid", 5, 0, 5, 0, 0)
	var arrests_xp: int = arrests["xp"]
	assert_gt(arrests_xp, full_xp, "arrests are worth more than kills")


func test_score_mission_punishes_unlawful_kills_and_casualties() -> void:
	var clean: Dictionary = MissionDirector.score_mission(&"arrest", 1, 0, 1, 0, 0)
	var shot: Dictionary = MissionDirector.score_mission(&"arrest", 1, 0, 0, 1, 0)
	var clean_xp: int = clean["xp"]
	var shot_xp: int = shot["xp"]
	var shot_trust: int = shot["trust"]
	assert_gt(clean_xp, 0)
	assert_lt(shot_xp, 0, "killing an unarmed prank caller is punished")
	assert_lt(shot_trust, 0)
	var downed: Dictionary = MissionDirector.score_mission(&"raid", 4, 4, 0, 0, 2)
	var downed_xp: int = downed["xp"]
	var fine: Dictionary = MissionDirector.score_mission(&"raid", 4, 4, 0, 0, 0)
	var fine_xp: int = fine["xp"]
	assert_lt(downed_xp, fine_xp, "officers going down costs XP")
	var empty: Dictionary = MissionDirector.score_mission(&"empty", 0, 0, 0, 0, 0)
	var empty_trust: int = empty["trust"]
	assert_lt(empty_trust, 0, "sending units to a paranormal call wastes them")


func test_extract_any_time_with_survivors_left() -> void:
	var player: Player = _player(&"tech")
	MissionDirector.start_response(&"call_x", &"genuine")
	MissionDirector.deploy()
	MissionDirector.report_hostiles(2, 5)
	MissionDirector._kills = 3
	var xp_before: int = Career.xp
	assert_true(MissionDirector.extract(), "the team can leave with suspects still up")
	assert_gt(Career.xp, xp_before)
	assert_eq(MissionDirector.state, MissionDirector.State.IDLE)
	player.free()


func test_spawn_points_filter_by_mission_kind() -> void:
	var point: EnemySpawnPoint = EnemySpawnPoint.new()
	assert_true(point.is_used_by(&"raid"), "untagged points are the default force")
	assert_true(point.is_used_by(&"ambush"))
	assert_false(point.is_used_by(&"arrest"))
	assert_false(point.is_used_by(&"empty"))
	point.mission_kinds = [&"arrest"] as Array[StringName]
	assert_true(point.is_used_by(&"arrest"))
	assert_false(point.is_used_by(&"raid"))
	point.free()


func test_shift_progress_and_completion() -> void:
	MissionDirector.set_calls_total(15)
	assert_eq(MissionDirector.calls_total, 15)
	CallDirector.call_history[&"call_test"] = {"truth": CallData.Truth.GENUINE}
	EventBus.call_classified.emit(&"call_test", &"genuine")
	assert_eq(MissionDirector.calls_handled, 1)
	CallDirector.call_history.erase(&"call_test")
	MissionDirector.reset()
	var xp_before: int = Career.xp
	MissionDirector.complete_shift()
	assert_eq(MissionDirector.shift_number, 2, "the next shift starts")
	assert_gt(Career.xp, xp_before, "finishing a shift pays a bonus")
	assert_eq(MissionDirector.calls_handled, 0)


func test_every_field_exhibit_case_has_one_match_and_penalizes_a_bad_submission() -> void:
	for id: StringName in MissionDirector.FieldCases.SURVEYS:
		MissionDirector.reset()
		var path: String = MissionDirector.CALL_MISSIONS.get(id, MissionDirector.DEFAULT_MISSION)
		MissionDirector._sync_state(MissionDirector.State.DEPLOYED, path, id, &"trace", 1, "")
		var controller := MissionController.new()
		controller.start_response_if_idle = false
		_world.add_child(controller)
		var match_node: Interactable
		var other: Interactable
		var matches := 0
		for child in controller.get_children():
			var exhibit := child as MissionController.FieldExhibit
			assert_not_null(exhibit, str(id))
			if exhibit.matches_lead:
				matches += 1
				match_node = exhibit
			else:
				other = exhibit
		assert_eq(controller.get_child_count(), 3, str(id))
		assert_eq(matches, 1, str(id))
		MissionDirector.report_hostiles(0, 3)
		other._on_interact(1)
		assert_eq(MissionDirector.state, MissionDirector.State.DEPLOYED)
		assert_eq(MissionDirector._field_mismatches, 1)
		match_node._on_interact(1)
		assert_eq(MissionDirector.state, MissionDirector.State.SECURED)
		controller.free()


func test_post_call_routes_and_extraction_outcomes() -> void:
	for id: StringName in MissionDirector.FieldCases.EVACUATIONS:
		var folder := "slice" if id == &"call_closet_monster" else "shift1"
		var call := load("res://data/calls/%s/%s.tres" % [folder, id]) as CallData
		CallDirector.register_call(call)
		MissionDirector.start_response(id, &"genuine")
		assert_eq(MissionDirector.mission_kind, &"evacuate", str(id))
		assert_true(MissionDirector.deploy())
		MissionDirector.report_hostiles(0, 4)
		assert_eq(MissionDirector.state, MissionDirector.State.DEPLOYED)
		assert_true(MissionDirector.extract())
		assert_eq(str(MissionDirector._mission_outcomes[id]["state"]), "abandoned")
	for id: StringName in [&"call_interrogation", &"call_last_call"]:
		MissionDirector.start_response(id, &"genuine")
		assert_eq(MissionDirector.state, MissionDirector.State.IDLE)
	MissionDirector.start_response(&"test_prank", &"prank")
	assert_true(MissionDirector.deploy())
	MissionDirector.report_hostiles(0, 1)
	assert_eq(MissionDirector.state, MissionDirector.State.FAILED)


func test_survivor_follows_the_guides_footsteps_and_waits_if_the_guide_runs_off() -> void:
	var call := load("res://data/calls/shift1/call_home_invasion.tres") as CallData
	CallDirector.register_call(call)
	MissionDirector.start_response(call.id, &"genuine")
	assert_true(MissionDirector.deploy())
	var level := (load(MissionDirector.SUBURB) as PackedScene).instantiate() as Node3D
	for path: String in ["PlayerSpawner", "EnemySpawner"]:
		level.get_node(path).free()
	var nav := level.get_node("Navigation") as MissionNavigation
	_world.add_child(level)
	await nav.navigation_ready
	await get_tree().physics_frame
	NavigationServer3D.map_force_update(level.get_world_3d().navigation_map)
	var escort := level.get_node("MissionController/Survivor") as MissionController.SurvivorEscort
	var player := _player(&"tech")
	player.global_position = escort.global_position
	escort._on_interact(1)
	player.global_position = Vector3(-38, 0, 5)
	escort._physics_process(0.1)
	assert_eq(escort._guide_id, 0, "losing the guide stops the survivor")
	assert_eq(MissionDirector.state, MissionDirector.State.DEPLOYED)
	player.global_position = escort.global_position
	escort._on_interact(1)
	# Simulate a guide rounding corners and reaching the van. The survivor must also
	# traverse the route before the mission can be marked secure.
	var route: Array[Vector3] = [Vector3(-2, 0.1, -9), Vector3(-2, 0.1, 4), Vector3(-36, 0.1, 4)]
	for point in route:
		while player.global_position.distance_to(point) > 0.1:
			player.global_position = player.global_position.move_toward(point, 0.15)
			escort._physics_process(0.10)
	for tick in 30:
		if MissionDirector.state == MissionDirector.State.DEPLOYED:
			escort._physics_process(0.1)
	assert_eq(MissionDirector.state, MissionDirector.State.SECURED)
