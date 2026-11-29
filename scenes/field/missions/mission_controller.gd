## Mission map logic: counts active hostiles for the objective and extracts the team when every standing
## player waits at the van — once the area is secured, or early (for less XP) at any time.
## Authority: HOST
class_name MissionController
extends Node3D

## Extraction point (e.g. the van); players within `extraction_radius` of it count as extracted.
@export var extraction_point: Node3D
@export var extraction_radius: float = 4.0
## Offline playtests of the map without a response still get a working objective.
@export var start_response_if_idle: bool = true
## Seconds the team must stay at the extraction point once the area is secured.
@export var extraction_hold: float = 2.0
## Seconds to wait at the van to leave before the area is secured.
@export var early_extraction_hold: float = 4.0

## 0..1 progress of the team waiting at the van (replicated through MissionDirector's HUD text).
var extraction_progress: float = 0.0

var _poll: float = 0.0
var _seen_hostiles: bool = false
var _at_extraction: float = 0.0
var _empty_timer: float = 0.0
var _departed_extraction: bool = false
var _extraction_marker: ObjectiveMarker


func _ready() -> void:
	if multiplayer.is_server() and start_response_if_idle and MissionDirector.state == MissionDirector.State.IDLE:
		var level: Node = owner if owner != null else self
		MissionDirector._sync_state.rpc(MissionDirector.State.DEPLOYED, level.scene_file_path, &"", &"raid", 1.0, MissionDirector.objective_for_kind(&"raid"))
	_empty_timer = 0.0
	if extraction_point != null and OpeningCalls.contains(MissionDirector.mission_call_id):
		_extraction_marker = ObjectiveMarker.attach(extraction_point, "POLICE VAN", 2.5)
		_refresh_extraction_marker(MissionDirector.state)
		MissionDirector.state_changed.connect(_refresh_extraction_marker)


func _refresh_extraction_marker(state: MissionDirector.State) -> void:
	if is_instance_valid(_extraction_marker):
		_extraction_marker.visible = state == MissionDirector.State.SECURED


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_poll += delta
	if _poll < 0.5:
		return
	_poll = 0.0
	var total: int = 0
	var left: int = 0
	for node: Node in get_tree().get_nodes_in_group(HostileAgent.GROUP):
		var hostile: HostileAgent = node as HostileAgent
		if hostile == null or hostile.get_world_3d() != get_world_3d():
			continue
		total += 1
		if hostile.is_active():
			left += 1
	if total > 0:
		_seen_hostiles = true
	if _seen_hostiles:
		MissionDirector.report_hostiles(left, total)
	elif MissionDirector.mission_kind == &"empty":
		_empty_timer += 0.5
		if _empty_timer >= 3.0:
			MissionDirector.report_hostiles(0, 0)
	var at_van: bool = _team_at_extraction()
	if not at_van and _standing_player_left_van():
		_departed_extraction = true
	var opening_assignment: bool = MissionDirector.mission_kind in [&"assist", &"investigate"]
	if MissionDirector.is_in_mission() and at_van and (not opening_assignment or _departed_extraction or MissionDirector.state == MissionDirector.State.SECURED):
		_at_extraction += 0.5
		var needed: float = extraction_hold if MissionDirector.state == MissionDirector.State.SECURED else early_extraction_hold
		extraction_progress = clampf(_at_extraction / needed, 0.0, 1.0)
		if _at_extraction >= needed:
			MissionDirector.extract()
	else:
		_at_extraction = 0.0
		extraction_progress = 0.0


func _standing_player_left_van() -> bool:
	if extraction_point == null:
		return false
	for node: Node in get_tree().get_nodes_in_group(Player.GROUP):
		var player: Player = node as Player
		if player != null and player.get_world_3d() == get_world_3d() and not player.connection_lost:
			var offset: Vector3 = player.global_position - extraction_point.global_position
			if Vector2(offset.x, offset.z).length() > extraction_radius + 4.0:
				return true
	return false


func _team_at_extraction() -> bool:
	if extraction_point == null:
		return false
	var standing: int = 0
	for node: Node in get_tree().get_nodes_in_group(Player.GROUP):
		var player: Player = node as Player
		if player == null or player.get_world_3d() != get_world_3d() or player.connection_lost or not player.get_health().is_alive():
			continue
		standing += 1
		var flat: Vector3 = player.global_position - extraction_point.global_position
		flat.y = 0.0
		if flat.length() > extraction_radius:
			return false
	return standing > 0
