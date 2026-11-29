class_name OpeningCalls
extends RefCounted

const CRASH: StringName = &"call_highway_crash"
const RESERVOIR: StringName = &"call_drowned_voice"
const INTRO: StringName = &"station_intro"
const LANGUAGES: Array[String] = ["en", "ar-IQ"]
const DIRECTORY: String = "user://opening_voice"
const CRASH_LOCATION: Array[StringName] = [&"where", &"trace", &"where_off_road"]
const RESERVOIR_LOCATION: Array[StringName] = [&"where", &"tech_record"]
static var _water: AudioStreamWAV


static func contains(call_id: StringName) -> bool:
	return call_id == CRASH or call_id == RESERVOIR


static func clip(call_id: StringName, node_id: StringName, language: String) -> AudioStream:
	if not LANGUAGES.has(language) or not (contains(call_id) or call_id == INTRO):
		return null
	var path: String = "%s/%s/%s/%s.mp3" % [DIRECTORY, language, call_id, node_id]
	if not FileAccess.file_exists(path):
		return null
	return AudioStreamMP3.load_from_file(path)


static func line_duration(call_id: StringName, node: DialogueNode) -> float:
	var duration: float = clampf(float(node.line.length()) / 20.0, 1.4, 10.0)
	for language: String in LANGUAGES:
		var stream: AudioStream = clip(call_id, node.id, language)
		if stream != null:
			duration = maxf(duration, stream.get_length())
	return duration + 0.35


static func water_sound() -> AudioStreamWAV:
	if _water != null:
		return _water
	const RATE: int = 22050
	const SAMPLES: int = RATE * 4
	var data: PackedByteArray = PackedByteArray()
	data.resize(SAMPLES * 2)
	for i: int in SAMPLES:
		var t: float = float(i) / RATE
		var value: float = 0.0
		for onset: float in [0.22, 1.47, 2.05, 3.34]:
			var age: float = t - onset
			if age >= 0.0 and age < 0.2:
				var envelope: float = minf(age * 650.0, 1.0) * exp(-age * 34.0)
				value += envelope * (sin(TAU * (680.0 * age - 720.0 * age * age)) + 0.22 * sin(TAU * 1549.0 * age)) * 0.2
		data.encode_s16(i * 2, roundi(clampf(value, -1.0, 1.0) * 32767))
	_water = AudioStreamWAV.new()
	_water.format = AudioStreamWAV.FORMAT_16_BITS
	_water.mix_rate = RATE
	_water.data = data
	_water.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_water.loop_end = SAMPLES
	return _water
