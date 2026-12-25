extends RefCounted
## The player's own look: every choice of the character editor as plain data (strings, numbers, hex colours), so it saves to
## user:// as JSON and travels in the online lobby. `clean` makes any dictionary safe (unknown keys dropped, values clamped
## or reset), `to_opts` turns it into the options Person.build takes. Bots never read this file.

const PATH := "user://look_v1.json"

## skin: [texture index (0 light, 1 dark), tint]
const TONES := [[0, Color(1.0, 0.97, 0.94)], [0, Color(1.0, 0.92, 0.85)], [0, Color(0.97, 0.86, 0.72)], [0, Color(0.86, 0.70, 0.55)],
	[1, Color(1.0, 0.95, 0.9)], [1, Color(0.82, 0.72, 0.66)]]
const HAIRS := ["P_sweep", "P_slick", "P_curly", "P_quiff", "P_bob", "P_pony", "P_afro", "P_wave",
	"Hair_Buzzed", "Hair_BuzzedFemale", "Hair_SimpleParted", "Hair_Long", "Hair_Buns", "none"]
const HAIR_NAMES := ["Sweep", "Slick", "Curly", "Quiff", "Bob", "Ponytail", "Afro", "Wave",
	"Buzzed", "Buzzed short", "Parted", "Long", "Buns", "Bald"]
const BEARDS := ["none", "stubble", "goatee", "full"]
const TOPS := ["shirt", "tee", "vneck", "vtee"]
const TOP_NAMES := ["Shirt", "T-shirt", "V-neck shirt", "V-neck tee"]
const GLASSES := ["none", "round", "square"]
const METALS := ["none", "gold", "silver"]
const METAL_COL := {"gold": Color("#d6b25e"), "silver": Color("#c9ccd2")}
const HATS := ["none", "cap", "beanie", "brim"]
const HAT_NAMES := ["None", "Cap", "Beanie", "Brimmed hat"]
const BOTTOMS := ["trousers", "skirt"]
const SHOES := ["shoe", "boot"]
const BROWS := ["Soft", "Natural", "Arched", "Bold"]            # brow arch and thickness presets
const BROW_SET := [[0.5, 0.8], [1.0, 1.0], [1.8, 0.9], [1.2, 1.3]]
## palettes (hex)
const HAIR_COLS := ["#0d0b0b", "#2a1c14", "#4a3020", "#6b4a2c", "#8a5a32", "#b08a54", "#d8c08a", "#8a8d92", "#d9d9d6", "#7a2a22", "#3a0f14", "#2f3a66"]
const EYE_COLS := ["#3a2414", "#5a3a1c", "#6b8fb0", "#3f6b9c", "#4f7a5a", "#7a7a52", "#6b6f78", "#2a2a30"]
const SHIRT_COLS := ["#e8e4dc", "#d9dde4", "#1a1a1d", "#9c2733", "#2c3e66", "#d6a23a", "#4f7a5a", "#7b5a8a", "#c9a98a", "#5b6068", "#e8b4b8", "#3f6b9c"]
const JACKET_COLS := ["#1b2233", "#3b3f46", "#5a1f24", "#2f4a3c", "#463626", "#161214", "#5b6068", "#3a2f5a"]
const PANTS_COLS := ["#20232b", "#2b2d31", "#141416", "#2a2622", "#2c3340", "#3a3128", "#4a4f58", "#5a1f24"]
const SHOE_COLS := ["#15100c", "#2a1a10", "#0e0b0b", "#e8e4dc", "#5a1f24", "#2c3340"]
const TIE_COLS := ["#273a5c", "#7a2a22", "#1a1a1d", "#2f4a3c", "#d6b25e", "#5a1f24"]
## face sliders: key -> [min, max, label]
const FACE := {
	"hsz": [0.92, 1.1, "Head size"], "sw": [0.92, 1.1, "Head width"], "jw": [0.8, 1.2, "Jaw"], "ch": [-0.006, 0.012, "Chin"],
	"nz": [0.75, 1.3, "Nose"], "nw": [0.8, 1.25, "Nose width"], "ck": [0.6, 1.5, "Cheeks"], "lp": [0.8, 1.35, "Lips"],
	"er": [0.8, 1.25, "Ears"], "br": [0.6, 1.4, "Brow ridge"]}
