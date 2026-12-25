extends Node
## Recorded one-shots (Kenney CC0 packs: casino, RPG, impact, interface) for cards, chips, coins, doors, footsteps
## and stings, a CC0 music bed per room (OpenGameArt), and the v2 synthesized room tones underneath.
## Older note: procedurally synthesized sound. One-shot effects (wood clicks, crates, coins, a door creak and
## thud, the host's sting) go through a small room reverb; each room has its own quiet ambience loop, generated the
## first time you enter it and crossfaded as you move between rooms.

const RATE := 22050
const ARATE := 16000
var streams := {}
var amb := {}
var players: Array = []
var amb_a: AudioStreamPlayer
var amb_b: AudioStreamPlayer
var amb_cur := ""
var muted := false
var last_host := -100.0
var clock := 0.0
var _seed := 12345
const A := "res://assets/audio/"
const FILES := {
	"click": ["click_001", "click_003"], "card": ["card-place-1", "card-place-2", "card-place-3"], "card_slide": ["card-slide-1", "card-slide-2"],
	"shuffle": ["card-shuffle"], "chip": ["chip-lay-1", "chip-lay-2", "chip-lay-3"], "chips": ["chips-stack-1", "chips-stack-2", "chips-handle-1"],
	"coin": ["handleCoins", "handleCoins2"], "door": ["doorOpen_1", "doorOpen_2"], "door_close": ["doorClose_1", "doorClose_2"],
	"step_wood": ["footstep_wood_000", "footstep_wood_001", "footstep_wood_002", "footstep_wood_003", "footstep_wood_004"],
	"step_carpet": ["footstep_carpet_000", "footstep_carpet_001", "footstep_carpet_002"], "step_stone": ["footstep_concrete_000", "footstep_concrete_001", "footstep_concrete_002"],
	"stone": ["dice-grab-1", "chips-collide-1"], "crate": ["impactPlank_medium_000", "dropLeather"], "latch": ["metalLatch", "metalClick"],
	"page": ["bookFlip1", "bookOpen"], "good": ["confirmation_002"], "bad": ["error_004"], "phase": ["bong_001"],
	"sting_elim": ["impactBell_heavy_001"], "sting_win": ["impactBell_heavy_000"], "reveal": ["impactMetal_heavy_000"], "betray": ["impactMetal_heavy_002"],
	"stamp": ["impactPunch_heavy_000"], "tick": ["tick_001"], "cloth": ["cloth1"], "creak": ["creak1"],
}
const VOL := {"step_wood": -17.0, "step_carpet": -17.0, "step_stone": -16.0, "click": -12.0, "card": -6.0, "card_slide": -7.0, "chip": -7.0, "chips": -8.0,
	"coin": -8.0, "door": -5.0, "door_close": -6.0, "sting_elim": -3.0, "sting_win": -4.0, "reveal": -6.0, "betray": -4.0, "stamp": -5.0, "tick": -14.0, "cloth": -14.0, "creak": -10.0}
const MUSIC := {"hall": "res://assets/music/tensefutureloop.ogg", "cage": "res://assets/music/panic.ogg", "exile": "res://assets/music/suspense_0.ogg",
	"choice": "res://assets/music/suspense_0.ogg", "vault": "res://assets/music/suspense_0.ogg"}
var samples := {}
var sample_i := {}
var mus_a: AudioStreamPlayer
var mus_b: AudioStreamPlayer
var mus_cur := ""

func _ready() -> void:
	add_to_group("sfx")
	_buses()
	for k in ["click", "crate", "coin", "stone", "page", "phase", "good", "bad", "elim", "door", "sting"]:
		streams[k] = _make(k)
	for k in FILES:
		var arr: Array = []
		for f in FILES[k]:
			var path: String = A + f + ".ogg"
			if ResourceLoader.exists(path):
				arr.append(load(path))
		if arr.size():
			samples[k] = arr
	mus_a = AudioStreamPlayer.new(); mus_a.bus = "Music"; add_child(mus_a)
	mus_b = AudioStreamPlayer.new(); mus_b.bus = "Music"; add_child(mus_b)
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8
		p.bus = "Room"
		add_child(p)
		players.append(p)
	amb_a = AudioStreamPlayer.new(); amb_a.bus = "Amb"; add_child(amb_a)
	amb_b = AudioStreamPlayer.new(); amb_b.bus = "Amb"; add_child(amb_b)
	G.sfx.connect(play)
	G.host_line.connect(_on_host)

