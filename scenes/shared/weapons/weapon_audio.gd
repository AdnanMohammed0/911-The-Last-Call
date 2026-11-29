## Recorded firearm effects used by local and remote weapon playback.
class_name WeaponAudio
extends RefCounted

const SAMPLE_RATE: int = 22050
const PISTOL: Array[AudioStreamWAV] = [preload("res://audio/field/pistol_1.wav"), preload("res://audio/field/pistol_2.wav")]
const RIFLE: Array[AudioStreamWAV] = [preload("res://audio/field/rifle_1.wav"), preload("res://audio/field/rifle_2.wav")]
const SHOTGUN := preload("res://audio/field/shotgun_1.wav")

static var _pistol_mix: AudioStreamRandomizer = _mix(PISTOL)
static var _rifle_mix: AudioStreamRandomizer = _mix(RIFLE)

static var _cache: Dictionary[String, AudioStreamWAV] = {}


static func gunshot(key: String, heaviness: float) -> AudioStream:
	if "shotgun" in key:
		return SHOTGUN
	if key in ["pistol", "revolver", "smg"] or heaviness < 0.25:
		return _pistol_mix
	return _rifle_mix


static func _mix(samples: Array[AudioStreamWAV]) -> AudioStreamRandomizer:
	var mix := AudioStreamRandomizer.new()
	mix.random_pitch = 1.06
	for sample in samples:
		mix.add_stream(-1, sample)
	return mix


static func reload_sound(key: String) -> AudioStreamWAV:
	if "shotgun" in key:
		return preload("res://audio/field/reload_shotgun.wav")
	if key in ["pistol", "revolver"]:
		return preload("res://audio/field/reload_pistol.wav")
	return preload("res://audio/field/reload_rifle.wav")


## Short mechanical clicks for reload / dry fire.
static func click(key: String, pitch: float) -> AudioStreamWAV:
	if _cache.has(key):
		return _cache[key]
	var count: int = int(0.06 * SAMPLE_RATE)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(key)
	for i: int in count:
		var t: float = float(i) / SAMPLE_RATE
		var sample: float = (rng.randf_range(-0.6, 0.6) + sin(TAU * pitch * t) * 0.5) * exp(-t * 90.0)
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 26000.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	_cache[key] = stream
	return stream
