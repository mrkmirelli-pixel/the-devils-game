class_name XRng
extends RefCounted
## Seeded xorshift32. Every "random" choice in the game comes from a fixed seed, so a season replays the same way.
var s: int = 1

func _init(seed_v: int = 1) -> void:
	s = seed_v & 0xFFFFFFFF
	if s == 0:
		s = 1

func f() -> float:
	s ^= (s << 13) & 0xFFFFFFFF
	s ^= s >> 17
	s ^= (s << 5) & 0xFFFFFFFF
	return float(s) / 4294967296.0

func pick_i(n: int) -> int:
	return mini(n - 1, int(floor(f() * n)))

static func shuffle(a: Array, r: XRng) -> Array:
	for i in range(a.size() - 1, 0, -1):
		var j := int(floor(r.f() * (i + 1)))
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a
