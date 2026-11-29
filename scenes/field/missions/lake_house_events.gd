## Connects map triggers to the anomaly and the burial interaction.
class_name LakeHouseEvents
extends Node

@export var anomaly: DrownedWoman
@export var basement_trigger: Area3D
@export var remains: RemainsInteraction
var _basement_marker: ObjectiveMarker
var _shore_marker: ObjectiveMarker
var _water: AudioStreamPlayer3D


func _ready() -> void:
	if basement_trigger != null:
		basement_trigger.body_entered.connect(_on_basement_entered)
	if remains != null:
		remains.burial_completed.connect(_on_burial_completed)
	if MissionDirector.mission_kind == &"investigate" and basement_trigger != null and remains != null:
		_basement_marker = ObjectiveMarker.attach(basement_trigger, "BASEMENT", 1.2)
		_shore_marker = ObjectiveMarker.attach(remains, "SHORE", 1.7)
		_water = AudioStreamPlayer3D.new()
		_water.stream = OpeningCalls.water_sound()
		_water.bus = &"SFX"
		_water.unit_size = 4.0
		_water.max_distance = 38.0
		_water.volume_db = -5.0
		basement_trigger.add_child(_water)
		_water.play()
		_refresh_objective(MissionDirector.objective_text)
		MissionDirector.objective_changed.connect(_refresh_objective)


func _on_basement_entered(body: Node3D) -> void:
	if multiplayer.is_server() and anomaly != null and body is Player:
		anomaly.notify_basement_entered()
		MissionDirector.discover_lake_basement()


func _on_burial_completed(_flag_id: StringName) -> void:
	if multiplayer.is_server() and anomaly != null:
		anomaly.on_bones_buried()
		MissionDirector.complete_lake_investigation()


func _refresh_objective(_text: String) -> void:
	var deployed: bool = MissionDirector.state == MissionDirector.State.DEPLOYED
	var search_basement: bool = MissionDirector.objective_text == MissionDirector.objective_for_kind(&"investigate")
	if is_instance_valid(remains):
		remains.enabled = deployed and not search_basement
		remains.hold_duration = 3.0
		remains.prompt_text = tr("Hold [F] to bury the remains")
	if is_instance_valid(_shore_marker):
		_shore_marker.visible = deployed and not search_basement
	_basement_marker.visible = deployed and search_basement
	if not deployed:
		_water.stop()
