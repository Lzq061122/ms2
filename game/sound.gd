extends Node

const HULL: StringName = &"Regz structure"
const VECTOR: StringName = &"Regz directional thrust"
const CONSOLE: StringName = &"Regz cockpit"
const FIRE = preload("res://content/audio/beam_fire.wav")
const FIRE_CABIN = preload("res://content/audio/beam_cabin.wav")
const HIT = preload("res://content/audio/target_impact.wav")
const SERVO = preload("res://content/audio/servo_aim.wav")
const TAP = preload("res://content/audio/switch_tap.wav")
const CONFIRM = preload("res://content/audio/screen_confirm.wav")
const MODE = preload("res://content/audio/flight_mode.wav")
const IGNITE = preload("res://content/audio/thrust_ignite.wav")
const BRAKE = preload("res://content/audio/thrust_brake.wav")
const TURBINE = preload("res://content/audio/thrust_core.wav")
const SHEAR = preload("res://content/audio/thrust_shear.wav")
const CABIN_AIR = preload("res://content/audio/cabin_air.wav")

var _hull_filter: AudioEffectLowPassFilter
var _vector_pan: AudioEffectPanner
var _turbine: AudioStreamPlayer
var _shear: AudioStreamPlayer
var _cabin: AudioStreamPlayer
var _cabin_discharge: AudioStreamPlayer
var _sounds: Dictionary[String, AudioStreamPlayer] = {}
var _plays: Dictionary[String, int] = {}
var _power := 0.0
var _brake_mix := 0.0
var _cabin_mix := 0.0
var _discharge_duck := 0.0
var _duck_hold := 0.0
var _ignition_delay := 0.0
var _ignited := false
var _reversing := false
var _view_set := false


func _ready() -> void:
	_hull_filter = AudioEffectLowPassFilter.new()
	_hull_filter.db = AudioEffectFilter.FILTER_24DB
	_hull_filter.resonance = 0.70
	_hull_filter.cutoff_hz = 18000.0
	_vector_pan = AudioEffectPanner.new()
	var hull_bus := _bus(HULL, &"Master")
	AudioServer.add_bus_effect(hull_bus, _hull_filter)
	AudioServer.add_bus_effect(_bus(VECTOR, HULL), _vector_pan)
	_bus(CONSOLE, &"Master")

	_turbine = _loop(TURBINE, VECTOR)
	_shear = _loop(SHEAR, VECTOR)
	_cabin = _loop(CABIN_AIR, CONSOLE)
	_add_sound("ignition", IGNITE, VECTOR, -3.0, 1)
	_add_sound("brake", BRAKE, VECTOR, -2.0, 1)
	_add_sound("aim", SERVO, HULL, -3.0, 1)
	_add_sound("fire", FIRE, HULL, -0.5, 3)
	_add_sound("impact", HIT, HULL, -3.5, 3)
	_add_sound("tap", TAP, CONSOLE, -1.0, 2)
	_add_sound("confirm", CONFIRM, CONSOLE, -1.0, 2)
	_add_sound("mode", MODE, CONSOLE, -1.0, 2)
	_cabin_discharge = AudioStreamPlayer.new()
	_cabin_discharge.stream = FIRE_CABIN
	_cabin_discharge.bus = CONSOLE
	_cabin_discharge.volume_db = -80.0
	_cabin_discharge.max_polyphony = 2
	add_child(_cabin_discharge)


func _bus(bus_name: StringName, send: StringName) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		index = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, send)
	else:
		while AudioServer.get_bus_effect_count(index) > 0:
			AudioServer.remove_bus_effect(index, 0)
	return index


func _add_sound(kind: String, stream: AudioStream, target_bus: StringName, gain_db: float, voices: int) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = target_bus
	player.volume_db = gain_db
	player.max_polyphony = voices
	add_child(player)
	_sounds[kind] = player
	_plays[kind] = 0


