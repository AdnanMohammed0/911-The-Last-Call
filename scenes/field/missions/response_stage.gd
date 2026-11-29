extends Node3D

const ResponseGate = preload("res://scenes/field/missions/response_gate.gd")
const WOMAN = preload("res://scenes/field/anomalies/drowned_woman.tscn")
const PROP_ROOT := "res://assets/3D/polyhaven/"

@export_enum("overpass", "pumping_station", "diner") var site: String = "overpass"
var _kit: LevelKit
var _structure: MissionNavigation
var _van: Node3D
var _surfaces: Dictionary[String, StandardMaterial3D] = {}


func _ready() -> void:
	_kit = LevelKit.new(self, false)
	_structure = MissionNavigation.new()
	_structure.name = "Navigation"
	_structure.bake_on_ready = site != "overpass"
	add_child(_structure)
	_make_environment()
	match site:
		"overpass": _overpass()
		"pumping_station": _pumping_station()
		"diner": _diner()
	_spawn_team()


func _overpass() -> void:
	_block("Wet Asphalt", Vector3(0,-0.3,-11), Vector3(30,0.6,48), "asphalt")
	for side: float in [-1.0, 1.0]:
		_block("Retaining Wall", Vector3(side*15,1.35,-9), Vector3(0.45,2.7,43), "concrete")
		_block("Overpass Pier", Vector3(side*8.2,2.6,-7), Vector3(1.5,5.2,2.1), "concrete")
		for lane_z: float in [6.0, 0.0, -6.0, -12.0, -18.0]:
			_block("Lane Stripe", Vector3(side*2.4,0.012,lane_z), Vector3(0.14,0.016,3.0), "yellow", false)
	_block("Bridge Deck", Vector3(0,5.3,-7), Vector3(31,0.65,7.5), "concrete")
	_block("Concrete Median", Vector3(-3.05,0.62,-9), Vector3(0.5,1.24,9), "concrete")
	_block("Blocked Lanes", Vector3(3.1,0.75,-9), Vector3(11.6,1.5,1.6), "concrete")
	_block("Guardrail", Vector3(-10,0.64,-7), Vector3(0.22,1.28,20), "steel")
	_block("West Lane Debris", Vector3(-6.55,0.72,-9), Vector3(7.0,1.44,1.7), "concrete")
	var shutter := _block("Service Gate", Vector3(-12.55,1.2,-4), Vector3(4.7,2.4,0.24), "steel")
	_gate("ServiceRelease", Vector3(-9.55,1.25,-4.4), shutter, "Raise the service gate")
	_plate("SERVICE GATE", Vector3(-12.55,2.68,-4))
	_plate("EAST DETOUR", Vector3(11.55,2.05,-7.6))
	for index in 8:
		var at := Vector3(-2.4 + index*1.57,1.1,-8.17)
		_block("Barrier Reflector", at, Vector3(0.85,0.19,0.045), "yellow", false)
	for at: Vector3 in [Vector3(8.7,0,-7.5), Vector3(10,0,-5.7), Vector3(11.8,0,-4.1)]:
		_prop("RoadBarricade", "res://assets/3D/stuff/road_barrier_collection.glb", at, 1.0)
	for x: float in [-4.5, 0.0, 4.5]:
		_block("Girder", Vector3(x,4.91,-7), Vector3(0.31,0.34,7.5), "steel", false)
	_plate("ROUTE 9  /  UNDERPASS", Vector3(0,4.6,-3.15))
	var wreck := ModelKit.place(self, "res://assets/3D/cars/fairheaven_lt_80_cop_cruiser_-_low_poly_model.glb",
		"Wreck", Vector3(-2.7,0.82,-17.8), 48, ModelKit.Fit.LONGEST, 4.8)
	if wreck != null:
		wreck.rotate_object_local(Vector3.FORWARD, 1.18)
	_block("Vehicle Debris", Vector3(-2.65,0.46,-17.8), Vector3(2.35,0.92,3.0), "", true)
	_prop("Generator", PROP_ROOT + "portable_generator/portable_generator_1k.gltf", Vector3(2.6,0,-17), 0.7)
	_prop("FirstAid", PROP_ROOT + "medical_box/medical_box_1k.gltf", Vector3(-5.4,0,-15.4), 0.42)
	_fill(Vector3(0,4,-2), Color("89aaff"), 1.45, 19)
	for at: Vector3 in [Vector3(-13.7,0,-21), Vector3(-11.8,0,-25), Vector3(-14.0,0,-28.5)]:
		_prop("TreeLine", "res://assets/tree.glb", at, 4.4)
	_fill(Vector3(-3,3,-17), Color("ffc97f"), 1.9, 14)
	var stalled_beacon := _fill(Vector3(-2.7,1.2,-18.7), Color("ff7e46"), 0.85, 5.3)
	var beacon := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	beacon.tween_property(stalled_beacon, "light_energy", 0.38, 1.2)
	beacon.tween_property(stalled_beacon, "light_energy", 0.85, 1.2)
	_fill(Vector3(11,2.9,-10), Color("a0c8ff"), 1.05, 11)
	_fill(Vector3(-12,2.4,-4), Color("ffc97f"), 1.15, 9)
	_make_van(Vector3(-8,0,9))
	var driver := RoadsideAssist.new()
	driver.crash_trail_enabled = false
	driver.name = "RoadsideAssist"
	driver.position = Vector3(-5.0,0,-16.8)
	add_child(driver)
	_ambience("res://audio/field/overpass_rain.mp3", Vector3(0,3,-5), 14.0, -12.0)


