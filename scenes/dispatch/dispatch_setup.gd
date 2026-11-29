## Wires the operations room into the call system: registers every authored call on every peer (clients
## need the CallData to show caller info), starts the shift clock, queues every call that has not been
## handled yet by its `earliest_minute` (the shift schedule), and forwards "Start test call" from any
## player's terminal.
## Authority: HOST (ringing) / every peer (registration, UI)
class_name DispatchSetup
extends Node3D

const TEST_CALL: String = "res://data/calls/slice/call_closet_monster.tres"
const TRAINING_CALL: String = "res://data/training/training_call.tres"
const DEMO_CALLS_DIR: String = CallValidator.DEMO_DIR

## Seconds after the room loads before the host rings the test call (0 = never automatically).
@export var auto_test_call_delay: float = 0.0
@export var clock_label: Label3D

var _auto_timer: float = 0.0
var _auto_done: bool = false
## Host: seconds the line has been quiet (no call, no response in progress).
var _quiet_seconds: float = 0.0
var _shift_done: bool = false
var _intro_time_left: float = 0.0
var _intro_ready_peers: Dictionary[int, bool] = {}
var _return_report_delay: float = 0.0

## Seconds of silence before the next queued call rings early (keeps the shift moving, so players
## never wait long between calls).
@export var max_quiet_seconds: float = 12.0


func _ready() -> void:
	if GameState.training_active:
		var training: CallData = load(TRAINING_CALL) as CallData
		if CallValidator.is_playable(training):
			CallDirector.register_call(training)
	else:
		var demo_build: bool = OS.has_feature("demo")
		for path: String in CallValidator._find_resources(calls_dir_for_build(demo_build)):
			if not demo_build and path.begins_with(DEMO_CALLS_DIR + "/"):
				continue
			var call: CallData = load(path) as CallData
			if CallValidator.is_playable(call):
				CallDirector.register_call(call)
		CallDirector.opening_enabled = MissionDirector.shift_number == 1 and CallDirector.registered_calls.has(OpeningCalls.CRASH) and CallDirector.registered_calls.has(OpeningCalls.RESERVOIR)
	var terminal: DispatchTerminal = DispatchTerminal.find(get_tree())
	if terminal == null:
		terminal = get_node_or_null(^"TerminalLayer/DispatchTerminal") as DispatchTerminal
	if terminal != null:
		terminal.test_call_requested.connect(request_test_call)
	if multiplayer.is_server():
		CallDirector.start_shift()
		if GameState.training_active:
			MissionDirector.set_calls_total(1)
		else:
			queue_shift_calls()
	if CallDirector.opening_enabled:
		if not CallDirector.opening_intro_seen and CallDirector.call_history.is_empty() and CallDirector.current_state == CallDirector.CallState.IDLE and CallDirector.opening_callback == &"":
			_intro_time_left = OpeningIntro.LENGTH + 5.0
			if multiplayer.is_server():
				CallDirector.pause_shift()
			var intro: OpeningIntro = OpeningIntro.new()
			intro.name = "OpeningIntro"
			intro.finished.connect(_on_intro_finished)
			add_child(intro)
		elif not MissionDirector.opening_report.is_empty():
			_return_report_delay = 7.0
			if multiplayer.is_server():
				CallDirector.pause_shift()
			call_deferred("_show_opening_report")


static func calls_dir_for_build(is_demo: bool) -> String:
	return DEMO_CALLS_DIR if is_demo else CallValidator.CALLS_DIR


## Host: queue every registered call that has not rung yet, earliest first.
func queue_shift_calls() -> void:
	if not multiplayer.is_server():
		return
	var pending: Array[CallData] = []
	for call_id: StringName in CallDirector.registered_calls:
		if CallDirector.call_history.has(call_id) or call_id in CallDirector.call_queue or call_id == CallDirector.active_call_id:
			continue
		pending.append(CallDirector.registered_calls[call_id])
	pending.sort_custom(func(a: CallData, b: CallData) -> bool: return a.earliest_minute < b.earliest_minute)
	for call: CallData in pending:
		CallDirector.enqueue_call(call.id)
	MissionDirector.set_calls_total(CallDirector.registered_calls.size())


