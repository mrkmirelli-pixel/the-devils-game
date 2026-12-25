extends Node
var h
var fr := 0
func _ready() -> void:
	h = load("res://scripts/host_rig.gd").new()
	add_child(h)
	pass
	G.host_cur = "Welcome to the house. Tonight, one of you will lie, and one of you will pay for it."
func _process(_d: float) -> void:
	fr += 1
	if fr in [40, 140, 260, 380]:
		var img: Image = h.vp.get_texture().get_image()
		img.save_png("res://shots_v3/test_host_%d.png" % fr)
	if fr == 300:
		h.shot = 1; h.shot_t = 0; h._cut()
	if fr == 381:
		get_tree().quit()