func _pumping_station() -> void:
	_block("Concrete Apron", Vector3(0,-0.3,-10), Vector3(30,0.6,48), "concrete")
	for side: float in [-1.0, 1.0]:
		_block("Pump Hall Wall", Vector3(side*8.3,1.7,-10), Vector3(0.38,3.4,20), "brick")
		_block("Channel Wall", Vector3(side*5,0.57,-26), Vector3(0.32,1.14,12), "concrete")
		_block("Front Wing", Vector3(side*5.55,1.7,0), Vector3(5.5,3.4,0.45), "brick")
		_block("Rear Wing", Vector3(side*4.95,1.7,-20), Vector3(6.2,3.4,0.45), "brick")
	_block("Pump Hall Roof", Vector3(0,3.5,-10), Vector3(17,0.4,20.6), "steel")
	_block("Filter Bank", Vector3(0,1.05,-8.1), Vector3(7,2.1,5.6), "steel")
	_block("Pump Bank A", Vector3(-5.65,0.55,-13), Vector3(3.0,1.1,3.2), "steel")
	_block("Pump Bank B", Vector3(5.65,0.55,-13), Vector3(3.0,1.1,3.2), "steel")
	var sluice := _block("Shore Sluice", Vector3(0,1.4,-20), Vector3(3.75,2.8,0.4), "steel")
	# Retaining walls prevent walking around the sluice from the road.
	for side: float in [-1.0, 1.0]:
		_block("Closed Perimeter", Vector3(side*12,1.5,-12), Vector3(0.36,3,25), "concrete")
		_block("Perimeter Return", Vector3(side*10.1,1.5,-20), Vector3(4,3,0.36), "brick")
	_plate("BLACKWATER  /  PUMP STATION", Vector3(0,3.25,0.5))
	for x: float in [-6.6, -2.8, 2.8, 6.6]:
		_block("Facade Pillar", Vector3(x,1.68,0.26), Vector3(0.34,3.36,0.41), "concrete", false)
		_block("Rain Channel", Vector3(x,3.04,0.54), Vector3(0.14,0.16,0.51), "steel", false)
	for x: float in [-2.3,0.0,2.3]:
		_pipe(Vector3(x,2.48,-8), 7.0)
		_block("Filter Inspection Strip", Vector3(x,1.55,-5.28), Vector3(1.8,0.3,0.07), "teal", false)
	for x: float in [-3.6, 3.6]:
		_block("Dock Rail", Vector3(x,0.79,-25.7), Vector3(0.075,0.12,10.5), "yellow", false)
		for z: float in [-22.0, -25.0, -28.0, -31.0]:
			_block("Dock Post", Vector3(x,0.46,z), Vector3(0.11,0.92,0.11), "steel")
	_lagoon(Vector3(-8.8,0.032,-26), Vector2(7.0,12))
	_lagoon(Vector3(8.8,0.032,-26), Vector2(7.0,12))
	_plate("INTAKE", Vector3(-5.65,1.6,-12))
	_plate("SHORE ACCESS", Vector3(0,3,-19.75))
	_prop("PowerCabinet", PROP_ROOT + "power_box_01/power_box_01_1k.gltf", Vector3(4.65,0,-15.5), 1.2)
	_prop("YellowGenerator", PROP_ROOT + "portable_generator/portable_generator_1k.gltf", Vector3(-6.8,0,-4), 0.75)
	_fill(Vector3(0,3,1), Color("ffc97f"), 1.4, 12)
	_fill(Vector3(5.8,2.9,-8), Color("72bfff"), 1.25, 11)
	_fill(Vector3(-5.8,2.9,-12), Color("83dee4"), 1.5, 12)
	_fill(Vector3(0,2.9,-17), Color("ffd189"), 1.3, 10)
	_fill(Vector3(0,3,-25), Color("90c5ff"), 1.35, 14)
	_block("Payphone Pedestal", Vector3(3.65,0.6,3.45), Vector3(0.3,1.2,0.3), "steel")
	_prop("DisconnectedPayphone", "res://assets/3D/phone/office_phone.glb", Vector3(3.65,1.18,3.45), 0.5)
	_plate("PAYPHONE", Vector3(3.65,1.95,3.68))
	_make_van(Vector3(-5.5,0,8))
	var encounter := Node3D.new()
	encounter.name = "Encounter"
	add_child(encounter)
	var woman := WOMAN.instantiate() as DrownedWoman
	woman.name = "DrownedWoman"
	woman.position = Vector3(-5,0.2,-15)
	var zone := Area3D.new()
	zone.collision_layer = 0
	zone.collision_mask = 1
	zone.position = Vector3(0,1,-10)
	_shape(zone, Vector3(17,4,18))
	encounter.add_child(zone)
	woman.zone = zone
	encounter.add_child(woman)
	for at: Vector3 in [Vector3(-5.8,0.12,-16.3), Vector3(5.4,0.12,-14.5), Vector3(6.1,0.12,-4.0)]:
		var shadow_spot := Marker3D.new()
		shadow_spot.position = at
		shadow_spot.add_to_group(Anomaly.DARK_NODES_GROUP)
		encounter.add_child(shadow_spot)
	var remains := RemainsInteraction.new()
	remains.name = "ShoreRemains"
	remains.position = Vector3(-1.0,0.32,-28)
	remains.required_tool = &"hands"
	remains.hold_duration = 2.2
	remains.interaction_time = 0.4
	_shape(remains, Vector3(1.2,0.65,1.2))
	encounter.add_child(remains)
	remains.enabled = false
	remains.prompt_text = "Lay Margaret to rest"
	var shore := ObjectiveMarker.attach(remains, "SHORE", 1.7)
	var panel := _gate("PumpControls", Vector3(-4.85,1.15,-14.6), sluice, "Start the pump and release the shore sluice")
	var exit_light := _fill(Vector3(0,2.7,-19.0), Color("ff934e"), 0.78, 6.5)
	var pump_marker := ObjectiveMarker.attach(panel, "PUMP CONTROLS", 0.65)
	pump_marker.no_depth_test = false
	pump_marker.visibility_range_end = 15.0
	pump_marker.show()
	panel.opened.connect(func(_peer_id: int) -> void:
		remains.enabled = true
		exit_light.light_color = Color("79ffc2")
		pump_marker.hide()
		shore.show()
		if multiplayer.is_server():
			woman.trigger()
			MissionDirector._set_objective.rpc("The sluice is open. Reach the shore and lay Margaret to rest."))
	remains.burial_completed.connect(func(_flag: StringName) -> void:
		woman.on_bones_buried()
		MissionDirector.complete_lake_investigation())
	_ambience("res://audio/field/pump_room.ogg", Vector3(-5.8,1.0,-14.6), 5, -13)


