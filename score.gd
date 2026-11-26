extends RefCounted

const RATE := 16000
const LENGTH := 24.0
const SCALE := [146.83,164.81,196.00,220.00,261.63,293.66,329.63,392.00]
const MELODY := [0,3,4,2,1,2,5,3,0,2,4,6,5,3,2,1,0,4,7,5,3,2,4,1]

static func play(parent: Node) -> void:
	var data := PackedByteArray()
	var samples := int(RATE*LENGTH)
	data.resize(samples*2)
	for i in range(samples):
		var time := float(i)/RATE
		var breath := 0.52+0.32*sin(TAU*time/8.0)+0.16*sin(TAU*time/3.0)
		var wave := 0.062*sin(TAU*73.333333*time) + 0.026*sin(TAU*110.0*time)
		for i_wind in range(7):
			var wind_freq := 36.0+float(i_wind*i_wind)*3.0
			wave += breath*0.009*sin(TAU*wind_freq*time+0.71*sin(TAU*time/6.0+float(i_wind)))
		for echo in range(3):
			var previous := fposmod(time-float(echo)*0.31,LENGTH)
			var beat := int(previous)
			var age := previous-beat
			var frequency: float = SCALE[MELODY[beat]]
			var envelope := minf(age*85,1.0)*pow(1.0-age,2.6)
			var attack := sin(TAU*age*frequency)+0.27*sin(TAU*age*frequency*2.002)+0.12*sin(TAU*age*frequency*3.01)
			wave += attack*envelope*0.32*pow(0.53,echo)
		data.encode_s16(i*2,int(wave*11500))
	var loop := AudioStreamWAV.new()
	loop.format = AudioStreamWAV.FORMAT_16_BITS
	loop.mix_rate = RATE
	loop.data = data
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = samples
	var player := AudioStreamPlayer.new()
	parent.add_child(player)
	player.stream = loop
	player.volume_db = -7
	player.play()