func _loop(sample: AudioStreamWAV, target_bus: StringName) -> AudioStreamPlayer:
	var stream := sample.duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = target_bus
	player.volume_db = -80.0
	add_child(player)
	player.play()
	return player


func _follow(value: float, target: float, seconds: float, delta: float) -> float:
	return lerpf(value, target, 1.0 - exp(-delta / seconds))


func step(delta: float, thrust: Vector3, braking: bool, interior: bool) -> void:
	var target_power := clampf(thrust.length(), 0.0, 1.0)
	var target_interior := float(interior)
	if not _view_set:
		_cabin_mix = target_interior
		_view_set = true
	_cabin_mix = _follow(_cabin_mix, target_interior, 0.14, delta)
	_power = _follow(_power, target_power, 0.10 if target_power > _power else 0.22, delta)
	var counter_thrust := braking and target_power > 0.09
	_brake_mix = _follow(_brake_mix, float(counter_thrust), 0.12, delta)

	# A threshold pair prevents small changes in pilot input from retriggering ignition.
	_ignition_delay = maxf(0.0, _ignition_delay - delta)
	if not _ignited and target_power > 0.13:
		_ignited = true
		if not counter_thrust and _ignition_delay == 0.0:
			event("ignition")
			_ignition_delay = 0.21
	elif target_power < 0.055:
		_ignited = false
	if counter_thrust and not _reversing:
		event("brake")
	_reversing = counter_thrust

	_duck_hold = maxf(0.0, _duck_hold - delta)
	_discharge_duck = _follow(_discharge_duck, float(_duck_hold > 0.0), 0.035 if _duck_hold > 0.0 else 0.26, delta)
	var thrust_gain_db := -_discharge_duck * lerpf(3.0, 5.0, _cabin_mix)
	_turbine.volume_db = linear_to_db(maxf(0.0001, 0.83 * pow(_power, 1.16))) + thrust_gain_db
	_turbine.pitch_scale = lerpf(0.76, 1.12, _power) - 0.12 * _brake_mix
	_shear.volume_db = linear_to_db(maxf(0.0001, 0.62 * pow(_power, 1.31))) + thrust_gain_db
	_shear.pitch_scale = lerpf(0.80, 1.18, _power) - 0.19 * _brake_mix
	_cabin.volume_db = linear_to_db(maxf(0.0001, _cabin_mix * (0.35 + 0.17 * _power)))
	_cabin.pitch_scale = 0.92 + 0.11 * _power

	_hull_filter.cutoff_hz = exp(lerpf(log(18000.0), log(1350.0), _cabin_mix))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(HULL), lerpf(0.0, -5.0, _cabin_mix))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(CONSOLE), lerpf(-11.0, 0.0, _cabin_mix))
	_vector_pan.pan = _follow(_vector_pan.pan, -thrust.x * lerpf(0.45, 0.20, _cabin_mix), 0.09, delta)
	_cabin_discharge.volume_db = linear_to_db(maxf(0.0001, pow(_cabin_mix, 2.0)))


func event(kind: String) -> void:
	var player: AudioStreamPlayer = _sounds.get(kind)
	if player == null:
		return
	_plays[kind] += 1
	player.play()
	if kind == "fire":
		# The cabin hears the mount reacting through the frame as well as the muffled discharge.
		_cabin_discharge.play()
		_duck_hold = 0.15


func diagnostics() -> Dictionary:
	return {
		"plays": _plays.duplicate(),
		"power": snappedf(_power, 0.001),
		"cabin_mix": snappedf(_cabin_mix, 0.001),
		"structure_cutoff_hz": roundi(_hull_filter.cutoff_hz),
		"lateral_pan": snappedf(_vector_pan.pan, 0.001),
		"turbine_db": snappedf(_turbine.volume_db, 0.1),
		"discharge_duck": snappedf(_discharge_duck, 0.001),
	}
