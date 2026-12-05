extends SceneTree

const Devices = preload("res://integration/avionics/avionics.gd")
var deck = Devices.new()
var errors := PackedStringArray()
var sound_events := 0
var sample := {"sim_time":0.0,"components":[],"auto_braking":true}

func _initialize() -> void:
	deck.device_event.connect(func(kind: String):
		if kind == "fault":
			sound_events += 1
	)
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	if not condition:
		errors.append(description)
		push_error(description)

func advance(seconds: float, focused := true) -> void:
	sample.sim_time += seconds
	deck.update_alerts(sample,focused)

func component(id: String, status: String) -> Dictionary:
	return {"id":id,"name":id,"state":status,"value":null}

func run() -> void:
	sample.components = [component("thruster","OK"),component("arm","OK"),component("sensor","OK")]
	for n in 7200:
		advance(1.0/60.0)
	check(sound_events == 0 and deck.active_faults().is_empty(),"120 s of normal automatic braking must stay silent")
	sample.components[0].state = "LIMIT"
	sample.components[2].state = "OFFLINE"
	advance(0.02)
	check(sound_events == 1 and not deck.alert_book.sensor.pending_tone and deck.alert_book.thruster.pending_tone,"offline link notified first")
	advance(0.5)
	check(sound_events == 1,"simultaneous entries throttled")
	deck.acknowledge_alert()
	check(deck.alert_book.sensor.acknowledged and deck.active_faults().size() == 2,"acknowledging one retains both failures")
	advance(1.0)
	check(sound_events == 2 and not deck.alert_book.thruster.pending_tone,"second entry receives its own tone")
	sample.components[0].state = "OFFLINE"
	advance(3,false)
	check(sound_events == 2 and deck.alert_book.thruster.pending_tone,"focus loss holds an upgraded alert")
	sample.components[0].state = "OK"
	advance(0.1)
	check(sound_events == 2 and not deck.alert_book.has("thruster"),"recovered fault cannot play a late tone")
	sample.components[1].state = "NO DATA"
	advance(2)
	check(sound_events == 3 and deck.alert_details(deck.alert_book.arm)[0] == "CAUSE UNKNOWN","missing source explains no invented cause")
	deck.acknowledge_alert()
	sample.components[1].state = "LIMIT"
	advance(2)
	check(sound_events == 4 and not deck.alert_book.arm.acknowledged,"upgrading an acknowledged state requests fresh acknowledgment")
	for i in 200:
		advance(0.05)
	check(sound_events == 4,"unchanged active states cannot retrigger")
	sample.components[1].state = "OK"
	sample.components[2].state = "OK"
	advance(1)
	check(deck.active_faults().is_empty(),"separate recoveries clear the live fault list")
	print("ALERT CHECK ",JSON.stringify({"normal_seconds":120,"multi_fault_peak":2,"tones":sound_events,"errors":Array(errors)}))
	deck.free()
	quit(0 if errors.is_empty() else 1)
