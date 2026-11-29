## Objective tracker (top-left) and centred announcement banner driven by MissionDirector.
## Authority: LOCAL
class_name ObjectiveHud
extends Control

const ACCENT: Color = Color(0.95, 0.72, 0.25)
const TEXT: Color = Color(0.92, 0.94, 0.96)
const BANNER_SECONDS: float = 6.0
const XP_GAIN: Color = Color(0.55, 0.9, 0.55)
const XP_LOSS: Color = Color(0.95, 0.4, 0.35)
const FEED_SECONDS: float = 3.5

var _tracker: PanelContainer
var _tracker_title: Label
var _tracker_text: Label
var _field_ticker: PanelContainer
var _field_title: Label
var _field_text: Label
var _banner: PanelContainer
var _banner_title: Label
var _banner_subtitle: Label
var _banner_left: float = 0.0
var _feed: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	MissionDirector.objective_changed.connect(func(_text: String) -> void: _refresh())
	MissionDirector.announcement.connect(_show_banner)
	MissionDirector.shift_changed.connect(_refresh)
	CallDirector.opening_changed.connect(_refresh)
	EventBus.call_ring.connect(func(_id: StringName, _data: CallData) -> void: _refresh())
	EventBus.call_connected.connect(func(_id: StringName, _data: CallData) -> void: _refresh())
	EventBus.call_assessment_started.connect(func(_id: StringName) -> void: _refresh())
	Career.xp_gained.connect(_on_xp_gained)
	Career.promoted.connect(func(_rank: int, rank_title: String, unlocks: PackedStringArray) -> void:
		var unlocked: String = ("  ·  Unlocked: " + ", ".join(unlocks)) if not unlocks.is_empty() else ""
		_show_banner("PROMOTED — %s" % rank_title.to_upper(), "Keep answering calls to climb the ranks%s" % unlocked))
	_refresh()


func _build() -> void:
	# Tracker: accent bar, tracked caps title, objective text — no heavy box.
	_tracker = PanelContainer.new()
	var style: StyleBoxFlat = UiKit.style(Color(0.02, 0.025, 0.035, 0.42), 6, 16, 12)
	style.border_color = GameTheme.ACCENT
	style.border_width_left = 3
	_tracker.add_theme_stylebox_override(&"panel", style)
	_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker.position = Vector2(36, 36)
	_tracker.custom_minimum_size = Vector2(340, 0)
	add_child(_tracker)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	_tracker.add_child(column)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 8)
	column.add_child(head)
	var dot: IconView = IconView.make(&"siren", 16, GameTheme.ACCENT)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(dot)
	_tracker_title = UiKit.caps("", 12, GameTheme.ACCENT, &"bold", 2)
	_tracker_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_tracker_title)
	_tracker_text = UiKit.label("", 17, TEXT, &"medium")
	_tracker_text.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.7))
	_tracker_text.add_theme_constant_override(&"shadow_offset_y", 1)
	_tracker_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tracker_text.custom_minimum_size = Vector2(320, 0)
	column.add_child(_tracker_text)
	# Field objectives sit below the bodycam metadata, clear of vitals and weapon readouts.
	_field_ticker = PanelContainer.new()
	var ticker_style: StyleBoxFlat = UiKit.style(Color(0.015, 0.02, 0.028, 0.68), 4, 18, 8)
	ticker_style.border_color = Color(GameTheme.ACCENT, 0.75)
	ticker_style.border_width_bottom = 2
	_field_ticker.add_theme_stylebox_override(&"panel", ticker_style)
	_field_ticker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field_ticker.anchor_left = 0.0
	_field_ticker.anchor_right = 0.0
	_field_ticker.anchor_top = 0.0
	_field_ticker.anchor_bottom = 0.0
	_field_ticker.offset_left = 36
	_field_ticker.offset_right = 596
	_field_ticker.offset_top = 110
	_field_ticker.offset_bottom = 184
	add_child(_field_ticker)
	var ticker_column: VBoxContainer = VBoxContainer.new()
	ticker_column.add_theme_constant_override(&"separation", 2)
	_field_ticker.add_child(ticker_column)
	_field_title = UiKit.caps("", 11, GameTheme.ACCENT, &"bold", 2)
	ticker_column.add_child(_field_title)
	_field_text = UiKit.label("", 16, TEXT, &"medium")
	_field_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_field_text.custom_minimum_size = Vector2(524, 0)
	ticker_column.add_child(_field_text)

	# Banner: cinematic title between two thin rules.
	_banner = PanelContainer.new()
	var backdrop: StyleBoxFlat = UiKit.style(Color(0.01, 0.012, 0.018, 0.6), 0, 80, 18)
	backdrop.border_color = Color(GameTheme.ACCENT, 0.8)
	backdrop.border_width_top = 1
	backdrop.border_width_bottom = 1
	_banner.add_theme_stylebox_override(&"panel", backdrop)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 150
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var banner_column: VBoxContainer = VBoxContainer.new()
	banner_column.add_theme_constant_override(&"separation", 2)
	_banner.add_child(banner_column)
	_banner_title = UiKit.label("", 46, TEXT, &"black_italic")
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_column.add_child(_banner_title)
	_banner_subtitle = UiKit.caps("", 13, Color(1, 1, 1, 0.7), &"semibold", 2)
	_banner_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_column.add_child(_banner_subtitle)
	_banner.modulate.a = 0.0

	_feed = VBoxContainer.new()
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.alignment = BoxContainer.ALIGNMENT_END
	_feed.add_theme_constant_override(&"separation", 4)
	add_child(_feed)
	_feed.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_feed.offset_left = -380
	_feed.offset_right = -40
	_feed.offset_top = -60
	_feed.offset_bottom = 120
	_feed.grow_horizontal = Control.GROW_DIRECTION_BEGIN


