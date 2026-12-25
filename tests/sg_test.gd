extends SceneTree
func _init():
	var SG = load("res://scripts/showgfx.gd")
	var rows=[{rank=1,name="A",col=Color.RED,pieces=14,delta=3,me=true,info="x"},{rank=2,name="B",col=Color.BLUE,pieces=2,delta=-1,me=false,info=""}]
	var b = SG.ranking_board(rows,"Results",null,0.45,func(r): print("ROW ",r.name),0.1)
	root.add_child(b)
	await process_frame
	print("SG OK ", b.get_child_count())
	quit()
