extends RefCounted
## Modelled piece geometry for v8 boards: bevelled rounded slabs (cards and tiles), card-back lattices, extruded glyph text, chip rims.
## All meshes are built in code (SurfaceTool / TextMesh), nothing is imported.

## rounded rectangle outline in the XZ plane, counter-clockwise in (x, z)
static func outline(w: float, d: float, r: float, seg: int = 4) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var hx := w * 0.5; var hz := d * 0.5
	r = clampf(r, 0.0005, minf(hx, hz) - 0.0002)
	var cs := [Vector2(hx - r, hz - r), Vector2(-hx + r, hz - r), Vector2(-hx + r, -hz + r), Vector2(hx - r, -hz + r)]
	for q in 4:
		for s in seg + 1:
			var a := (float(q) + float(s) / float(seg)) * PI * 0.5
			pts.append(cs[q] + Vector2(cos(a), sin(a)) * r)
	return pts

## bevelled slab, top at +h/2, bottom at -h/2, corner radius r, bevel b
static func slab(w: float, d: float, h: float, r: float, b: float) -> ArrayMesh:
	b = minf(b, h * 0.45)
	var rings := [[b, h * 0.5], [0.0, h * 0.5 - b], [0.0, -h * 0.5]]
	var polys: Array = []
	for rg in rings:
		polys.append(outline(w - 2.0 * rg[0], d - 2.0 * rg[0], maxf(r - rg[0], 0.0008)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top: PackedVector2Array = polys[0]
	var n := top.size()
	var yt: float = rings[0][1]
	for i in n:
		var p := top[i]; var q := top[(i + 1) % n]
		st.add_vertex(Vector3(0, yt, 0)); st.add_vertex(Vector3(p.x, yt, p.y)); st.add_vertex(Vector3(q.x, yt, q.y))
	for k in 2:
		var pa: PackedVector2Array = polys[k]; var pb: PackedVector2Array = polys[k + 1]
		var ya: float = rings[k][1]; var yb: float = rings[k + 1][1]
		for i in n:
			var j := (i + 1) % n
			var a0 := Vector3(pa[i].x, ya, pa[i].y); var a1 := Vector3(pa[j].x, ya, pa[j].y)
			var b0 := Vector3(pb[i].x, yb, pb[i].y); var b1 := Vector3(pb[j].x, yb, pb[j].y)
			st.add_vertex(a0); st.add_vertex(b1); st.add_vertex(a1)
			st.add_vertex(a0); st.add_vertex(b0); st.add_vertex(b1)
	st.generate_normals()
	return st.commit()

## card back lattice: raised pyramids on a diamond grid, sitting on y = 0
static func lattice(w: float, d: float, pitch: float, hgt: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hs := pitch * 0.42
	var nx := int(floor(w / pitch)); var nz := int(floor(d / pitch))
	for ix in nx:
		for iz in nz:
			var c := Vector3((float(ix) + 0.5 - float(nx) * 0.5) * pitch, 0.0, (float(iz) + 0.5 - float(nz) * 0.5) * pitch)
			var e := Vector3(c.x + hs, 0, c.z); var s := Vector3(c.x, 0, c.z + hs)
			var wv := Vector3(c.x - hs, 0, c.z); var nv := Vector3(c.x, 0, c.z - hs)
			var ap := Vector3(c.x, hgt, c.z)
			for tri in [[e, ap, s], [s, ap, wv], [wv, ap, nv], [nv, ap, e]]:
				st.add_vertex(tri[0]); st.add_vertex(tri[2]); st.add_vertex(tri[1])
	st.generate_normals()
	return st.commit()

## extruded glyph text lying on the table, readable from the south side; centred on the node origin
static func glyph(txt: String, size: float, depth: float, col: Color, rough: float = 0.5, metal: float = 0.0) -> MeshInstance3D:
	var tm := TextMesh.new()
	tm.text = txt
	tm.font_size = 48
	tm.pixel_size = size / 48.0
	tm.depth = depth
	tm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.rotation_degrees = Vector3(-90, 0, 0)
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough; m.metallic = metal
	mi.material_override = m
	return mi

static func mat(col: Color, rough: float = 0.5, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough; m.metallic = metal
	return m

static func mesh_node(mesh: Mesh, m: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.material_override = m; mi.position = pos
	return mi

static func is_red(txt: String) -> bool:
	var t := txt.to_lower()
	return t.contains("red") or txt.contains("♥") or txt.contains("♦")

## contents of a card cell: bordered rounded body, a face panel and either printed indices (face up) or a lattice back (face down)
## `body` is the board material (shared so hover and glow keep working). Returns children to add under the cell node.
static func card(w: float, d: float, h: float, body: StandardMaterial3D, border: Color, accent: Color, txt: String, down: bool, fit: float) -> Array:
	var out: Array = []
	var r := minf(w, d) * 0.12
	out.append(mesh_node(slab(w, d, h, r, h * 0.3), mat(border, 0.45), Vector3(0, h * 0.5, 0)))
	var ins := minf(w, d) * 0.1
	var face_t := 0.0014
	out.append(mesh_node(slab(w - ins, d - ins, face_t, maxf(r - ins * 0.5, 0.001), face_t * 0.3), body, Vector3(0, h + face_t * 0.5, 0)))
	var yb := h + face_t
	if down:
		var pitch := minf(w, d) * 0.2
		out.append(mesh_node(lattice(w - ins * 2.4, d - ins * 2.4, pitch, 0.0016), mat(accent.darkened(0.35), 0.35, 0.3), Vector3(0, yb, 0)))
		# inner rule: four thin bars around the lattice
		var rm := mat(accent.darkened(0.2), 0.35, 0.3)
		var iw := w - ins * 1.8; var id := d - ins * 1.8; var t := 0.0012
		for sp in [[Vector3(iw, 0.0012, t), Vector3(0, yb, id * 0.5)], [Vector3(iw, 0.0012, t), Vector3(0, yb, -id * 0.5)], [Vector3(t, 0.0012, id), Vector3(iw * 0.5, yb, 0)], [Vector3(t, 0.0012, id), Vector3(-iw * 0.5, yb, 0)]]:
			var bm := BoxMesh.new(); bm.size = sp[0]
			out.append(mesh_node(bm, rm, sp[1]))
	elif txt != "":
		var ink := Color("#b02a2a") if is_red(txt) else Color("#1a1012")
		var lines := txt.split("\n")
		var first: String = lines[0].strip_edges()
		var csize := 0.034 * fit
		var longest := 1
		for ln in lines: longest = maxi(longest, str(ln).strip_edges().length())
		var g := glyph(txt, minf(0.05 * fit * 1.5, minf(d * 0.5, w * 0.72 / maxf(float(longest) * 0.62, 1.0))), 0.0016, ink)
		g.position = Vector3(0, yb + 0.0008, 0)
		out.append(g)
		if lines.size() == 1 and first.length() <= 2 and w >= 0.07 and d >= 0.09:
			for sgn in [1.0, -1.0]:
				var ci := glyph(first, csize, 0.0012, ink)
				ci.position = Vector3(-sgn * (w * 0.5 - ins * 1.6), yb + 0.0006, -sgn * (d * 0.5 - ins * 1.9))
				ci.rotation_degrees = Vector3(-90, 0, 0 if sgn > 0 else 180)
				out.append(ci)
	return out

## contents of an engraved tile cell: bevelled stone body, an inset well and the glyph cut into it
static func tile(w: float, d: float, h: float, body: StandardMaterial3D, txt: String, fit: float) -> Array:
	var out: Array = []
	out.append(mesh_node(slab(w, d, h, minf(w, d) * 0.1, minf(w, d) * 0.06), body, Vector3(0, h * 0.5, 0)))
	var well := slab(w * 0.74, d * 0.74, 0.0012, minf(w, d) * 0.06, 0.0004)
	out.append(mesh_node(well, mat(Color("#0e0c10"), 0.7), Vector3(0, h + 0.0004, 0)))
	var longest := 1
	for ln in txt.split("\n"): longest = maxi(longest, ln.length())
	var gs := minf(w * 0.62 / (float(longest) * 0.55), d * 0.6 / float(txt.count("\n") + 1)) * fit
	var g := glyph(txt, clampf(gs, 0.008, 0.06), 0.0022, Color("#d8b25a"), 0.3, 0.8)
	g.position = Vector3(0, h + 0.0014, 0)
	out.append(g)
	return out

## an arrow piece: bevelled block with a raised pointed head aimed along (dx, dz)
static func arrow(w: float, d: float, h: float, body: StandardMaterial3D, dx: float, dz: float) -> Array:
	var out: Array = []
	out.append(mesh_node(slab(w, d, h, minf(w, d) * 0.12, minf(w, d) * 0.08), body, Vector3(0, h * 0.5, 0)))
	var pm := PrismMesh.new()
	pm.size = Vector3(w * 0.62, d * 0.7, 0.005)
	var hd := mesh_node(pm, mat(Color("#f4efe2"), 0.35, 0.2), Vector3(0, h + 0.0025, 0))
	hd.rotation = Vector3(-PI * 0.5, atan2(-dx, -dz), 0)
	hd.rotation_order = EULER_ORDER_YXZ
	out.append(hd)
	return out

## contents of a chip: rim notches, an inner ring and the printed value on the top face
static func chip(r: float, h: float, edge: Color, face: Color, txt: String) -> Array:
	var out: Array = []
	var em := mat(edge, 0.35)
	for i in 8:
		var a := float(i) * PI * 0.25
		var bm := BoxMesh.new(); bm.size = Vector3(r * 0.34, h * 0.9, r * 0.2)
		var nd := mesh_node(bm, em, Vector3(cos(a) * r * 0.98, h * 0.5, sin(a) * r * 0.98))
		nd.rotation = Vector3(0, -a, 0)
		out.append(nd)
	var tm := TorusMesh.new(); tm.inner_radius = r * 0.68; tm.outer_radius = r * 0.74; tm.rings = 24; tm.ring_segments = 6
	out.append(mesh_node(tm, em, Vector3(0, h + 0.0004, 0)))
	if txt != "":
		var ink := Color("#f4efe2") if face.get_luminance() < 0.5 else Color("#1a1012")
		var g := glyph(txt, clampf(r * 1.1 / maxf(float(txt.length()) * 0.7, 1.0), 0.012, r * 1.1), 0.002, ink, 0.35)
		g.position = Vector3(0, h + 0.001, 0)
		out.append(g)
	return out

## the show's Piece: a gold rectangular chip (about 3:2) with one central groove, bevelled edges. Two gold halves on a dark core leave the groove.
## Lies flat with its top at +h/2; w along x, d along z. Returns a Node3D centred on its origin.
static func piece(w: float, h: float = -1.0, gold: Material = null) -> Node3D:
	var d := w * 0.66
	if h < 0.0: h = w * 0.16
	if gold == null: gold = GX.pbr("brushed", 0xd6b25e, 0.3, 1.0, 1.0, 0.3)
	var n := Node3D.new()
	var g := w * 0.11
	var hw := (w - g) * 0.5
	var core := MeshInstance3D.new()
	core.mesh = slab(w * 0.98, d * 0.98, h * 0.7, w * 0.04, h * 0.1)
	core.material_override = mat(Color("#2a2010"), 0.7, 0.2)
	core.position = Vector3(0, -h * 0.1, 0)
	n.add_child(core)
	for s in [-1.0, 1.0]:
		var half := MeshInstance3D.new()
		half.mesh = slab(hw, d, h, w * 0.04, h * 0.22)
		half.material_override = gold
		half.position = Vector3(s * (g * 0.5 + hw * 0.5), 0, 0)
		n.add_child(half)
	return n

## a prize token ("징표"): a small black cube with thin gold swirl lines on its front face (the show's five-token row). Front faces +z.
static func token(s: float) -> Node3D:
	var n := Node3D.new()
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(s, s, s)
	body.mesh = bm
	body.material_override = mat(Color("#4a3f54"), 0.35, 0.3)
	n.add_child(body)
	var gm := GX.pbr("brushed", 0xf6d98a, 0.3, 1.0, 1.0, 0.6)
	# nested frame lines plus a centre diamond: the pattern on the show tokens
	for k in 3:
		var f := s * (0.84 - 0.24 * k)
		var th := s * 0.03
		for e in 4:
			var m := MeshInstance3D.new()
			var b2 := BoxMesh.new()
			b2.size = Vector3(f, th, th) if e < 2 else Vector3(th, f, th)
			m.mesh = b2
			m.material_override = gm
			var off := f * 0.5
			m.position = [Vector3(0, off, 0), Vector3(0, -off, 0), Vector3(off, 0, 0), Vector3(-off, 0, 0)][e] + Vector3(0, 0, s * 0.5)
			n.add_child(m)
	var dm := MeshInstance3D.new()
	var b3 := BoxMesh.new(); b3.size = Vector3(s * 0.14, s * 0.14, s * 0.03)
	dm.mesh = b3
	dm.material_override = gm
	dm.rotation.z = PI / 4
	dm.position = Vector3(0, 0, s * 0.5)
	n.add_child(dm)
	return n
