extends SceneTree
# countdown flow: lobby clock, automatic move to the room, host rules, prep clock, then play
func _initialize() -> void:
	var G = root.get_node("G")
	G.new_game(7)
	var ok: bool = G.S.stage == "lobby" and G.cd_kind == "lobby" and G.cd_t == 600.0
	G.cd_skip()
	await create_timer(0.3).timeout
	ok = ok and G.S.stage == "v8" and G.intro_on and G.cd_kind == ""
	G.intro_end()
	ok = ok and G.prep_on and G.cd_kind == "prep" and G.cd_t == 1800.0
	G.cd_skip()
	await create_timer(0.3).timeout
	ok = ok and not G.prep_on and G.cd_kind == ""
	await create_timer(3.0).timeout
	print("CD ok=", ok, " stage=", G.S.stage, " who=", G.v8_who)
	quit()
