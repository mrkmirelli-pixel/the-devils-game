extends SceneTree
## Voice chat Off: nothing can start the microphone, open mic or voice send; turning On restores it.
func _init() -> void:
	var a: Node = load("res://scripts/asr.gd").new()
	var bad := 0
	a.mic_ok = true; a.ready_ok = true
	a.set_voice_on(false)
	if a.available() or a.voice_tx_ok(): bad += 1
	a.start(); if a.listening: bad += 1
	a.set_open_mic(true); if a.open_mic: bad += 1
	a.set_voice_tx(true); if a.tx_voice: bad += 1
	a.set_voice_on(true)
	if not a.available(): bad += 1
	a.free()
	print("VOICE OFF bad=%d" % bad)
	quit()
