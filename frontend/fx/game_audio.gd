extends RefCounted

# 所有音色来自本地采样。独立声道让前一声自然收尾，下一颗仍可准时响起。
const CLIPS := ["button","pick","swipe","snap","back","note","award","bank","finish","blast"]
const VOICES := 12
var samples := {}
var voices: Array[AudioStreamPlayer] = []
var next_voice := 0

func prepare(parent: Node) -> void:
	for name in CLIPS:
		var path := "res://audio/"+str(name)+".wav"
		var stream := AudioStreamWAV.load_from_file(path)
		if stream!=null: samples[name] = stream
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		parent.add_child(player)
		voices.append(player)

func play(cue: String, pitch := 1.0, gain_db := 0.0) -> void:
	if not samples.has(cue): return
	var player := voices[next_voice]
	next_voice = (next_voice+1)%voices.size()
	player.stop()
	player.stream = samples[cue]
	player.volume_db = gain_db-2.5
	player.pitch_scale = pitch
	player.play()

func stop() -> void:
	for player in voices:
		player.stop()
		player.stream = null
	next_voice = 0

# 同一次轻碰，第二颗比第一颗约高 1.5%。连续报分只微调音高。
func pitch_for(index: int, chain: int) -> float:
	return 1.0+.015*mini(5,index)+.006*mini(3,chain-1)
