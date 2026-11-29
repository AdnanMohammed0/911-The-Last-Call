## The non-combat objective for the Route 9 crash response.
class_name RoadsideAssist
extends Interactable

var caption: String = "DRIVER"
var crash_trail_enabled: bool = true
var _carrier: int = 0
var _van: Node3D
var _handoff: ObjectiveMarker
var _pickup_position: Vector3
var _driver_marker: ObjectiveMarker


func _ready() -> void:
	super()
	prompt_text = "Secure the patient on the rescue litter"
	hold_duration = 3.0
	max_distance = 2.8
	single_use = false
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.75
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	add_child(shape)
	var patient := HumanoidRig.new()
	patient.dress(&"profiler", {"top": Color("9b6945"), "vest": false})
	patient.position = Vector3(0, 0.40, 0.78)
	add_child(patient)
	patient._process(0.016)
	patient.set_process(false)
	patient.rotation.x = -PI / 2.0
	var breathing := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	breathing.tween_property(patient, "scale:z", 1.065, 1.3)
	breathing.tween_property(patient, "scale:z", 1.0, 1.65)
	var litter := MeshInstance3D.new()
	var board := BoxMesh.new()
	board.size = Vector3(0.7, 0.12, 1.65)
	litter.mesh = board
	litter.position.y = 0.2
	litter.material_override = _material(Color("d8aa4e"))
	add_child(litter)
	for side: float in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var metal := BoxMesh.new()
		metal.size = Vector3(0.045, 0.045, 1.94)
		rail.mesh = metal
		rail.position = Vector3(side * 0.37, 0.24, 0)
		rail.material_override = _material(Color("717f89"))
		add_child(rail)
	_driver_marker = ObjectiveMarker.attach(self, caption)
	_pickup_position = global_position
	var level := get_parent()
	if level is MissionController:
		level = level.get_parent()
	_van = level.get_node_or_null("Extraction") as Node3D
	if _van != null:
		_handoff = ObjectiveMarker.attach(_van, "MEDICAL HANDOFF", 2.0)
	if crash_trail_enabled and MissionDirector.mission_call_id == OpeningCalls.CRASH:
		_build_crash_lights()
	MissionDirector.state_changed.connect(_refresh)
	_refresh(MissionDirector.state)


func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	return material


func _refresh(_state: MissionDirector.State) -> void:
	var active: bool = (caption == "DRIVER" and MissionDirector.mission_kind == &"assist") or (caption != "DRIVER" and MissionDirector.mission_kind == &"evacuate")
	visible = active
	enabled = active and _carrier == 0 and MissionDirector.state == MissionDirector.State.DEPLOYED
	collision_layer = Interactable.LAYER if enabled else 0
	if is_instance_valid(_handoff):
		_handoff.visible = active and _carrier != 0 and MissionDirector.state == MissionDirector.State.DEPLOYED


func _can_interact(_peer_id: int) -> bool:
	var officer := Player.find_by_peer(get_tree(), _peer_id)
	return enabled and officer != null and not officer.connection_lost and officer.get_health().is_alive()


func _process(_delta: float) -> void:
	if _carrier != 0 and MissionDirector.state == MissionDirector.State.DEPLOYED:
		var officer := Player.find_by_peer(get_tree(), _carrier)
		if officer == null or officer.connection_lost or not officer.get_health().is_alive():
			if multiplayer.is_server():
				# Recover at the last reachable floor position, including on disconnect.
				_set_carrier.rpc(0, _pickup_position)
			return
		_pickup_position = officer.global_position
		var carry_sway := sin(Time.get_ticks_msec() * 0.012) * minf(officer.get_horizontal_speed() * 0.008, 0.045)
		global_position = officer.global_position + Vector3.UP * (0.32 + carry_sway) - officer.global_basis.z * 1.05
		rotation.y = officer.rotation.y
		if multiplayer.is_server() and _van != null and officer.global_position.distance_to(_van.global_position) <= 4.0:
			_set_carrier.rpc(0, officer.global_position)
			MissionDirector.complete_assist()
		return
	if not enabled:
		_driver_marker.hide()
		return
	var nearby: bool = false
	for node: Node in get_tree().get_nodes_in_group(Player.GROUP):
		var officer: Player = node as Player
		if officer != null and officer.get_world_3d() == get_world_3d() and global_position.distance_squared_to(officer.global_position) < 42.25:
			nearby = true
			break
	_driver_marker.visible = caption != "DRIVER" or MissionDirector.objective_text == "The litter is on the ground. Pick up the patient." or nearby or MissionDirector.objective_text == "Go to the marked driver."
	if caption == "DRIVER" and nearby and MissionDirector.objective_text != "Hold [F] beside the driver to help them.":
		MissionDirector.discover_driver()


func _build_crash_lights() -> void:
	for offset: Vector3 in [Vector3(-0.4, 0.1, 0.9), Vector3(-1.5, 0.1, 6.5), Vector3(-3.0, 0.1, 15.0)]:
		var lamp: OmniLight3D = OmniLight3D.new()
		lamp.position = offset
		lamp.light_color = Color(1.0, 0.49, 0.16)
		lamp.light_energy = 1.5
		lamp.omni_range = 4.0
		add_child(lamp)
		var housing: MeshInstance3D = MeshInstance3D.new()
		var lens: BoxMesh = BoxMesh.new()
		lens.size = Vector3(0.24, 0.12, 0.32)
		var material: StandardMaterial3D = _material(Color(0.98, 0.37, 0.12))
		material.emission_enabled = true
		material.emission = material.albedo_color
		lens.material = material
		housing.mesh = lens
		lamp.add_child(housing)


func _on_interact(peer_id: int) -> void:
	if _carrier != 0 or not enabled:
		return
	_set_carrier.rpc(peer_id, global_position)
	MissionDirector._set_objective.rpc("Carry the patient to the marked medical handoff.")


@rpc("authority", "call_local", "reliable")
func _set_carrier(peer: int, at: Vector3) -> void:
	var previous := Player.find_by_peer(get_tree(), _carrier)
	if previous != null:
		previous.carrying_patient = false
	var carrier := Player.find_by_peer(get_tree(), peer)
	if carrier != null:
		carrier.carrying_patient = true
	_carrier = peer
	global_position = at
	_pickup_position = at
	_driver_marker.hide()
	_refresh(MissionDirector.state)
	if peer == 0 and multiplayer.is_server() and MissionDirector.state == MissionDirector.State.DEPLOYED:
		MissionDirector._set_objective.rpc("The litter is on the ground. Pick up the patient.")
