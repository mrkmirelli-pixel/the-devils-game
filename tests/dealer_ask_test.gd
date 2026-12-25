extends SceneTree
# ask the dealer 6 questions in every v8 game: answers must be non-empty, short, no exclamation
const TG := preload("res://scripts/v8/tg.gd")
func _initialize() -> void:
	var G = root.get_node("G")
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0
	for kind in TG.ENG.keys():
		G.new_game(7)
		G.v8_start(kind)
		await create_timer(0.1).timeout
		for q in ["how do I play?", "what can I do now?", "what is the goal", "how am I doing, what is my score", "can you explain the pieces", "what happens when someone busts"]:
			var a: String = G.dealer_answer(q)
			if a == "" or a.contains("!") or a.length() > 420:
				bad += 1
				print("FAIL ", kind, " | ", q, " | ", a)
	print("DEALER_ASK bad=", bad)
	quit()
