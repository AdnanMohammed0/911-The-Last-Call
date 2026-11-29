extends Interactable

signal opened(peer_id: int)

var gate: Node3D
var movement: Vector3 = Vector3.UP * 3.0
var _lamp: OmniLight3D

func _ready() -> void:
	super()
	hold_duration = 0.7
	single_use = true
	max_distance = 2.8
	var panel := BoxMesh.new()
	panel.size = Vector3(0.55, 0.65, 0.24)
	var mesh := MeshInstance3D.new()
	mesh.mesh = panel
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("e8bb62")
	mesh.material_override = metal
	add_child(mesh)
	var shape := CollisionShape3D.new()
	var hitbox := BoxShape3D.new()
	hitbox.size = panel.size + Vector3.ONE * 0.22
	shape.shape = hitbox
	add_child(shape)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("ffac43")
	_lamp.omni_range = 2.4
	_lamp.light_energy = 0.9
	add_child(_lamp)
	if multiplayer.is_server() and NetManager.is_online():
		NetManager.level_loaded.connect(_send_open_gate)


func _can_interact(peer_id: int) -> bool:
	var player := Player.find_by_peer(get_tree(), peer_id)
	return MissionDirector.state == MissionDirector.State.DEPLOYED and player != null and player.get_health().is_alive()


func _on_interacted(peer_id: int) -> void:
	set_open()
	opened.emit(peer_id)


func _send_open_gate(peer_id: int, scene_path: String) -> void:
	if peer_id != 1 and scene_path == get_parent().scene_file_path and gate.has_meta(&"opened"):
		_restore_open.rpc_id(peer_id)


@rpc("authority", "call_remote", "reliable")
func _restore_open() -> void:
	if not gate.has_meta(&"opened"):
		set_open(false)
		opened.emit(0)


func set_open(animate: bool = true) -> void:
	if gate.has_meta(&"opened"):
		return
	gate.set_meta(&"opened", true)
	enabled = false
	_lamp.light_color = Color("5dffa3")
	if not animate:
		gate.position += movement
		return
	create_tween().tween_property(gate, "position", gate.position + movement, 1.05).set_trans(Tween.TRANS_CUBIC)
	var motor := AudioStreamPlayer3D.new()
	motor.stream = preload("res://audio/Open_Door.mp3")
	motor.bus = &"SFX"
	motor.volume_db = -13.0
	add_child(motor)
	motor.finished.connect(motor.queue_free)
	motor.play()