func _diner() -> void:
	_block("Parking Asphalt", Vector3(0,-0.35,-7), Vector3(39,0.7,37), "asphalt")
	_block("Tile Floor", Vector3(0,0.01,-7), Vector3(25,0.1,17), "tile")
	for side: float in [-1.0, 1.0]:
		if side < 0:
			_block("Exterior West", Vector3(-12.5,1.55,-7), Vector3(0.42,3.1,17), "brick")
		_block("Front Window Sill", Vector3(side*7.1,0.44,1.5), Vector3(10.8,0.88,0.38), "brick")
		_block("Front Fascia", Vector3(side*7.1,2.75,1.5), Vector3(10.8,0.7,0.38), "brick")
	_block("Rear Wall", Vector3(0,1.55,-15.5), Vector3(25,3.1,0.42), "brick")
	_block("Roof", Vector3(0,3.16,-7), Vector3(25.4,0.3,17.4), "concrete")
	_block("Service Counter", Vector3(1.2,0.55,-5.2), Vector3(12.0,1.1,0.9), "teal")
	_block("Countertop", Vector3(1.2,1.115,-5.2), Vector3(12.4,0.08,1.2), "steel")
	_block("Kitchen Divider West", Vector3(-7.25,1.5,-8), Vector3(10.5,3,0.28), "tile")
	_block("Kitchen Divider East", Vector3(6.8,1.5,-8), Vector3(11.5,3,0.28), "tile")
	_block("Kitchen Island", Vector3(0,0.52,-12), Vector3(5.0,1.04,1.1), "steel")
	for z: float in [-1.5,-4.4,-7.0]:
		_block("Vinyl Booth", Vector3(-10.3,0.58,z), Vector3(1.25,1.16,1.65), "burgundy")
		_block("Booth Table", Vector3(-8.9,0.75,z), Vector3(1.25,0.12,1.25), "steel")
	_block("Marquee", Vector3(0,2.75,1.7), Vector3(13,0.6,0.56), "burgundy", false)
	_plate("NIGHT OWL DINER", Vector3(0,2.71,2.01))
	_block("Chrome Trim", Vector3(0,2.43,1.94), Vector3(25,0.055,0.08), "steel", false)
	for side: float in [-1.0, 1.0]:
		_glass(Vector3(side*7.02,1.64,1.53), Vector3(10.7,1.51,0.07))
		for offset: float in [1.73,5.0,8.25,12.35]:
			_block("Window Mullion", Vector3(side*offset,1.63,1.62), Vector3(0.1,1.53,0.22), "steel", false)
	for x: float in [-5.0, -2.8, -0.55, 1.7, 3.95, 6.2]:
		_block("Counter Pedestal", Vector3(x,0.38,-4.2), Vector3(0.18,0.76,0.18), "steel", false)
		_block("Stool Cushion", Vector3(x,0.79,-4.2), Vector3(0.46,0.12,0.45), "burgundy", false)
	_prop("ParkingBin", "res://assets/3D/trash/trash_can.glb", Vector3(11.6,0,1.96), 0.8)
	_prop("CoffeeStation", "res://assets/3D/station_props/coffee_machine.glb", Vector3(-3.0,1.16,-5.2), 0.56)
	_plate("KITCHEN", Vector3(-0.35,2.42,-7.75))
	_prop("KitchenSteelTable", PROP_ROOT + "metal_office_desk/metal_office_desk_1k.gltf", Vector3(7,0.07,-13.25), 1.4)
	_prop("Till", "res://assets/3D/Computer/pc-9801ux.glb", Vector3(4.2,1.16,-5.2), 0.46)
	_prop("Microwave", PROP_ROOT + "vintage_microwave/vintage_microwave_1k.gltf", Vector3(0.5,1.07,-12), 0.49)
	_fill(Vector3(0,2.7,2.2), Color("ffb47e"), 1.45, 14)
	_fill(Vector3(-7,2.75,-2), Color("ffccaa"), 1.5, 13)
	_fill(Vector3(6,2.75,-3.5), Color("9df3df"), 1.2, 13)
	_fill(Vector3(2,2.8,-12), Color("c8e3ff"), 1.35, 13)
	_make_van(Vector3(-8.5,0,8))
	var kitchen_exit := _block("Kitchen Exit", Vector3(12.5,1.22,-11.4), Vector3(0.48,2.44,2.6), "steel")
	_block("Side Front", Vector3(12.5,1.55,-4.25), Vector3(0.42,3.1,11.5), "brick")
	_block("Side Rear", Vector3(12.5,1.55,-14.1), Vector3(0.42,3.1,2.8), "brick")
	_gate("KitchenRelease", Vector3(11.75,1.25,-9.75), kitchen_exit, "Open the staff exit")
	_plate("STAFF EXIT", Vector3(12.14,2.67,-11.4))
	_add_diner_guards()
	_ambience("res://audio/field/overpass_rain.mp3", Vector3(3,2,2), 8, -17)


