extends Interactable

const SPEED := 3.0
const WAIT_DISTANCE := 11.0
var caption: String
var handoff: Node3D
var _guide_id := 0
# Follow the route the guide actually walked, including through doors they opened.
# The baked AI navmesh can leave the two sides of a closed interior door disconnected.
var _footsteps: Array[Vector3] = []
var _last_step := Vector3.ZERO
var _refresh_in := 0.0
var _remote_target := Vector3.ZERO
var _remote_yaw := 0.0
var _person: HumanoidRig

func _ready() -> void:
	super()
	hold_duration = 0.6
	prompt_text = "Guide the survivor to safety"
	_person = HumanoidRig.new()
	_person.dress(&"profiler", {"top": Color("6a806e"), "vest": false})
	add_child(_person)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)
	ObjectiveMarker.attach(self, caption, 1.9).show()
	_remote_target = global_position
	MissionDirector.state_changed.connect(func(state: MissionDirector.State) -> void:
		if state != MissionDirector.State.DEPLOYED:
			enabled = false
			collision_layer = 0
			set_physics_process(false))


func _can_interact(peer: int) -> bool:
	var officer := Player.find_by_peer(get_tree(), peer)
	return enabled and officer != null and officer.get_health().is_alive() and not officer.connection_lost


func _on_interact(peer: int) -> void:
	if _guide_id == peer:
		return
	var guide := Player.find_by_peer(get_tree(), peer)
	if guide == null:
		return
	_guide_id = peer
	_last_step = guide.global_position
	_footsteps.assign([_last_step])
	_refresh_in = 0.0
	MissionDirector._set_objective.rpc("Lead the survivor to the van. Stay close so they can follow.")


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		global_position = global_position.lerp(_remote_target, 1.0 - exp(-12.0 * delta))
		_person.rotation.y = lerp_angle(_person.rotation.y, _remote_yaw, 1.0 - exp(-12.0 * delta))
		return
	if _guide_id == 0:
		return
	var guide := Player.find_by_peer(get_tree(), _guide_id)
	if guide == null or guide.connection_lost or not guide.get_health().is_alive() or global_position.distance_to(guide.global_position) > WAIT_DISTANCE or _footsteps.size() > 70:
		_guide_id = 0
		MissionDirector._set_objective.rpc("The survivor has stopped. Return and guide them again.")
		return
	var guide_position := guide.global_position
	var guide_at_van := handoff != null and guide_position.distance_to(handoff.global_position) < 4.5
	var step_distance := _last_step.distance_squared_to(guide_position)
	if step_distance >= 0.09 or (guide_at_van and step_distance > 0.0001):
		_footsteps.append(guide_position)
		_last_step = guide_position
	_refresh_in -= delta
	if _refresh_in <= 0.0:
		_refresh_in = 0.15
		if NetManager.is_online():
			_sync_walk.rpc(global_position, _person.rotation.y)
	if handoff != null and global_position.distance_to(handoff.global_position) < 4.5:
		MissionDirector.complete_assist()
		return
	if _footsteps.is_empty() or (not guide_at_van and _footsteps.size() <= 4 and global_position.distance_to(guide_position) < 1.05):
		return
	var travel := SPEED * delta
	while travel > 0.0 and not _footsteps.is_empty():
		var target: Vector3 = _footsteps.front()
		var offset := target - global_position
		var distance := offset.length()
		if distance > 0.02:
			_person.rotation.y = lerp_angle(_person.rotation.y, atan2(-offset.x, -offset.z), 1.0 - exp(-8.0 * delta))
		global_position = global_position.move_toward(target, travel)
		travel -= distance
		if travel >= 0.0:
			_footsteps.pop_front()


@rpc("authority", "call_remote", "unreliable_ordered")
func _sync_walk(at: Vector3, yaw: float) -> void:
	_remote_target = at
	_remote_yaw = yaw