var mus_lp: AudioEffectLowPassFilter
var mus_db := -17.0
## Adaptive mix: the music bed opens up and gets louder as the stakes rise (a running clock, the cage), and ducks under
## any voice so speech always sits on top.
func _process(d: float) -> void:
	clock += d
	if G.S.is_empty() or mus_lp == null:
		return
	var st: String = G.S.get("stage", "")
	var ten := 0.2
	if st in ["sundown", "final"]: ten = 1.0
	elif st in ["lie", "exchange", "courier", "gavel", "inside", "tally", "ledger", "recall", "pairs"]:
		ten = 0.5
		if G.timer_key != "" and G.TL < 15: ten = 0.85
	elif st == "night": ten = 0.05
	var wn = get_parent().get("world") if get_parent() else null
	var vn = wn.voice if wn != null else null
	var speaking: bool = G.host_cur != "" or (vn != null and (vn.cur != null or vn.host_cur != null))
	var want := -13.0 + ten * 6.0 - (11.0 if speaking else 0.0)
	mus_db = lerpf(mus_db, want, 1.0 - pow(0.25, d))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), mus_db)
	mus_lp.cutoff_hz = lerpf(mus_lp.cutoff_hz, 3000.0 + ten * 9000.0, 1.0 - pow(0.3, d))

func _buses() -> void:
	if AudioServer.get_bus_index("Room") < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Room")
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.45
		rv.damping = 0.6
		rv.wet = 0.16
		rv.dry = 0.9
		rv.spread = 0.8
		AudioServer.add_bus_effect(i, rv)
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		var m := AudioServer.bus_count - 1
		AudioServer.set_bus_name(m, "Music")
		AudioServer.set_bus_volume_db(m, -17.0)
		mus_lp = AudioEffectLowPassFilter.new()
		mus_lp.cutoff_hz = 4000
		AudioServer.add_bus_effect(m, mus_lp)
	if AudioServer.get_bus_index("Amb") < 0:
		AudioServer.add_bus()
		var j := AudioServer.bus_count - 1
		AudioServer.set_bus_name(j, "Amb")
		AudioServer.set_bus_volume_db(j, -16.0)
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 2400
		AudioServer.add_bus_effect(j, lp)
	# the buses normally come from res://default_bus_layout.tres (adding buses at runtime breaks web audio): pick up the music filter
	if mus_lp == null:
		var mi := AudioServer.get_bus_index("Music")
		if mi >= 0 and AudioServer.get_bus_effect_count(mi) > 0:
			mus_lp = AudioServer.get_bus_effect(mi, 0) as AudioEffectLowPassFilter

func set_muted(m: bool) -> void:
	muted = m
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Amb"), m)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Room"), m)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), m)

## Browsers keep audio locked until the first click or key: wake it up then and make sure the music bed is playing.
var _unlocked := false
func _input(e: InputEvent) -> void:
	if _unlocked or not (e is InputEventMouseButton or e is InputEventKey or e is InputEventScreenTouch):
		return
	if not e.is_pressed():
		return
	_unlocked = true
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
	if mus_cur != "" and not mus_a.playing and not mus_b.playing:
		var k := mus_cur
		mus_cur = ""
		var want: String = ""
		for n in MUSIC:
			if MUSIC[n] == k: want = n; break
		if want != "": _music(want)
	play("click")

func _rnd() -> float:
	# a tiny LCG for noise samples (sound texture only, never game outcomes)
	_seed = (_seed * 1103515245 + 12345) & 0x7fffffff
	return float(_seed) / 0x7fffffff * 2.0 - 1.0