func _add_diner_guards() -> void:
	var container := Node3D.new()
	container.name = "Enemies"
	add_child(container)
	var points := Node3D.new()
	points.name = "EnemySpawnPoints"
	add_child(points)
	for position_at: Vector3 in [Vector3(7.5,0.08,-3.5), Vector3(-4.1,0.08,-12.9)]:
		var guard := EnemySpawnPoint.new()
		guard.position = position_at
		guard.archetype = preload("res://data/ai/archetypes/thug.tres")
		guard.mission_kinds.assign([&"raid"])
		points.add_child(guard, true)
	var spawner := EnemySpawner.new()
	spawner.name = "EnemySpawner"
	spawner.spawn_path = NodePath("../Enemies")
	spawner.spawn_points = points
	spawner.navigation = _structure
	add_child(spawner)


func _spawn_team() -> void:
	var controller := MissionController.new()
	controller.name = "MissionController"
	controller.start_response_if_idle = false
	controller.extraction_point = _van
	add_child(controller)
	var players := Node3D.new()
	players.name = "Players"
	add_child(players)
	var points := Node3D.new()
	points.name = "SpawnPoints"
	add_child(points)
	for index in 4:
		var spawn := Marker3D.new()
		spawn.position = Vector3(-2.6 + index*1.3,0.12,8)
		points.add_child(spawn)
	var spawner := PlayerSpawner.new()
	spawner.name = "PlayerSpawner"
	spawner.spawn_path = NodePath("../Players")
	spawner.spawn_points = points
	add_child(spawner)


