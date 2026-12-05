extends "res://sound.gd"

func _ready() -> void:
	super()
	_sounds["fire"].stream = preload("res://integration/audio/pulse.wav")
	_cabin_discharge.stream = preload("res://integration/audio/pulse_mount.wav")
	_sounds["ignition"].volume_db -= 3.0
	_sounds["brake"].volume_db -= 4.0
	var jet_filter := AudioEffectLowPassFilter.new()
	jet_filter.cutoff_hz = 2400.0
	jet_filter.resonance = 0.7
	AudioServer.add_bus_effect(AudioServer.get_bus_index(VECTOR),jet_filter)
	_add_sound("fault", console_tone(380,268,0.34,true), CONSOLE, -13.0, 1)
	_add_sound("reject", console_tone(270,192,0.15,false), CONSOLE, -14.0, 1)

func console_tone(high:float,low:float,duration:float,split:bool) -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	var frames := roundi(duration*sample.mix_rate)
	var pcm := PackedByteArray()
	pcm.resize(frames*2)
	var phase := 0.0
	for i in frames:
		var t := float(i)/frames
		var pitch := high if t<0.47 else low
		var level := minf(1.,minf(t,1.-t)*22.)
		if split:level *= clampf(absf(t-0.47)*28.-0.55,0.,1.)
		phase += TAU*pitch/sample.mix_rate
		pcm.encode_s16(i*2,roundi((sin(phase)+0.17*sin(2.*phase))*level*14200.))
	sample.data=pcm
	return sample
