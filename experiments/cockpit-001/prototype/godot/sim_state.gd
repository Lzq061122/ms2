# Fixture simulation state for the cockpit prototype (V2-COCKPIT-001 / MiniMax M4).
# Every reading here is FIXTURE DATA for the design trial. Nothing in this file
# is a real flight model, real damage model or real weapon model.

extends RefCounted

signal changed

const PARTS := ["HEAD", "TORSO", "ARM_R", "ARM_L", "LEG_R", "LEG_L", "BACKPACK", "SHIELD"]
const FUNNEL_COUNT := 6

# States required by the dispatch: normal, right arm 62 %, right arm 0 % with one
# remote unit lost, and recovery.
const STATES := ["NORMAL", "ARM_R_62", "ARM_R_0_FUNNEL_LOST", "RECOVERED"]

# What the screens show for each fixture state. The enum name is an internal key
# and never reaches the pilot.
const STATE_LABEL := {
	"NORMAL": "ALL NOMINAL",
	"ARM_R_62": "ARM R 62%",
	"ARM_R_0_FUNNEL_LOST": "ARM R 0% + UNIT 4 LOST",
	"RECOVERED": "RECOVERED",
}

var state_name := "NORMAL"
var health := {}
var funnel_linked: Array = []
var funnel_shots: Array = []
var targets: Array = []
var page := {"L": 0, "C": 0, "R": 0}
var focus_part := ""        # part pinned by the fault focus interaction
var focus_prev_page := -1   # page to restore when the pin is released
var focus_screen := ""      # which MFD was re-paged by the pin
var cursor_mode := false
var time := 0.0
var heading := 0.0
var speed := 0.0
var g_load := 1.0


func _init() -> void:
	apply("NORMAL")


func apply(s: String) -> void:
	state_name = s
	for p in PARTS:
		health[p] = 100.0
	funnel_linked = []
	funnel_shots = []
	for i in FUNNEL_COUNT:
		funnel_linked.append(true)
		funnel_shots.append(7)
	match s:
		"ARM_R_62":
			health["ARM_R"] = 62.0
		"ARM_R_0_FUNNEL_LOST":
			health["ARM_R"] = 0.0
			health["SHIELD"] = 41.0
			funnel_linked[3] = false
			funnel_shots[3] = 0
		"RECOVERED":
			pass
	# Targets are fixed fixture contacts so every screenshot is comparable.
	targets = [
		{"id": "T-01", "az": -6.0, "el": 9.0, "range": 640.0, "cls": "MS", "state": "TRACK"},
		{"id": "T-02", "az": 14.0, "el": 3.0, "range": 1180.0, "cls": "MS", "state": "TRACK"},
		{"id": "T-03", "az": -31.0, "el": 14.0, "range": 2100.0, "cls": "DEBRIS", "state": "ID"},
		{"id": "T-04", "az": 47.0, "el": 8.0, "range": 880.0, "cls": "MS", "state": "LOST"},
		{"id": "T-05", "az": -62.0, "el": -2.0, "range": 3200.0, "cls": "SHIP", "state": "ID"},
	]
	changed.emit()


func state_label() -> String:
	return STATE_LABEL.get(state_name, state_name)


func faults() -> Array:
	var out := []
	for p in PARTS:
		if health[p] < 70.0:
			out.append(p)
	return out


func linked_funnels() -> int:
	var n := 0
	for b in funnel_linked:
		if b:
			n += 1
	return n


func worst_part() -> String:
	var worst := ""
	var wv := 100.0
	for p in PARTS:
		if health[p] < wv:
			wv = health[p]
			worst = p
	return worst


func consequences(part: String) -> String:
	var h: float = health[part]
	match part:
		"ARM_R":
			if h <= 0.5:
				return "RIFLE OFFLINE  /  MELEE R  OFFLINE"
			if h < 70.0:
				return "RIFLE AIM RATE -38%"
			return "NO EFFECT"
		"SHIELD":
			if h <= 0.5:
				return "BEAM CANNON OFFLINE  /  4 MSL SAFE"
			if h < 70.0:
				return "BEAM CANNON 7.8MW OFFLINE  /  4 MSL SAFE"
			return "NO EFFECT"
		"ARM_L":
			return "SHIELD MOUNT OFFLINE" if h < 70.0 else "NO EFFECT"
		"LEG_R", "LEG_L":
			return "THRUST VECTOR -12%  /  AMBAC ASYM" if h < 70.0 else "NO EFFECT"
		"HEAD":
			return "SENSOR RANGE 21300m -> 14200m" if h < 70.0 else "NO EFFECT"
		"TORSO":
			return "COCKPIT SEAL WARNING" if h < 70.0 else "NO EFFECT"
		"BACKPACK":
			return "FIN FUNNEL RACK FEED OFFLINE" if h < 70.0 else "NO EFFECT"
	return "NO EFFECT"
