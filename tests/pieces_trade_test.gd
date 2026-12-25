extends SceneTree
# Pieces panel: give, ask, buy keep the total constant (ask/give) and bots answer by trust
func _initialize() -> void:
	var G = root.get_node("G")
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await create_timer(0.5).timeout
	G.new_game(7)
	var me = G.me()
	var tot0: int = G.S.players.reduce(func(a, p): return a + int(p.pieces), 0)
	var b0: int = me.pieces
	var r1: String = G.piece_trade("Theo", "give", 1)
	var ok1: bool = me.pieces == b0 - 1
	var r2: String = G.piece_trade("Theo", "ask", 1)
	var r3: String = G.piece_trade("Kang", "buy", 2)
	var r4: String = G.piece_trade("Amara", "give", 99)
	var tot1: int = G.S.players.reduce(func(a, p): return a + int(p.pieces), 0)
	print("PTRADE ", r1, "|", r2, "|", r3, "|", r4, " total ", tot0, "->", tot1, " ok=", ok1)
	G.by_name("Theo").pieces = 8; G.adj(G.by_name("Theo"), me, 3); me.pieces = 1
	var offs: Array = G.piece_offers()
	var tb: int = G.S.players.reduce(func(a, p): return a + int(p.pieces), 0)
	var ra: String = G.piece_answer(offs[0], true) if offs.size() > 0 else "none"
	var ta: int = G.S.players.reduce(func(a, p): return a + int(p.pieces), 0)
	print("POFFER n=", offs.size(), " ", ra, " total_same=", tb == ta)
	var ui = null
	for c in m.get_children():
		if c.has_method("open_pieces"): ui = c
	ui.open_pieces(); await create_timer(0.3).timeout
	print("PTRADE panel=", ui.ov_kind)
	quit()
