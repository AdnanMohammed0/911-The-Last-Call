extends Interactable

var observation: String
var matches_lead: bool
var sample_index: int

func _ready() -> void:
	super()
	max_distance = 2.8
	hold_duration = 0.8
	prompt_text = "Submit this finding"
	single_use = true
	var call_id := MissionDirector.mission_call_id
	var size := Vector3(0.55, 0.40, 0.32)
	var color := Color("485463")
	match call_id:
		&"call_shoplifting", &"call_noise_construction", &"call_cult_hideout":
			var model := "res://assets/3D/polyhaven/cardboard_box_01/cardboard_box_01_1k.gltf"
			if call_id == &"call_noise_construction":
				model = "res://assets/3D/polyhaven/portable_generator/portable_generator_1k.gltf"
			elif call_id == &"call_cult_hideout":
				model = "res://assets/3D/station_props/server_rack.glb"
			var prop := ModelKit.place(self, model, "Source", Vector3(0, -0.34, 0), 0, ModelKit.Fit.LONGEST, 0.9)
			if prop == null:
				_box(size, color)
		&"call_diversion_suspicious_van":
			size = Vector3(0.62, 0.24, 0.025)
			_box(size, Color("efe5c8"))
			var plate := Label3D.new()
			plate.text = observation.trim_prefix("Plate ")
			plate.pixel_size = 0.002
			plate.modulate = Color("143143")
			plate.position.z = 0.018
			add_child(plate)
		&"call_diversion_breakin":
			_box(Vector3(0.45, 0.40, 0.08), Color("694f36"))
			var finishes: Array[Color] = [Color.SILVER, Color.SADDLE_BROWN, Color.DIM_GRAY]
			_box(Vector3(0.31, 0.09, 0.12), finishes[sample_index])
		_:
			_box(size, color)
			_box(Vector3(0.38, 0.22, 0.04), Color("171d24")).position.z = 0.17
	if call_id not in [&"call_diversion_breakin", &"call_diversion_suspicious_van", &"call_shoplifting"]:
		_add_source_sound()
	var shape := CollisionShape3D.new()
	var hitbox := BoxShape3D.new()
	hitbox.size = Vector3(0.85, 0.85, 0.75)
	shape.shape = hitbox
	add_child(shape)
	var caption := ObjectiveMarker.attach(self, observation, 0.4)
	caption.no_depth_test = false
	caption.visibility_range_end = 4.5
	caption.show()
	var marker := ObjectiveMarker.attach(self, "INSPECT", 0.75)
	marker.show()
	MissionDirector.state_changed.connect(func(state: MissionDirector.State) -> void:
		if state != MissionDirector.State.DEPLOYED:
			enabled = false
			_retire())


func _box(size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	add_child(visual)
	return visual


func _add_source_sound() -> void:
	var sound: AudioStream
	match observation:
		"Identical bursts on loop":
			sound = preload("res://audio/field/rifle_2.wav")
		"Footsteps on gravel":
			sound = preload("res://audio/field/gravel.ogg")
	if sound == null:
		return
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = sound
	speaker.bus = &"SFX"
	speaker.unit_size = 2.0
	speaker.max_distance = 12.0
	speaker.volume_db = -15.0
	add_child(speaker)
	speaker.play()
	var interval := Timer.new()
	interval.wait_time = maxf(2.75, sound.get_length() + 1.25)
	interval.timeout.connect(func() -> void:
		if enabled:
			speaker.play())
	add_child(interval)
	interval.start()


func _can_interact(_peer_id: int) -> bool:
	return MissionDirector.state == MissionDirector.State.DEPLOYED and MissionDirector.mission_kind == &"trace"


func _on_interact(_peer_id: int) -> void:
	MissionDirector.submit_field_finding(matches_lead, observation)


func _on_interacted(_peer_id: int) -> void:
	_retire()


func _retire() -> void:
	collision_layer = 0
	hide()
	for child in get_children():
		if child is AudioStreamPlayer3D:
			(child as AudioStreamPlayer3D).stop()