func _label(parent: Node, size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override(&"font", GameTheme.font(&"bold"))
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override(&"shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _refresh() -> void:
	var text: String = MissionDirector.objective_text
	if MissionDirector.is_in_mission():
		_tracker.visible = false
		_field_ticker.visible = true
		_banner.offset_top = 220
		_field_title.text = "FIELD OBJECTIVE  //  %s" % MissionDirector.mission_name().to_upper()
		if MissionDirector.state == MissionDirector.State.DEPLOYED and MissionDirector.hostiles_total > 0:
			text += "  ·  Suspects %d/%d" % [MissionDirector.hostiles_left, MissionDirector.hostiles_total]
		_field_text.text = tr(text)
		return
	_field_ticker.visible = false
	_banner.offset_top = 150
	if text == "":
		if CallDirector.opening_in_progress() and not GameState.training_active:
			_tracker.visible = true
			_tracker_title.text = tr("NIGHT WATCH")
			if CallDirector.opening_investigation_pending:
				_tracker_text.text = tr("Confirm the reservoir investigation at the dispatch screen.")
			elif CallDirector.opening_callback != &"":
				_tracker_text.text = tr("Call the witness back from the operations desk.")
			elif CallDirector.current_state == CallDirector.CallState.ASSESSMENT:
				_tracker_text.text = tr("Classify the call on the dispatch screen.")
			elif CallDirector.current_state == CallDirector.CallState.CONNECTED:
				_tracker_text.text = tr("Listen and confirm where the caller is.")
			else:
				_tracker_text.text = tr("Answer the phone at the operations desk.")
			return
		# Between calls: the shift is the goal.
		_tracker.visible = true
		_tracker_title.text = "SHIFT %d" % MissionDirector.shift_number
		var total: String = str(MissionDirector.calls_total) if MissionDirector.calls_total > 0 else "?"
		_tracker_text.text = "Work the 911 line — answer calls at the CAD desks\nCalls handled %d / %s  ·  Public trust %d" % [
			MissionDirector.calls_handled, total, MissionDirector.public_trust]
		return
	_tracker.visible = true
	var title: String = "RESPONSE" if MissionDirector.state == MissionDirector.State.RESPONSE else MissionDirector.mission_name().to_upper()
	_tracker_title.text = title
	if MissionDirector.state == MissionDirector.State.DEPLOYED and MissionDirector.hostiles_total > 0:
		text += "\nSuspects remaining: %d / %d" % [MissionDirector.hostiles_left, MissionDirector.hostiles_total]
	if MissionDirector.is_in_mission():
		text += "\nWait at the police van to leave"
	_tracker_text.text = tr(text)


func _show_banner(title: String, subtitle: String) -> void:
	_banner_title.text = tr(title)
	var lines := subtitle.split("\n")
	for index in lines.size():
		var line := lines[index]
		if line.begins_with("Incorrect submissions: "):
			lines[index] = tr("Incorrect submissions: %d") % line.get_slice(": ", 1).to_int()
		else:
			lines[index] = tr(line)
	_banner_subtitle.text = "\n".join(lines).to_upper()
	_banner_left = BANNER_SECONDS
	_refresh()


func _on_xp_gained(amount: int, reason: String) -> void:
	var label: Label = _label(_feed, 17, GameSettings.indicator_color(&"success" if amount >= 0 else &"danger"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.text = "%+d XP  ·  %s" % [amount, reason]
	var tween: Tween = label.create_tween()
	tween.tween_interval(FEED_SECONDS)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	tween.tween_callback(label.queue_free)
	while _feed.get_child_count() > 6:
		_feed.get_child(0).queue_free()
		_feed.remove_child(_feed.get_child(0))


func _process(delta: float) -> void:
	if _banner_left <= 0.0:
		return
	_banner_left -= delta
	var fade_in: float = clampf((BANNER_SECONDS - _banner_left) / 0.3, 0.0, 1.0)
	var fade_out: float = clampf(_banner_left / 0.6, 0.0, 1.0)
	_banner.modulate.a = minf(fade_in, fade_out)