const FACE_ORDER := ["hsz", "sw", "jw", "ch", "nz", "nw", "ck", "lp", "er", "br"]
const KEYS := ["g", "tone", "hair", "hc", "beard", "eye", "brow", "top", "sh", "tie", "jk", "p", "sc", "gl", "ear", "neck", "hat", "hatc", "bt", "shoe"]

## seat index -> look, set by the online lobby when a match starts; empty offline
static var seat_looks := {}
static var _mine := {}

static func default_look() -> Dictionary:
	return {"g": "m", "tone": 1, "hair": "P_sweep", "hc": "#4a3020", "beard": "none", "eye": "#6b8fb0", "brow": 1, "top": "shirt",
		"sh": "#e8e4dc", "tie": "none", "jk": "#1b2233", "p": "#20232b", "sc": "#15100c", "gl": "none", "ear": "none", "neck": "none", "hat": "none", "hatc": "#3b3f46", "bt": "trousers", "shoe": "shoe",
		"face": {"hsz": 1.0, "sw": 1.0, "jw": 1.0, "ch": 0.002, "nz": 1.0, "nw": 1.0, "ck": 1.0, "lp": 1.0, "er": 1.0, "br": 1.0}}

static func _hex(v, fallback: String) -> String:
	var s := str(v)
	if s.length() == 7 and s.begins_with("#") and s.substr(1).is_valid_hex_number(false):
		return s.to_lower()
	return fallback

static func _pick(v, list: Array, fallback):
	return v if list.has(v) else fallback

static func _num(v, lo: float, hi: float, fallback: float) -> float:
	if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
		return fallback
	var f := float(v)
	return clampf(f, lo, hi) if is_finite(f) else fallback

## a safe, complete look from any dictionary (a file, or another player over the network)
static func clean(d) -> Dictionary:
	var o := default_look()
	if typeof(d) != TYPE_DICTIONARY:
		return o
	o.g = _pick(d.get("g"), ["m", "f"], o.g)
	o.tone = int(_num(d.get("tone"), 0, TONES.size() - 1, o.tone))
	o.hair = _pick(d.get("hair"), HAIRS, o.hair)
	o.beard = _pick(d.get("beard"), BEARDS, o.beard)
	o.brow = int(_num(d.get("brow"), 0, BROWS.size() - 1, o.brow))
	o.top = _pick(d.get("top"), TOPS, o.top)
	o.gl = _pick(d.get("gl"), GLASSES, o.gl)
	o.ear = _pick(d.get("ear"), METALS, o.ear)
	o.neck = _pick(d.get("neck"), METALS, o.neck)
	o.hat = _pick(d.get("hat"), HATS, o.hat)
	o.bt = _pick(d.get("bt"), BOTTOMS, o.bt)
	o.shoe = _pick(d.get("shoe"), SHOES, o.shoe)
	for k in ["hc", "eye", "sh", "p", "sc", "hatc"]:
		o[k] = _hex(d.get(k), o[k])
	for k in ["tie", "jk"]:
		o[k] = "none" if str(d.get(k, o[k])) == "none" else _hex(d.get(k), o[k] if o[k] != "none" else "#1b2233")
	var fd = d.get("face", {})
	if typeof(fd) != TYPE_DICTIONARY:
		fd = {}
	for k in FACE_ORDER:
		o.face[k] = _num(fd.get(k), FACE[k][0], FACE[k][1], o.face[k])
	return o

