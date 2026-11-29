class_name OpeningIntro
extends CanvasLayer

signal finished()

const LENGTH: float = 23.0
const SHOT_LENGTH: float = 7.5
const CAPTIONS: Array[String] = [
	"Station 4, night watch. All units, radio check.",
	"Dispatch, copy. The roads are quiet tonight.",
	"If the emergency line rings, pick up at the operations desk.",
]

var _camera: Camera3D
var _previous_camera: Camera3D
var _caption: Label
var _fade: ColorRect
var _audio: AudioStreamPlayer
var _player_input: PlayerInput
var _input_was_enabled: bool = true
var _player_hud: CanvasLayer
var _hud_was_visible: bool = true
var _world_labels: Dictionary[int, bool] = {}
var _time: float = 0.0
var _shot: int = -1
var _desk: Vector3
var _done: bool = false


func _ready() -> void:
	layer = 96
	GameSettings.set_cinematic_hud(true)
	_previous_camera = get_viewport().get_camera_3d()
	var station: Node = get_parent().get_parent()
	_desk = Vector3(8.0, 1.1, -23.0)
	for area: Node in station.find_children("*", "Area3D", true, false):
		if area is DispatchPhone:
			_desk = (area as DispatchPhone).global_position
			_hide_label(area.get_node_or_null("Sign") as Label3D)
			break
	_camera = Camera3D.new()
	_camera.fov = 58.0
	add_child(_camera)
	_camera.make_current()
	_audio = AudioStreamPlayer.new()
	_audio.bus = &"VoiceRadio"
	add_child(_audio)
	var frame: Control = Control.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(frame)
	for top: bool in [true, false]:
		var bar: ColorRect = ColorRect.new()
		bar.color = Color(0.02, 0.024, 0.034)
		bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.offset_top = 0.0 if top else -122.0
		bar.offset_bottom = 82.0 if top else 0.0
		frame.add_child(bar)
	var title: Label = UiKit.label(tr("STATION 4  /  NIGHT WATCH"), 25, GameTheme.ACCENT, &"bold")
	title.position = Vector2(36, 23)
	frame.add_child(title)
	_caption = UiKit.label("", 26, GameTheme.TEXT)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_caption.offset_top = -102.0
	_caption.offset_bottom = -35.0
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	frame.add_child(_caption)
	_fade = ColorRect.new()
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_fade)
	var skip: Button = KitButton.make(tr("Skip intro"), &"chevron_right", KitButton.Variant.SUBTLE, _finish)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -208.0
	skip.offset_right = -30.0
	skip.offset_top = 20.0
	skip.offset_bottom = 62.0
	frame.add_child(skip)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	skip.grab_focus()
	_process(0.0)


func _process(delta: float) -> void:
	if _done:
		return
	var player: Player = Player.find_by_peer(get_tree(), multiplayer.get_unique_id())
	for node: Node in get_tree().get_nodes_in_group(Player.GROUP):
		_hide_label(node.get_node_or_null("Head/NameLabel") as Label3D)
	if player != null and _player_input == null:
		_player_input = player.get_input()
		_input_was_enabled = _player_input.enabled
		_player_input.enabled = false
		_player_hud = player.get_node_or_null("HUD") as CanvasLayer
		if _player_hud != null:
			_hud_was_visible = _player_hud.visible
			_player_hud.hide()
		_camera.make_current()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_time += delta
	if _time >= LENGTH:
		_finish()
		return
	var shot: int = mini(int(_time / SHOT_LENGTH), CAPTIONS.size() - 1)
	var offsets: Array[Vector3] = [Vector3(3.8, 2.0, 3.2), Vector3(2.2, 1.0, 0.8), Vector3(0.9, 0.36, 1.6)]
	var within: float = _time - float(shot) * SHOT_LENGTH
	var drift: float = 0.0 if GameSettings.reduce_flashing else 0.18 * within / SHOT_LENGTH
	_camera.position = _desk + offsets[shot] + Vector3(drift, 0, 0)
	_camera.look_at(_desk + Vector3(0, 0.2, 0))
	var fade_alpha: float = (1.0 - clampf(within / 0.65, 0.0, 1.0)) if not GameSettings.reduce_flashing else 0.0
	_fade.color = Color(0.02, 0.024, 0.034, fade_alpha)
	if shot != _shot:
		_shot = shot
		_audio.stop()
		_audio.stream = OpeningCalls.clip(OpeningCalls.INTRO, StringName("shot_%d" % (shot + 1)), GameSettings.caller_voice_language)
		if _audio.stream != null:
			_audio.play()
		_caption.text = tr(CAPTIONS[shot]) if GameSettings.subtitles_enabled or _audio.stream == null else ""


func _input(event: InputEvent) -> void:
	if not _done and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()


func _hide_label(label: Label3D) -> void:
	if label != null and not _world_labels.has(label.get_instance_id()):
		_world_labels[label.get_instance_id()] = label.visible
		label.hide()


func _finish() -> void:
	if _done:
		return
	_done = true
	CallDirector.opening_intro_seen = true
	if is_instance_valid(_player_input):
		_player_input.enabled = _input_was_enabled
	if is_instance_valid(_player_hud):
		_player_hud.visible = _hud_was_visible
	for instance_id: int in _world_labels:
		var label: Label3D = instance_from_id(instance_id) as Label3D
		if label != null:
			label.visible = _world_labels[instance_id]
	var player: Player = Player.find_by_peer(get_tree(), multiplayer.get_unique_id())
	if player != null:
		player.get_camera().make_current()
	elif is_instance_valid(_previous_camera):
		_previous_camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	finished.emit()
	queue_free()


func _exit_tree() -> void:
	GameSettings.set_cinematic_hud(false)
