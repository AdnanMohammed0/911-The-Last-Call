extends Node3D

const NIGHT := preload("res://audio/field/night_crickets.mp3")
const PROP_ROOT := "res://assets/3D/polyhaven/"
const ENTRANCES := {
	"highway": [Vector3(4, 0, 19), Vector3(4, 0, 9), "ROUTE 9"],
	"aspen": [Vector3(-17, 0, 1), Vector3(0, 0, -5), "ASPEN DRIVE"],
	"farmhouse": [Vector3(-8, 0, 8), Vector3(-2.3, 0, 0), "BIRCH LANE"],
	"lake": [Vector3(-8, 0, 12), Vector3(-1, 0, 9), "BLACKWATER"],
	"warehouse": [Vector3(3, 0, 13), Vector3(-4, 0, -6.5), "PIER 4"],
}

var profile: String


func _ready() -> void:
	var route: Array = ENTRANCES[profile]
	var approach: Vector3 = route[0]
	var entrance: Vector3 = route[1]
	var nameplate: String = route[2]
	_add_fill(approach + Vector3.UP * 3.5, Color("8caeed"), 1.1, 15.0)
	_add_fill(entrance + Vector3.UP * 2.8, Color("ffcc86"), 1.4, 12.0)
	_sign(nameplate, entrance + Vector3.UP * 1.65)
	var van := get_parent().get_node_or_null("Extraction") as Node3D
	if van != null:
		_dress_extraction(van)
		var position_at_van := to_local(van.global_position) + Vector3.UP * 2.8
		_sign("POLICE VAN", position_at_van)
		var beacon := _add_fill(position_at_van, Color("7498fc"), 0.55, 9.0)
		var pulse := create_tween().set_loops()
		pulse.tween_property(beacon, "light_energy", 0.26, 1.25).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(beacon, "light_energy", 0.55, 1.25).set_trans(Tween.TRANS_SINE)
	_dress_map()
	_play_ambience(approach, entrance)


func _dress_extraction(anchor: Node3D) -> void:
	var van := anchor.get_node_or_null("PoliceVan") as Node3D
	if van == null:
		return
	var model := ModelKit.place(van, "res://assets/3D/cars/armored_truck.glb", "ResponseVehicle",
		Vector3.ZERO, 0.0, ModelKit.Fit.DEPTH, 5.3)
	if model == null:
		return
	var body_mesh := van.get_node_or_null("Body/Mesh") as MeshInstance3D
	if body_mesh != null:
		body_mesh.hide()
	for node in van.get_children():
		if node is MeshInstance3D:
			(node as MeshInstance3D).hide()


func _dress_map() -> void:
	match profile:
		"highway":
			_prop("toolbox", "metal_toolbox/metal_toolbox_1k.gltf", Vector3(5, 0, 10), 0.48)
			_prop("generator", "portable_generator/portable_generator_1k.gltf", Vector3(5.5, 0, 21), 0.67)
		"aspen":
			_couch("Navigation/House22/Couch", 2.15)
			_prop("toolChest", "metal_tool_chest/metal_tool_chest_1k.gltf", Vector3(13.5, 0.1, -16), 0.8)
			_prop("planter", "res://assets/3D/Plants/potted_plant.glb", Vector3(1.7, 0.1, -6.5), 0.65)
		"farmhouse":
			_couch("Navigation/Farmhouse/Sofa", 1.95)
			_prop("laneTree", "res://assets/tree.glb", Vector3(-14.2, 0, 8.8), 5.3)
			_prop("fuelCan", "metal_jerrycan/metal_jerrycan_1k.gltf", Vector3(0.3, 0, 0.9), 0.5)
			_prop("toolbox", "metal_toolbox/metal_toolbox_1k.gltf", Vector3(10.9, 0.06, -18), 0.65)
		"lake":
			_couch("Navigation/House/Sofa", 1.95)
			_prop("equipment", "portable_generator/portable_generator_1k.gltf", Vector3(2.25, 0, 9), 0.6)
			_prop("shoreTree", "res://assets/tree.glb", Vector3(-7.4, 0, 8), 5.2)
			_prop("shoreCrate", "wooden_military_crate/wooden_military_crate_1k.gltf", Vector3(9.0, 0.1, -9), 0.7)
			_add_fill(Vector3(9.0, 2.1, -9), Color("b0c6e6"), 0.8, 9.0)
		"warehouse":
			_prop("handTruck", "hand_truck/hand_truck_1k.gltf", Vector3(-7.5, 0, -6), 1.2)
			_prop("toolCart", "tool_cart/tool_cart_1k.gltf", Vector3(12.8, 0, -21.5), 0.9)
			_prop("crates", "wooden_military_crate/wooden_military_crate_1k.gltf", Vector3(4.4, 0, -11), 0.95)


func _couch(path: String, width: float) -> void:
	var body := get_parent().get_node_or_null(NodePath(path)) as Node3D
	if body == null:
		return
	var position_at_floor := to_local(body.global_position)
	position_at_floor.y = 0.08
	var model := ModelKit.place(self, "res://assets/3D/station_props/leather_couch.glb", "CouchModel", position_at_floor, 0.0, ModelKit.Fit.WIDTH, width)
	var proxy := body.get_node_or_null("Mesh") as MeshInstance3D
	if model != null and proxy != null:
		proxy.hide()


func _prop(prop_name: String, asset: String, at: Vector3, size: float) -> void:
	var path := asset if asset.begins_with("res://") else PROP_ROOT + asset
	ModelKit.place(self, path, prop_name, at, 0.0, ModelKit.Fit.LONGEST, size)


func _add_fill(at: Vector3, tone: Color, energy: float, radius: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tone
	light.light_energy = energy
	light.omni_range = radius
	light.shadow_enabled = false
	add_child(light)
	return light


func _sign(caption: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = caption
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 44
	label.outline_size = 16
	label.pixel_size = 0.009
	label.visibility_range_end = 38.0
	label.modulate = Color("ffe2ae")
	add_child(label)


func _play_ambience(approach: Vector3, entrance: Vector3) -> void:
	var stream := NIGHT.duplicate() as AudioStreamMP3
	stream.loop = true
	var night := AudioStreamPlayer3D.new()
	night.position = approach
	night.stream = stream
	night.bus = &"SFX"
	night.unit_size = 12.0
	night.max_distance = 85.0
	night.volume_db = -24.0 if profile == "warehouse" else -17.0
	add_child(night)
	night.play()
	var local := AudioStreamPlayer3D.new()
	local.position = entrance if profile != "lake" else Vector3(0, 0, -12)
	local.stream = OpeningCalls.water_sound() if profile == "lake" else _site_tone(profile == "warehouse")
	local.bus = &"SFX"
	local.unit_size = 5.0
	local.max_distance = 26.0
	local.volume_db = -17.0 if profile in ["warehouse", "lake"] else -22.0
	add_child(local)
	local.play()


static func _site_tone(industrial: bool) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.mix_rate = 12000
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := sound.mix_rate * 4
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 420
	var filtered := 0.0
	for i in samples:
		var t := float(i) / sound.mix_rate
		filtered = lerpf(filtered, rng.randf_range(-1, 1), 0.075)
		var fade := minf(1.0, minf(t, 4.0 - t) * 10.0)
		var signal_value := 0.48 * sin(TAU * 60.0 * t) if industrial else filtered * (1.0 - cos(TAU * 0.25 * t))
		data.encode_s16(i * 2, roundi(signal_value * fade * 13000.0))
	sound.data = data
	sound.loop_end = samples
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return sound
