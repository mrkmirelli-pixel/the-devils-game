## Season data for mixed runs: which season and slot each built game belongs to, and the Season 3 lock.
## A run keeps the show's day structure; each slot is filled from the built games of the matching slot type.
extends RefCounted
const PATH := "user://unlock.cfg"
## kind: [season, slot]. Slots: main, prison, exile, final, hidden (hidden stage and prize games are used as prison fillers)
const INFO := {
	"lowest": [2, "prison"], "breath": [2, "prison"], "fence": [2, "prison"], "morris": [1, "final"], "tigers": [2, "final"],
	"hidden5": [1, "hidden"], "knight": [2, "hidden"], "target20": [1, "main"], "squares": [2, "prison"], "colours": [2, "main"],
	"snipe": [2, "prison"], "dice": [2, "prison"], "lowcol": [2, "main"], "hunt": [1, "main"], "outbreak": [1, "main"],
	"patrol": [2, "main"], "paths": [2, "main"], "monster": [2, "main"], "arrow": [2, "main"], "garden": [1, "main"],
	"turf": [1, "main"], "hrace": [1, "main"], "line4": [1, "hidden"], "hexagon": [1, "final"], "bigsmall": [2, "final"],
	"qtruth": [2, "final"], "gem": [3, "main"], "either": [3, "main"], "market": [3, "main"], "bid": [3, "main"],
	"hword": [3, "main"], "hitstay": [3, "main"], "heavy13": [3, "prison"], "roulette": [3, "prison"], "piggy": [3, "prison"],
	"wallgo": [3, "prison"], "tower": [3, "prison"], "gradation": [3, "prison"], "scode": [3, "exile"], "pgomoku": [3, "exile"],
}

static func unlocked() -> bool:
	var cf := ConfigFile.new()
	return cf.load(PATH) == OK and bool(cf.get_value("s3", "unlocked", false))

## placeholder for a real purchase: only sets the local flag
static func set_unlocked(b: bool) -> void:
	var cf := ConfigFile.new()
	cf.set_value("s3", "unlocked", b)
	cf.save(PATH)

static func season_of(kind: String) -> int: return int(INFO.get(kind, [0, ""])[0])
static func slot_of(kind: String) -> String: return str(INFO.get(kind, [0, ""])[1])
static func is_locked(kind: String, s3: bool = unlocked()) -> bool: return season_of(kind) == 3 and not s3

## built games of one slot type, in the engine's order; Season 3 only when unlocked.
## mode 0 is Mixed. mode 1, 2 or 3 keeps the run to that season: the same slot first, then any slot of that season, and only
## when the season has fewer games than needed, the other seasons.
## Too few of that type: fall back to the other slot types of the same family, then to anything allowed.
static func pool(slot: String, eng: Array, s3: bool = unlocked(), need: int = 0, mode: int = 0) -> Array:
	if mode > 0:
		var ok := func(k): return season_of(k) == mode and (mode != 3 or s3)
		var mine: Array = eng.filter(func(k): return ok.call(k) and slot_of(k) == slot)
		if mine.size() < need:
			var near0 := {"prison": ["hidden"], "hidden": ["prison"], "exile": ["prison", "hidden"], "final": ["hidden"], "main": []}
			for s in near0.get(slot, []):
				mine.append_array(eng.filter(func(k): return ok.call(k) and slot_of(k) == s and not mine.has(k)))
		if mine.size() < need:
			mine.append_array(eng.filter(func(k): return ok.call(k) and not mine.has(k)))
		if mine.size() >= need and not mine.is_empty(): return mine
	var out: Array = eng.filter(func(k): return slot_of(k) == slot and not is_locked(k, s3))
	if out.size() < need:
		var near := {"prison": ["hidden"], "hidden": ["prison"], "exile": ["prison", "hidden"], "final": ["hidden"], "main": []}
		for s in near.get(slot, []):
			out.append_array(eng.filter(func(k): return slot_of(k) == s and not is_locked(k, s3) and not out.has(k)))
	if out.size() < need:
		out.append_array(eng.filter(func(k): return not is_locked(k, s3) and not out.has(k)))
	return out

static func mode_name(m: int) -> String: return "Mixed" if m == 0 else "Season %d" % m