func _make_van(at: Vector3) -> void:
	_van = Node3D.new()
	_van.name = "Extraction"
	_van.position = at
	add_child(_van)
	_prop("ResponseVehicle", "res://assets/3D/cars/armored_truck.glb", at + Vector3(-2.6,0,0), 4.9, 0)
	_block("Vehicle Collision", at + Vector3(-2.6,0.95,0), Vector3(1.7,1.9,4.45), "", true)
	_fill(at + Vector3(-0.7,2.4,0), Color("8fcaff"), 1.0, 8.5)
	var sign := ObjectiveMarker.attach(_van, "POLICE VAN", 2.3)
	sign.no_depth_test = false
	sign.show()


func _make_environment() -> void:
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var dusk := ProceduralSkyMaterial.new()
	dusk.sky_top_color = Color(0.014, 0.021, 0.045)
	dusk.sky_horizon_color = Color(0.065, 0.09, 0.14)
	dusk.ground_bottom_color = Color(0.012, 0.016, 0.023)
	dusk.ground_horizon_color = dusk.sky_horizon_color
	dusk.sun_angle_max = 0.0
	sky.sky_material = dusk
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("afc8eb")
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-43,-34,0)
	moon.light_color = Color("a0bfff")
	moon.light_energy = 0.36
	add_child(moon)