func _process(delta: float) -> void:
	if clock_label != null:
		var minutes: int = CallDirector.shift_clock_minutes
		clock_label.text = "%02d:%02d" % [minutes / 60, minutes % 60]
	if multiplayer.is_server() and not GameState.training_active:
		_pace_calls(delta)
	if not multiplayer.is_server() or _auto_done or auto_test_call_delay <= 0.0:
		return
	_auto_timer += delta
	if _auto_timer >= auto_test_call_delay:
		_auto_done = true
		ring_test_call()


## Host: ring the next call early after a quiet spell, and roll over to the next shift when all are handled.
func _pace_calls(delta: float) -> void:
	if _intro_time_left > 0.0:
		_intro_time_left = maxf(0.0, _intro_time_left - delta)
		if _intro_time_left > 0.0 and not _team_finished_intro():
			return
		_intro_time_left = 0.0
		CallDirector.resume_shift()
	if _return_report_delay > 0.0:
		_return_report_delay -= delta
		if _return_report_delay <= 0.0:
			CallDirector.resume_shift()
		return
	var line_free: bool = CallDirector.current_state == CallDirector.CallState.IDLE
	# Station Siege (P4-09): power and phones are cut while the cult storms the station.
	if not line_free or MissionDirector.state != MissionDirector.State.IDLE or StationSiege.is_siege_running(get_tree()):
		_quiet_seconds = 0.0
		return
	if CallDirector.opening_in_progress():
		if CallDirector.opening_callback == &"" and not CallDirector.opening_investigation_pending:
			_quiet_seconds += delta
			if _quiet_seconds >= 2.0:
				var call_id: StringName = CallDirector.next_opening_call()
				CallDirector.call_queue.erase(call_id)
				CallDirector.ring_call(call_id)
				_quiet_seconds = 0.0
		return
	_quiet_seconds += delta
	# Calls gated by story flags (CallData.requires_flags) wait in the queue without holding up the shift.
	var gated: int = CallDirector.gated_call_count()
	if CallDirector.call_queue.size() > gated:
		_shift_done = false
		if _quiet_seconds >= max_quiet_seconds:
			_quiet_seconds = 0.0
			var next_id: StringName = CallDirector.take_next_available_call()
			if next_id != &"":
				CallDirector.ring_call(next_id)
	elif not _shift_done and _quiet_seconds >= 6.0 			and CallDirector.call_history.size() + gated >= CallDirector.registered_calls.size():
		_shift_done = true
		MissionDirector.complete_shift()
		_quiet_seconds = -20.0


## Any peer: ask the host to ring the test call.
func request_test_call() -> void:
	if multiplayer.is_server():
		ring_test_call()
	else:
		_rpc_request_test_call.rpc_id(1)


## Host: ring the slice test call if the line is free. Returns true when it rang.
func ring_test_call() -> bool:
	if not test_call_enabled(OS.has_feature("demo")):
		return false
	if GameState.training_active:
		return false
	if CallDirector.opening_in_progress():
		return false
	if not multiplayer.is_server():
		return false
	var state: int = CallDirector.current_state
	if state != 0 and state != 4 and state != 5:  # IDLE / COMPLETED / MISSED
		return false
	var call: CallData = load(TEST_CALL) as CallData
	CallDirector.register_call(call)
	CallDirector.current_state = 0
	CallDirector.ring_call(call.id)
	return CallDirector.current_state == 1


static func test_call_enabled(is_demo: bool) -> bool:
	return not is_demo


func _on_intro_finished() -> void:
	if multiplayer.is_server():
		_intro_ready_peers[1] = true
	else:
		_mark_intro_ready.rpc_id(1)


func _team_finished_intro() -> bool:
	if not _intro_ready_peers.has(1):
		return false
	for peer_id: int in multiplayer.get_peers():
		if not _intro_ready_peers.has(peer_id):
			return false
	return true


@rpc("any_peer", "call_remote", "reliable")
func _mark_intro_ready() -> void:
	if multiplayer.is_server() and _intro_time_left > 0.0:
		var sender: int = multiplayer.get_remote_sender_id()
		if sender in multiplayer.get_peers():
			_intro_ready_peers[sender] = true


func _show_opening_report() -> void:
	if MissionDirector.opening_report.is_empty():
		return
	MissionDirector.announcement.emit("MISSION REPORT", MissionDirector.opening_report)
	MissionDirector.opening_report = ""


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_test_call() -> void:
	if RpcGuard.is_host(self) and RpcGuard.is_registered(RpcGuard.sender_id(self)):
		ring_test_call()
