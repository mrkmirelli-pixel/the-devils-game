extends SceneTree
# match wager: bet with a bot, finish the match, total Pieces change only through the match payout and the bet
func _initialize() -> void:
	var G = root.get_node("G")
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await create_timer(0.5).timeout
	G.new_game(7)
	G.v8_start("bigsmall"); await create_timer(0.5).timeout
	var mp: Array = G.S.m.mp
	var bn := ""
	for pi in mp:
		if not G.S.players[pi].human: bn = G.S.players[pi].name; break
	G.me().pieces = 5; G.by_name(bn).pieces = 5
	var r: String = G.wager_offer(bn, 1)
	var r2: String = G.wager_offer(bn, 1)
	print("WAGER ", r, " | ", r2, " n=", G.S.m.wagers.size())
	var P := {"rows": [{"name": G.me().name}, {"name": bn}]}
	var a: int = G.me().pieces; var b: int = G.by_name(bn).pieces
	G.wager_settle(P)
	print("WAGER settle me ", a, "->", G.me().pieces, " bot ", b, "->", G.by_name(bn).pieces, " ok=", G.me().pieces == a + 1 and G.by_name(bn).pieces == b - 1)
	quit()