func _block(label: String, at: Vector3, size: Vector3, finish: String, collide: bool = true) -> Node3D:
	var surface: StandardMaterial3D
	if not finish.is_empty():
		surface = _surface(finish)
	var object := _kit.box(_structure, label.replace(" ", ""), at, size, surface, 0, collide)
	if finish.is_empty():
		var mesh := object.get_node_or_null("Mesh") as MeshInstance3D
		if mesh != null:
			mesh.hide()
	return object


func _surface(finish: String) -> StandardMaterial3D:
	if _surfaces.has(finish):
		return _surfaces[finish]
	var accents: Dictionary[String, Color] = {
		"teal": Color("146d62"), "yellow": Color("cf9d41"),
		"burgundy": Color("824344"), "tile": Color("728681"),
	}
	var material: StandardMaterial3D
	if accents.has(finish):
		material = StandardMaterial3D.new()
		material.albedo_color = accents[finish]
		material.roughness = 0.59
	else:
		material = _kit.material(finish)
	_surfaces[finish] = material
	return material


func _pipe(at: Vector3, length: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.29
	mesh.bottom_radius = 0.29
	mesh.height = length
	_kit.mesh(_structure, "IntakePipe", mesh, at, _surface("teal"), Vector3(90,0,0))


func _lagoon(at: Vector3, size: Vector2) -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	var water := ShaderMaterial.new()
	water.shader = preload("res://scenes/field/missions/lake_water.gdshader")
	_kit.mesh(_structure, "ReservoirWater", plane, at, water, Vector3.ZERO, false)


func _glass(at: Vector3, size: Vector3) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.45, 0.76, 0.78, 0.16)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.14
	var pane := _kit.box(_structure, "WindowPane", at, size, glass)
	var body := pane as CollisionObject3D
	body.collision_layer = 1


func _shape(area: Area3D, size: Vector3) -> void:
	var hitbox := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	hitbox.shape = box
	area.add_child(hitbox)


func _gate(label: String, at: Vector3, gate: Node3D, prompt: String) -> ResponseGate:
	var control := ResponseGate.new()
	control.name = label
	control.position = at
	control.gate = gate
	control.prompt_text = prompt
	add_child(control)
	return control


func _prop(label: String, path: String, at: Vector3, size: float, yaw: float = 0.0) -> void:
	ModelKit.place(self, path, label, at, yaw, ModelKit.Fit.LONGEST, size)


func _fill(at: Vector3, color: Color, energy: float, radius: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = radius
	add_child(light)
	return light


func _plate(text: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.font_size = 56
	label.pixel_size = 0.009
	label.outline_size = 14
	label.modulate = Color("ffdfa7")
	add_child(label)


func _ambience(path: String, at: Vector3, unit: float, volume: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var source: AudioStream = load(path) as AudioStream
	var stream := source.duplicate() as AudioStream
	stream.set(&"loop", true)
	var audio := AudioStreamPlayer3D.new()
	audio.stream = stream
	audio.bus = &"SFX"
	audio.position = at
	audio.unit_size = unit
	audio.volume_db = volume
	audio.max_distance = 42
	add_child(audio)
	audio.play()