## options for Person.build (null or "" switch an accessory off, so nothing of the base look leaks in)
static func to_opts(d: Dictionary) -> Dictionary:
	var L := clean(d)
	var tn: Array = TONES[L.tone]
	var hair: String = L.hair
	var fc: Dictionary = L.face
	var face := {}
	for k in FACE_ORDER:
		if k != "hsz":
			face[k] = fc[k]
	var bs: String = L.beard
	var o := {"g": L.g, "s": tn[0], "t": tn[1], "h": "" if hair == "none" else hair, "hc": Color(L.hc), "b": bs != "none",
		"bs": "full" if bs == "none" else bs, "sh": Color(L.sh), "jk": null if L.jk == "none" else Color(L.jk), "p": Color(L.p), "sc": Color(L.sc),
		"ti": null if (L.tie == "none" or L.top != "shirt") else Color(L.tie), "ls": L.top == "shirt" or L.top == "vneck",
		"v": L.top == "vneck" or L.top == "vtee", "eye": Color(L.eye), "face": face, "hsz": fc.hsz, "bl": 0.3, "hgt": 1.0,
		"gl": "" if L.gl == "none" else L.gl, "ear": null if L.ear == "none" else METAL_COL[L.ear], "neck": null if L.neck == "none" else METAL_COL[L.neck],
		"bow": null, "pin": null, "hat": "" if L.hat == "none" else L.hat, "hatc": Color(L.hatc), "skirt": L.bt == "skirt", "boot": L.shoe == "boot"}
	var bset: Array = BROW_SET[L.brow]
	face["ba"] = bset[0]
	face["br"] = clampf(fc.br * bset[1], 0.5, 1.5)
	return o

## a random look drawn only from the editor lists and slider ranges
static func randomise(rng: RandomNumberGenerator) -> Dictionary:
	var o := default_look()
	var female := rng.randi() % 2 == 0
	o.g = "f" if female else "m"
	o.tone = rng.randi() % TONES.size()
	o.hair = HAIRS[rng.randi() % (HAIRS.size() - 1)]
	o.hc = HAIR_COLS[rng.randi() % HAIR_COLS.size()]
	o.beard = "none" if female else BEARDS[rng.randi() % BEARDS.size()]
	o.eye = EYE_COLS[rng.randi() % EYE_COLS.size()]
	o.brow = rng.randi() % BROWS.size()
	o.top = TOPS[rng.randi() % TOPS.size()]
	o.sh = SHIRT_COLS[rng.randi() % SHIRT_COLS.size()]
	o.tie = "none" if rng.randi() % 3 != 0 else TIE_COLS[rng.randi() % TIE_COLS.size()]
	o.jk = "none" if rng.randi() % 2 == 0 else JACKET_COLS[rng.randi() % JACKET_COLS.size()]
	o.p = PANTS_COLS[rng.randi() % PANTS_COLS.size()]
	o.sc = SHOE_COLS[rng.randi() % SHOE_COLS.size()]
	o.gl = GLASSES[rng.randi() % 3] if rng.randi() % 3 == 0 else "none"
	o.ear = METALS[rng.randi() % 3] if rng.randi() % 3 == 0 else "none"
	o.neck = METALS[rng.randi() % 3] if rng.randi() % 3 == 0 else "none"
	o.hat = HATS[1 + rng.randi() % 3] if rng.randi() % 4 == 0 else "none"
	o.hatc = JACKET_COLS[rng.randi() % JACKET_COLS.size()]
	o.bt = "skirt" if female and rng.randi() % 3 == 0 else "trousers"
	o.shoe = SHOES[rng.randi() % 2]
	for k in FACE_ORDER:
		var r: Array = FACE[k]
		o.face[k] = lerpf(r[0], r[1], 0.15 + rng.randf() * 0.7)
	return clean(o)

static func mine() -> Dictionary:
	if _mine.is_empty():
		_mine = load_file()
	return _mine

static func set_mine(d: Dictionary) -> void:
	_mine = clean(d)
	save_file(_mine)

static func load_file() -> Dictionary:
	if FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var j = JSON.parse_string(f.get_as_text())
			return clean(j)
	return default_look()

static func save_file(d: Dictionary) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))

## true once the player has saved a look of their own; until then the human keeps the stock look
static func has_saved() -> bool:
	return FileAccess.file_exists(PATH)

## options for the avatar of a seat, or {} when the seat keeps its own stock look (every bot)
static func opts_for(seat: int, human: bool) -> Dictionary:
	if seat_looks.has(seat):
		return to_opts(seat_looks[seat])
	if human and has_saved():
		return to_opts(mine())
	return {}

## online: take the looks of the human seats from the lobby roster (peer id -> {look}) in seat order
static func set_seats(roster: Dictionary) -> void:
	seat_looks = {}
	var seat := 0
	for k in roster:
		var lk = roster[k].get("look", {})
		if typeof(lk) == TYPE_DICTIONARY and not lk.is_empty():
			seat_looks[seat] = clean(lk)
		seat += 1
