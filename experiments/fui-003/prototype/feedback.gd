extends Node
# Short, original device cues. The mixer tap records exactly what this bench plays.
var voices := {}
var tap: AudioEffectRecord
var recording_path := ""
func _ready():
	var patterns={"borrow":[260.,340.],"return":[340.,260.],"accept":[520.,740.],"reject":[220.,164.]}
	for action in patterns:
		var data=PackedByteArray()
		var rate=24000
		var n=int(.19*rate)
		data.resize(n*2)
		for i in n:
			var t=float(i)/rate
			var k=0 if t<.085 else 1
			var phase=t if k==0 else t-.085
			var env=minf(1.,phase/.005)*exp(-phase*40.)
			var wave=sin(TAU*patterns[action][k]*phase)+.12*sin(2*TAU*patterns[action][k]*phase)
			data.encode_s16(i*2,int(3800*env*wave))
		var stream=AudioStreamWAV.new()
		stream.format=AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate=rate
		stream.data=data
		var player=AudioStreamPlayer.new()
		player.stream=stream
		add_child(player)
		voices[action]=player
func play_cue(key):
	voices[key].play()
func start_capture(path):
	recording_path=path
	tap=AudioEffectRecord.new()
	tap.format=AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0,tap)
	tap.set_recording_active(true)
func finish_capture():
	if tap==null or not tap.is_recording_active():return
	tap.set_recording_active(false)
	tap.get_recording().save_to_wav(recording_path)

