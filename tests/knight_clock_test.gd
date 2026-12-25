extends SceneTree
const K := preload("res://scripts/v8/knight.gd")
const TG := preload("res://scripts/v8/tg.gd")
func _init() -> void:
	var st: Dictionary = K.create(["A","B","C","D","E","F","G","H"], 1)
	var bad := 0
	var h := int(st.get("hum", -1))
	print("hum=", h, " cur=", st.cur, " clock=", st.clock)
	st.hum = int(st.cur)
	var s0: float = K.decision_sec(st, int(st.cur))
	if s0 <= 0.0: bad += 1
	print("unclocked decision_sec=", s0)
	OS.delay_msec(20); st.clock = 1
	var s1: float = K.decision_sec(st, int(st.cur))
	if s1 >= K.BANK or s1 <= 0.0: bad += 1
	print("clocked decision_sec=", s1, " bad=", bad)
	quit()
