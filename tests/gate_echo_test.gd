extends SceneTree
## Echo gate: an open mic hears nothing while a clip plays and for 0.6 s after.
func _init() -> void:
	var a: Node = load("res://scripts/asr.gd").new()
	var bad := 0
	a.gate_on = true; a._process(0.016)
	if not a.gated(): bad += 1
	a.gate_on = false; a._process(0.3)
	if not a.gated(): bad += 1
	a._process(0.4)
	if a.gated(): bad += 1
	a.free()
	print("ECHO GATE bad=%d" % bad)
	quit()
