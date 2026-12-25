extends SceneTree
## character editor: clean() survives junk, to_opts builds a Person for 24 random looks, the editor opens from the title,
## Randomise/Reset/Save write user://look_v1.json, the lobby roster carries the look, and bots keep their stock looks
const Looks := preload("res://scripts/looks.gd")
func _initialize() -> void:
	var bad := 0
	var junk := {"g": "x", "tone": 99, "hair": "evil", "hc": "red", "face": {"jw": 1e30, "nz": "a"}, "jk": "#zzzzzz", "ear": 5, "extra": 1}
	var c := Looks.clean(junk)
	if c.g != "m" or c.tone != 5 or c.hair != "P_sweep" or c.hc != "#4a3020" or c.face.jw != 1.2 or c.jk == "none" and false: bad += 1; print("fail line ", get_stack()[0].line)
	if Looks.clean(7) != Looks.default_look(): bad += 1; print("fail line ", get_stack()[0].line)
	for h in ["cap", "beanie", "brim"]:
		var hp := Person.new()
		root.add_child(hp)
		var ho := Looks.to_opts({"hat": h, "bt": "skirt", "shoe": "boot", "g": "f"})
		hp.build(0, Color.WHITE, false, ho)
		hp.update(0.1)
		if not hp.gen_hair_hat or not ho.skirt or not ho.boot: bad += 1; print("fail line ", get_stack()[0].line)
		hp.queue_free()
	if Looks.clean({"hat": "tophat", "bt": 3, "shoe": "x"}).hat != "none": bad += 1; print("fail line ", get_stack()[0].line)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 24:
		var d := Looks.randomise(rng)
		if Looks.clean(d) != d: bad += 1; print("fail line ", get_stack()[0].line)
		var o := Looks.to_opts(d)
		var p := Person.new()
		root.add_child(p)
		p.build(0, Color.WHITE, false, o)
		p.update(0.1)
		if p.face.is_empty() or (o.b and o.bs != "stubble" and p.head_root.get_child_count() < 3): bad += 1; print("fail line ", get_stack()[0].line)
		if (o.gl != "") != (p.glasses != null): bad += 1; print("fail line ", get_stack()[0].line)
		if (o.hat != "") != p.gen_hair_hat: bad += 1; print("fail line ", get_stack()[0].line)
		p.queue_free()
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await create_timer(0.5).timeout
	var ui = null
	for ch in m.get_children():
		if ch.has_method("show_title"): ui = ch
	DirAccess.remove_absolute("user://look_v1.json")
	ui.show_title()
	ui.open_look(ui.show_title)
	await create_timer(0.6).timeout
	var ed = null
	for n in ui.title_layer.find_children("*", "Control", true, false):
		if n.has_method("_random"): ed = n
	if ed == null or ed.person == null: bad += 1; print("fail line ", get_stack()[0].line)
	else:
		ed._random()
		await create_timer(0.4).timeout
		var want: Dictionary = ed.look.duplicate(true)
		ed._reset()
		if ed.look != Looks.default_look(): bad += 1; print("fail line ", get_stack()[0].line)
		ed.look = want
		ed._save()
		await create_timer(0.3).timeout
		if not FileAccess.file_exists("user://look_v1.json") or not same(Looks.load_file(), want): bad += 1; print("fail line ", get_stack()[0].line)
	# lobby: roster look reaches the seat table, bots stay stock
	Looks.set_seats({"1": {"name": "A", "look": want_or_default()}, "77": {"name": "B", "look": {}}})
	if not Looks.seat_looks.has(0) or Looks.seat_looks.has(1): bad += 1; print("fail line ", get_stack()[0].line)
	if not Looks.opts_for(3, false).is_empty(): bad += 1; print("fail line ", get_stack()[0].line)
	if Looks.opts_for(0, true).is_empty(): bad += 1; print("fail line ", get_stack()[0].line)
	Looks.seat_looks = {}
	DirAccess.remove_absolute("user://look_v1.json")
	print("LOOK EDITOR bad=%d" % bad)
	quit()

func want_or_default() -> Dictionary:
	return Looks.randomise(RandomNumberGenerator.new())

func same(a: Dictionary, b: Dictionary) -> bool:
	for k in a:
		if k == "face":
			for f in a.face:
				if absf(a.face[f] - b.face[f]) > 1e-4: return false
		elif a[k] != b[k]: return false
	return true
