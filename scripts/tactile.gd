extends Node
## Tactile props. Cards lift, bend a little, turn over with weight and settle with a soft felt thud; chips drop onto
## their stacks and clink, one after another; case lids swing open heavily and slam shut; stones taken in the cage
## travel in the taker's hand and are set down beside them. Each landing gives the camera a tiny nudge.
## The game state stays the source of truth: the world tells this node what each prop should look like, and the
## change is played out instead of popping.
var w
var lid_t := {}        # lid node id -> target angle
var stack_n := {}      # stack key -> visible count
var card_up := {}      # card index -> face up
var busy_cards := {}

func _fast() -> bool:
	return G.AUTO and not (w and w.shooting)

func _tw() -> Tween:
	return create_tween().set_ignore_time_scale(false)

# ---------------------------------------------------------------- cards
## Turn a card to its face. set_face is called at the moment the card is edge-on, so the face appears mid-turn.
func flip_card(k: int, c: Dictionary, up: bool, set_face: Callable, delay: float = 0.0) -> void:
	if card_up.get(k, false) == up and not busy_cards.has(k):
		if not busy_cards.has(k): set_face.call(up)
		return
	card_up[k] = up
	var n: Node3D = c.n
	if _fast() or not n.is_visible_in_tree():
		set_face.call(up)
		return
	if not c.has("rest_p"):
		c["rest_p"] = n.position
		c["rest_r"] = n.rotation
	var rp: Vector3 = c.rest_p
	var rr: Vector3 = c.rest_r
	busy_cards[k] = true
	c["busy"] = true
	var t := _tw()
	t.tween_interval(delay)
	# lift off the rack: quick, decelerating, a little toward the player
	t.tween_property(n, "position", rp + Vector3(0, 0.075, 0.05), 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(n, "rotation:x", rr.x * 0.35, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# the first half of the turn speeds up, the card flexes a touch
	t.tween_property(n, "rotation:z", PI / 2, 0.17).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(n, "scale", Vector3(0.97, 1.0, 1.03), 0.17)
	t.tween_callback(func():
		set_face.call(up)
		n.rotation.z = -PI / 2)
	# second half slows into place
	t.tween_property(n, "rotation:z", 0.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(n, "scale", Vector3.ONE, 0.2)
	# fall back with weight, then a small settle
	t.tween_property(n, "position", rp, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(n, "rotation:x", rr.x, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func():
		G.snd("card")
		if w: w.cam_kick(0.0035))
	t.tween_property(n, "position", rp + Vector3(0, 0.005, 0), 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(n, "position", rp, 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(func():
		busy_cards.erase(k)
		c.erase("busy"))

func reset_cards() -> void:
	card_up.clear()

# ---------------------------------------------------------------- chip stacks
## Show the first `count` nodes of a stack; new chips drop in one by one, removed chips lift away.
func stack(key: String, chips: Array, count: int, drop_h: float = 0.22) -> void:
	var was: int = stack_n.get(key, -1)
	stack_n[key] = count
	if was < 0 or _fast() or chips.is_empty() or not (chips[0] as Node3D).get_parent().is_visible_in_tree():
		for j in chips.size(): (chips[j] as Node3D).visible = j < count
		return
	for j in chips.size():
		var ch: Node3D = chips[j]
		if not ch.has_meta("rest"): ch.set_meta("rest", ch.position)
	if count > was:
		for j in range(was, mini(count, chips.size())):
			var ch: Node3D = chips[j]
			var rest: Vector3 = ch.get_meta("rest")
			ch.visible = false
			var t := _tw()
			t.tween_interval(0.07 * (j - was))
			t.tween_callback(func():
				ch.position = rest + Vector3(0, drop_h, 0)
				ch.visible = true)
			t.tween_property(ch, "position", rest, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.tween_callback(func():
				G.snd("chip"))
			t.tween_property(ch, "position", rest + Vector3(0, 0.004, 0), 0.05).set_ease(Tween.EASE_OUT)
			t.tween_property(ch, "position", rest, 0.06).set_ease(Tween.EASE_IN)
	elif count < was:
		for j in range(count, mini(was, chips.size())):
			var ch2: Node3D = chips[j]
			var rest2: Vector3 = ch2.get_meta("rest")
			var t2 := _tw()
			t2.tween_interval(0.05 * (was - 1 - j))
			t2.tween_property(ch2, "position", rest2 + Vector3(0, 0.08, 0), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			t2.tween_callback(func():
				ch2.visible = false
				ch2.position = rest2)

# ---------------------------------------------------------------- case lids
## Heavy lid: opens with a slow swing that overshoots a hair, closes with a slam.
func lid(node: Node3D, angle: float) -> void:
	var id := node.get_instance_id()
	if is_equal_approx(float(lid_t.get(id, 999.0)), angle):
		return
	var first := not lid_t.has(id)
	lid_t[id] = angle
	if first or _fast() or not node.is_visible_in_tree():
		node.rotation.x = angle
		return
	var t := _tw()
	if absf(angle) > absf(node.rotation.x):
		G.snd("latch")
		t.tween_property(node, "rotation:x", angle, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		t.tween_property(node, "rotation:x", angle, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(func():
			G.snd("crate")
			if w: w.cam_kick(0.004))

## Crates rise out of an opened case one at a time.
func rise(nodes: Array) -> void:
	if _fast():
		return
	for j in nodes.size():
		var n: Node3D = nodes[j]
		if not n.visible: continue
		if not n.has_meta("rest"): n.set_meta("rest", n.position)
		var rest: Vector3 = n.get_meta("rest")
		n.position = rest - Vector3(0, 0.12, 0)
		var t := _tw()
		t.tween_interval(0.35 + 0.12 * j)
		t.tween_property(n, "position", rest, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_callback(func(): G.snd("crate"))

# ---------------------------------------------------------------- true grabs
## A person picks up copies of `items` (meshes left where they are), carries them in the hand, and sets them down
## at `dest`. The copies stay there for `keep` seconds, then sink away.
func grab_carry(r: Person, items: Array, dest: Vector3, keep: float = 4.0, snd_pick: String = "stone", snd_put: String = "stone") -> void:
	if r == null or items.is_empty() or _fast():
		return
	var copies: Array = []
	for it in items:
		var src: Node3D = it
		var cp: Node3D = src.duplicate()
		w.add_child(cp)
		cp.global_transform = src.global_transform
		cp.visible = true
		copies.append(cp)
	var first: Node3D = copies[0]
	r.reach_to(first.global_position, "r", 0.7, func():
		G.snd(snd_pick)
		# everything goes into the hand and travels with it
		for j in copies.size():
			var c: Node3D = copies[j]
			var g := c.global_transform
			c.get_parent().remove_child(c)
			r.hand_r.add_child(c)
			c.global_transform = g
			var t := _tw()
			t.tween_property(c, "position", Vector3(0.01 * j, 0.07 + 0.012 * j, 0.03), 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		r.reach_to(dest, "r", 0.9, func():
			for j in copies.size():
				var c2: Node3D = copies[j]
				var g2 := c2.global_transform
				c2.get_parent().remove_child(c2)
				w.add_child(c2)
				c2.global_transform = g2
				var to := dest + Vector3((j % 3) * 0.05 - 0.05, 0.0, (j / 3) * 0.05)
				var t2 := _tw()
				t2.tween_interval(0.04 * j)
				t2.tween_property(c2, "global_position", to, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				t2.tween_callback(func(): G.snd(snd_put))
				t2.tween_interval(keep)
				t2.tween_property(c2, "global_position", to - Vector3(0, 0.05, 0), 0.4)
				t2.tween_callback(c2.queue_free)
			if w: w.cam_kick(0.003)))

## A hand picks a card up from in front of its player, carries it to its place on the felt and lets go; then cb (the turn-over).
var placing := {}
func hand_place(k: int, r, c: Dictionary, from_g: Vector3, cb: Callable) -> void:
	if placing.has(k):
		return
	placing[k] = true
	var n: Node3D = c.n
	if r == null or _fast() or not n.is_visible_in_tree() or not c.has("rest_p"):
		cb.call()
		return
	var par := n.get_parent()
	var to_g: Vector3 = par.to_global(c.rest_p)
	c["busy"] = true
	n.global_position = from_g
	r.reach_to(from_g, "r", 0.5, func():
		G.snd("card")
		var g := n.global_transform
		par.remove_child(n)
		r.hand_r.add_child(n)
		n.global_transform = g
		_tw().tween_property(n, "position", Vector3(0, 0.06, 0.03), 0.12)
		r.reach_to(to_g + Vector3(0, 0.03, 0), "r", 0.6, func():
			var g2 := n.global_transform
			n.get_parent().remove_child(n)
			par.add_child(n)
			n.global_transform = g2
			var t := _tw().set_parallel(true)
			t.tween_property(n, "position", c.rest_p, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.tween_property(n, "rotation", c.rest_r, 0.14)
			t.chain().tween_callback(func():
				G.snd("card_slide")
				c["busy"] = false
				if w: w.cam_kick(0.002)
				cb.call())))

# ---------------------------------------------------------------- the peek
## Your private clue cards: the hand slides them off the felt, tips them up toward your eyes like a poker hand,
## holds them while you read, then lays them back face down.
var peeked := ""
func peek(key: String, pair: Node3D, r: Person, cam: Camera3D, hold_s: float = 3.2) -> void:
	if peeked == key:
		return
	peeked = key
	if _fast() or r == null or cam == null or not pair.is_visible_in_tree():
		return
	if not pair.has_meta("rest"): pair.set_meta("rest", pair.global_transform)
	var rest: Transform3D = pair.get_meta("rest")
	pair.global_transform = rest
	var t := _tw()
	t.tween_interval(1.4)
	t.tween_callback(func():
		r.reach_to(rest.origin + Vector3(0, 0.02, 0), "r", 0.7, func():
			G.snd("card_slide")
			var c := cam.global_transform
			var eye := c.origin - c.basis.z * 0.42 - c.basis.y * 0.12
			# face toward the eye, tilted a little back, as if held at the table edge
			var tf := Transform3D(Basis.looking_at(c.origin - eye, c.basis.y, true), eye)
			tf.basis = tf.basis * Basis(Vector3.RIGHT, PI / 2)
			var t2 := _tw()
			t2.tween_method(func(u: float):
				var e := u * u * (3.0 - 2.0 * u)
				var lift := Vector3(0, sin(u * PI) * 0.04, 0)
				pair.global_transform = rest.interpolate_with(tf, e)
				pair.global_position += lift, 0.0, 1.0, 0.75)
			r.reach_to(eye - c.basis.y * 0.06, "r", 0.75, Callable())
			t2.tween_interval(hold_s)
			t2.tween_method(func(u: float):
				var e := u * u * (3.0 - 2.0 * u)
				pair.global_transform = tf.interpolate_with(rest, e), 0.0, 1.0, 0.6)
			t2.tween_callback(func():
				G.snd("card")
				if w: w.cam_kick(0.002))))
