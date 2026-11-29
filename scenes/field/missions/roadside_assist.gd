## The non-combat objective for the Route 9 crash response.
class_name RoadsideAssist
extends Interactable

var _driver_marker: ObjectiveMarker


func _ready() -> void:
	super()
	prompt_text = "Stabilize injured driver and call ambulance"
	hold_duration = 3.0
	max_distance = 2.8
	single_use = true
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.75
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	add_child(shape)
	var torso: MeshInstance3D = MeshInstance3D.new()
	var torso_mesh: CapsuleMesh = CapsuleMesh.new()
	torso_mesh.radius = 0.3
	torso_mesh.height = 1.1
	torso.mesh = torso_mesh
	torso.position = Vector3(0, 0.65, 0)
	torso.rotation.z = 0.65
	torso.material_override = _material(Color(0.85, 0.46, 0.18))
	add_child(torso)
	var head: MeshInstance3D = MeshInstance3D.new()
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = 0.22
	head_mesh.height = 0.44
	head.mesh = head_mesh
	head.position = Vector3(-0.42, 0.77, 0)
	head.material_override = _material(Color(0.64, 0.42, 0.32))
	add_child(head)
	_driver_marker = ObjectiveMarker.attach(self, "DRIVER")
	if MissionDirector.mission_call_id == OpeningCalls.CRASH:
		_build_crash_lights()
	MissionDirector.state_changed.connect(_refresh)
	_refresh(MissionDirector.state)


func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	return material


func _refresh(_state: MissionDirector.State) -> void:
	var active: bool = MissionDirector.mission_kind == &"assist" and MissionDirector.mission_call_id == &"call_highway_crash"
	visible = active
	enabled = active and MissionDirector.state == MissionDirector.State.DEPLOYED


func _can_interact(_peer_id: int) -> bool:
	return enabled


func _process(_delta: float) -> void:
	if not enabled:
		_driver_marker.hide()
		return
	var nearby: bool = false
	for node: Node in get_tree().get_nodes_in_group(Player.GROUP):
		var officer: Player = node as Player
		if officer != null and officer.get_world_3d() == get_world_3d() and global_position.distance_squared_to(officer.global_position) < 42.25:
			nearby = true
			break
	_driver_marker.visible = nearby or MissionDirector.objective_text == "Go to the marked driver."
	if nearby and MissionDirector.objective_text != "Hold [F] beside the driver to help them.":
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


func _on_interact(_peer_id: int) -> void:
	MissionDirector.complete_assist()
