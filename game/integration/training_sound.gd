extends "res://sound.gd"

func _ready() -> void:
	super()
	_add_sound("fault", console_tone(520,350,0.38,true), CONSOLE, -7.0, 1)
	_add_sound("reject", console_tone(285,190,0.15,false), CONSOLE, -9.0, 1)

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
