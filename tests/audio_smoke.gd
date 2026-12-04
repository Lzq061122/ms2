extends SceneTree

const Sound = preload("res://sound.gd")
const SAMPLE_SECONDS := 12.5

var _sound: Node
var _label: Label
var _next_sample := 0
var _elapsed := 0.0
var _event_log: Array[Dictionary] = []
var _state_log: Array[Dictionary] = []
var _cues := {
	315: "fire",
	385: "fire",
	436: "tap",
	451: "confirm",
	475: "mode",
	490: "aim",
	548: "impact",
	635: "fire",
	642: "impact",
}


func _initialize() -> void:
	call_deferred("_setup")


func _setup() -> void:
	_sound = Sound.new()
	root.add_child(_sound)
	_label = Label.new()
	_label.position = Vector2(20, 20)
	root.add_child(_label)


func _physics_process(delta: float) -> bool:
	if not is_instance_valid(_sound):
		return false
	var frame := roundi(_elapsed * 60.0)
	var interior := frame >= 358
	var reverse := frame >= 223 and frame < 279
	var thrust := Vector3.ZERO
	if frame >= 30 and frame < 115:
		thrust.z = -0.32
	elif frame >= 115 and frame < 201:
		thrust.z = -0.92
	elif reverse:
		thrust.z = 0.80
	elif frame >= 570 and frame < 702:
		thrust = Vector3(0.35, 0, -0.85)
	_sound.step(delta, thrust, reverse, interior)
	if _cues.has(frame):
		var kind: String = _cues[frame]
		_sound.event(kind)
		_event_log.append({"frame": frame, "seconds": float(frame) / 60.0, "kind": kind})
	if frame >= _next_sample:
		_state_log.append({"frame": frame, "state": _sound.diagnostics()})
		_next_sample += 30
	_label.text = "REGZ V2  /  AUDIO PATH TEST\n\n%s     %04.1f s\nTHRUST %d%%    BRAKE %s" % [
		"CABIN" if interior else "EXTERIOR", _elapsed, roundi(thrust.length() * 100), str(reverse)]
	_elapsed += delta
	if _elapsed < SAMPLE_SECONDS:
		return false
	var last: Dictionary = _sound.diagnostics()
	var expected := {
		"ignition": 2, "brake": 1, "fire": 3, "tap": 1, "confirm": 1, "mode": 1, "aim": 1, "impact": 2,
	}
	var failed: bool = last.plays != expected
	print("AUDIO_SMOKE_RESULT ", JSON.stringify({
		"passed": not failed, "expected": expected, "events": _event_log, "sampled_state": _state_log,
	}))
	quit(1 if failed else 0)
	return false