func _wav(buf: PackedFloat32Array, rate: int, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	var peak := 0.001
	for v in buf: peak = maxf(peak, absf(v))
	var g := minf(1.0, 0.9 / peak)
	for i in buf.size():
		var v := int(clampf(buf[i] * g, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = buf.size()
	return s

func _make(kind: String) -> AudioStreamWAV:
	var dur: float = {"click": 0.07, "crate": 0.16, "coin": 0.5, "stone": 0.12, "page": 0.16, "phase": 0.45, "good": 0.6, "bad": 0.6, "elim": 1.2, "door": 1.4, "sting": 2.2}[kind]
	var n := int(RATE * dur)
	var b := PackedFloat32Array()
	b.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		match kind:
			"click":
				v = _rnd() * exp(-t / 0.002) * 0.6 + sin(TAU * 1850 * t) * exp(-t / 0.018) * 0.5 + sin(TAU * 3120 * t) * exp(-t / 0.01) * 0.3
			"crate":
				lp += (_rnd() - lp) * 0.25
				v = lp * exp(-t / 0.01) * 0.8 + sin(TAU * 420 * t) * exp(-t / 0.05) * 0.6 + sin(TAU * 910 * t) * exp(-t / 0.03) * 0.35 + sin(TAU * 140 * t) * exp(-t / 0.04) * 0.4
			"coin":
				for pr in [[2093.0, 0.5, 0.18], [3150.0, 0.35, 0.12], [4720.0, 0.25, 0.08], [6250.0, 0.15, 0.05], [2217.0, 0.2, 0.25]]:
					v += sin(TAU * pr[0] * t) * pr[1] * exp(-t / pr[2])
				v += _rnd() * exp(-t / 0.002) * 0.3
			"stone":
				lp += (_rnd() - lp) * 0.3
				v = lp * exp(-t / 0.006) * 0.6 + sin(TAU * 760 * t) * exp(-t / 0.025) * 0.5 + sin(TAU * 95 * t) * exp(-t / 0.05) * 0.5
			"page":
				lp += (_rnd() - lp) * 0.08
				v = (_rnd() - lp) * sin(PI * t / dur) * 0.4
			"phase":
				for pr in [[392.0, 0.0], [523.25, 0.12]]:
					var tt: float = t - pr[1]
					if tt > 0: v += _bell(pr[0], tt, 0.25) * 0.5
			"good":
				for pr in [[523.25, 0.0], [659.25, 0.09], [783.99, 0.18]]:
					var tt2: float = t - pr[1]
					if tt2 > 0: v += _bell(pr[0], tt2, 0.3) * 0.45
			"bad":
				for pr in [[311.13, 0.0], [233.08, 0.16]]:
					var tt3: float = t - pr[1]
					if tt3 > 0: v += _brass(pr[0], tt3, 0.35) * 0.4
			"elim":
				v = _brass(98.0, t, 0.8) * 0.5 + _brass(146.8, t, 0.7) * 0.3 + sin(TAU * (60.0 - t * 20.0) * t) * exp(-t / 0.4) * 0.5
			"door":
				# a creak (a rough, wavering tone) then a heavy thud
				if t < 0.9:
					var f := 210.0 + sin(t * 9.0) * 40.0 + sin(t * 31.0) * 12.0
					var ph := fmod(t * f, 1.0)
					var saw := (ph * 2.0 - 1.0) * (0.6 + 0.4 * _rnd() * 0.3)
					lp += (saw - lp) * 0.2
					v = lp * sin(PI * t / 0.9) * 0.35 * (0.6 + 0.4 * absf(sin(t * 47.0)))
				var td := t - 0.95
				if td > 0:
					v += sin(TAU * (55.0 - td * 25.0) * td) * exp(-td / 0.18) * 0.9 + _rnd() * exp(-td / 0.03) * 0.4
			"sting":
				# the host: a low minor stab with a timpani hit, swelling then fading into the room
				var env := minf(1.0, t / 0.02) * exp(-t / 0.9)
				for f2 in [110.0, 130.81, 164.81, 220.0, 261.63]:
					v += _saw(f2, t, 8) * 0.16
				v *= env
				v += sin(TAU * (65.0 - t * 18.0) * t) * exp(-t / 0.35) * 0.7
				v += _rnd() * exp(-t / 0.015) * 0.3
		b[i] = v * minf(1.0, (dur - t) / 0.02)
	return _wav(b, RATE)

func _bell(f: float, t: float, d: float) -> float:
	return (sin(TAU * f * t) * 0.6 + sin(TAU * f * 2.01 * t) * 0.25 * exp(-t / (d * 0.5)) + sin(TAU * f * 3.0 * t) * 0.12 * exp(-t / (d * 0.3))) * exp(-t / d) * minf(1.0, t / 0.004)

func _saw(f: float, t: float, nh: int) -> float:
	var v := 0.0
	for h in range(1, nh + 1):
		v += sin(TAU * f * h * t) / h
	return v

func _brass(f: float, t: float, d: float) -> float:
	return _saw(f, t, 6) * minf(1.0, t / 0.03) * exp(-t / d) * 0.6

# ---------------------------------------------------------------- ambience
func _amb(kind: String) -> AudioStreamWAV:
	if amb.has(kind):
		return amb[kind]
	var dur := 4.0
	var n := int(ARATE * dur)
	var fade := int(ARATE * 0.5)
	var b := PackedFloat32Array()
	b.resize(n + fade)
	var lp := 0.0
	var lp2 := 0.0
	for i in n + fade:
		var t := float(i) / ARATE
		var w := _rnd()
		lp += (w - lp) * 0.02
		lp2 += (lp - lp2) * 0.05
		var v := 0.0
		match kind:
			"living":
				v = lp * 1.4 + sin(TAU * 50.0 * t) * 0.02
				var tk := fmod(t, 1.0)
				if tk < 0.012: v += _rnd() * (1.0 - tk / 0.012) * 0.12 + sin(TAU * 2400.0 * tk) * exp(-tk / 0.004) * 0.1
			"hall":
				v = lp2 * 2.0 + (sin(TAU * 55.0 * t) + sin(TAU * 55.5 * t)) * 0.08 + sin(TAU * 82.5 * t) * 0.05 * (0.6 + 0.4 * sin(TAU * 0.25 * t))
			"cage":
				var hb := fmod(t, 1.0)
				v = lp2 * 1.6 + sin(TAU * 73.4 * t) * 0.06
				if hb < 0.12: v += sin(TAU * 48.0 * hb) * exp(-hb / 0.04) * 0.5
				elif hb > 0.25 and hb < 0.37: v += sin(TAU * 44.0 * (hb - 0.25)) * exp(-(hb - 0.25) / 0.04) * 0.35
			"exile":
				v = (w - lp) * 0.05 + (sin(TAU * 220.0 * t) * 0.03 + sin(TAU * 330.0 * t) * 0.02) * (0.5 + 0.5 * sin(TAU * 0.5 * t))
			"choice":
				v = lp2 * 1.4 + (sin(TAU * 110.0 * t) + sin(TAU * 116.5 * t)) * 0.03
			"vault":
				v = lp * 0.8 + (sin(TAU * 120.0 * t) * 0.05 + sin(TAU * 240.0 * t) * 0.02 + sin(TAU * 361.0 * t) * 0.01)
			"night":
				# the house asleep: a soft low hush and an old floorboard settling now and then
				v = lp2 * 1.1
				var ck := fmod(t, 2.7)
				if ck < 0.05: v += sin(TAU * 180.0 * ck * (1.0 + ck * 6.0)) * exp(-ck / 0.02) * 0.06
			"booth":
				# a small padded room: close, dry, a faint camera hum
				v = lp2 * 0.6 + sin(TAU * 60.0 * t) * 0.012 + sin(TAU * 120.0 * t) * 0.006
			_:
				v = lp
		b[i] = v
	# fold the tail over the head so the loop has no seam
	for i in fade:
		var k := float(i) / fade
		b[i] = b[i] * k + b[n + i] * (1.0 - k)
	b.resize(n)
	var s := _wav(b, ARATE, true)
	amb[kind] = s
	return s

func set_room(title: String) -> void:
	if G.AUTO:
		return
	var k: String = {"The Living Room": "living", "Upstairs": "living", "The Main Hall": "hall", "The Cage": "cage", "The Final": "cage",
		"The Exile Area": "exile", "The Choice Room": "choice", "The Vault": "vault", "The Confessional": "booth"}.get(title, "")
	if k == "living" and G.S.get("stage", "") == "night": k = "night"
	if k == "":
		return
	_music(k)
	if k == amb_cur:
		return
	amb_cur = k
	var s := _amb(k)
	var old := amb_a if amb_a.playing else amb_b
	var nw := amb_b if old == amb_a else amb_a
	nw.stream = s
	nw.volume_db = -40
	nw.play()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(nw, "volume_db", 0.0, 1.5)
	if old.playing:
		tw.tween_property(old, "volume_db", -40.0, 1.5)
		tw.chain().tween_callback(old.stop)

func _on_host(text: String) -> void:
	if text == "" or G.AUTO:
		return
	if clock - last_host > 8.0:
		play("sting")
	last_host = clock

func _music(k: String) -> void:
	var path: String = MUSIC.get(k, "")
	if path == mus_cur:
		return
	mus_cur = path
	var old := mus_a if mus_a.playing else mus_b
	var nw := mus_b if old == mus_a else mus_a
	if path == "" and not old.playing:
		return
	var tw := create_tween()
	tw.set_parallel(true)
	if path != "":
		var st: AudioStream = load(path)
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		nw.stream = st
		nw.volume_db = -40
		nw.play()
		tw.tween_property(nw, "volume_db", 0.0, 2.0)
	if old.playing:
		tw.tween_property(old, "volume_db", -40.0, 2.0)
		tw.chain().tween_callback(old.stop)

func play(kind: String) -> void:
	if muted or G.AUTO:
		return
	if samples.has(kind):
		var arr: Array = samples[kind]
		var i: int = sample_i.get(kind, 0)
		sample_i[kind] = i + 1
		for p in players:
			if not p.playing:
				p.stream = arr[i % arr.size()]
				p.volume_db = VOL.get(kind, -8.0)
				p.pitch_scale = 1.0 + (float((i * 7) % 5) - 2.0) * 0.02
				p.play()
				break
		if not streams.has(kind) or kind in ["click", "coin", "door", "stone", "crate", "page", "good", "bad", "phase"]:
			return
	if not streams.has(kind):
		return
	for p in players:
		if not p.playing:
			p.stream = streams[kind]
			p.volume_db = {"sting": -6.0, "door": -4.0, "coin": -10.0, "click": -9.0}.get(kind, -8.0)
			p.pitch_scale = 1.0
			p.play()
			return
