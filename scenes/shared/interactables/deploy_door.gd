## Station 4 garage door: while a response is open, holding interact deploys the whole team to the mission
## map (MissionDirector.deploy). Locked otherwise.
## Authority: HOST
class_name DeployDoor
extends Interactable

var _objective_marker: ObjectiveMarker


func _ready() -> void:
	super._ready()
	hold_duration = 1.5
	max_distance = 3.0
	_objective_marker = ObjectiveMarker.attach(self, "GARAGE", 0.85)
	MissionDirector.state_changed.connect(func(_state: int) -> void: _refresh_light())
	_refresh_light()


func get_prompt_text() -> String:
	if MissionDirector.state == MissionDirector.State.RESPONSE:
		if VoteManager.get_active_vote_id(VoteManager.APPROACH_TOPIC) != 0:
			return "Choose the approach before deploying"
		return "Deploy to %s" % MissionDirector.mission_name()
	return "Garage locked — no active response"


func _can_interact(_peer_id: int) -> bool:
	return MissionDirector.state == MissionDirector.State.RESPONSE and VoteManager.get_active_vote_id(VoteManager.APPROACH_TOPIC) == 0


func _on_interact(_peer_id: int) -> void:
	MissionDirector.deploy()


func _refresh_light() -> void:
	_objective_marker.visible = MissionDirector.state == MissionDirector.State.RESPONSE and OpeningCalls.contains(MissionDirector.mission_call_id)
	var lamp: OmniLight3D = get_node_or_null(^"StatusLight") as OmniLight3D
	if lamp != null:
		var open: bool = MissionDirector.state == MissionDirector.State.RESPONSE
		lamp.light_color = Color(0.3, 1.0, 0.45) if open else Color(1.0, 0.25, 0.2)
