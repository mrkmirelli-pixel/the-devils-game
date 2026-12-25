extends Node
## Voices. Every bot and the host speak with their own human-sounding voice: all lines are pre-generated offline with
## Piper neural TTS (see CREDITS.md) into res://assets/voice/<speaker>/<md5>.mp3, with a loudness envelope at 30 fps
## in voices.json that drives the jaw, lips and head of whoever is talking. Bots speak from their seat (3D audio) one
## at a time; the host speaks through the screens and takes priority. Subtitles are small and optional.
signal subtitle(who: String, text: String, dur: float)
const DIR := "res://assets/voice/"
var man: Dictionary = {}
var world
var q: Array = []            # waiting bot lines: {who, text, at}
var cur = null               # playing bot line: {who, text, dur, env}
var host_cur = null          # playing host line
var p2: AudioStreamPlayer
var p3: AudioStreamPlayer3D
var gap := 0.0
var enabled := true
var subs := true
var missing := 0

func _ready() -> void:
	var f := FileAccess.open(DIR + "voices.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			man = d
	p2 = AudioStreamPlayer.new()
	p2.volume_db = 5.0
	add_child(p2)
	p3 = AudioStreamPlayer3D.new()
	p3.unit_size = 5.0
	p3.max_db = 4.0
	p3.volume_db = 0.0
	p3.attenuation_filter_cutoff_hz = 12000.0
	add_child(p3)
	G.spoke.connect(say)
	G.host_line.connect(_host_line)
	G.set_meta("voice", self)
	G.voice_dur = func(who: String, text: String) -> float: return dur(who, text)

func key(text: String) -> String:
	return text.md5_text().substr(0, 12)

func entry(who: String, text: String):
	if who == "House": who = "host"
	var m = man.get(who)
	if m == null:
		return null
	return m.get(key(text))

func dur(who: String, text: String) -> float:
	var e = entry(who, text)
	return float(e[0]) if e != null and enabled else -1.0

func _stream(who: String, text: String) -> AudioStream:
	var p := DIR + who + "/" + key(text) + ".mp3"
	if ResourceLoader.exists(p):
		return load(p)
	return null

## A bot says a line: queued so nobody talks over anybody.
func say(who: String, text: String, force: bool = false) -> void:
	if who == "House" or (who == "Mark" and not force) or text == "":
		return
	if G.AUTO and not (world and world.shooting):
		return
	# a newer line from the same person replaces an older one still waiting
	q = q.filter(func(x): return x.who != who)
	var now := Time.get_ticks_msec()
	# a line built from shared clips: the speaker's own opener, then the line itself, played back to back
	if entry(who, text) == null and not text.begins_with("("):
		var i := text.find(". ")
		while i > 0:
			var h := text.substr(0, i + 1)
			var tl := text.substr(i + 2)
			if entry(who, h) != null and entry(who, tl) != null:
				q.append({"who": who, "text": h, "at": now, "chain": true})
				q.append({"who": who, "text": tl, "at": now, "chain": true})
				return
			i = text.find(". ", i + 1)
	q.append({"who": who, "text": text, "at": now})

func _host_line(text: String) -> void:
	p2.stop()
	host_cur = null
	if text == "" or not enabled:
		return
	var e = entry("host", text)
	var st := _stream("host", text) if e != null else null
	if st == null:
		missing += 1
		return
	p2.stream = st
	p2.play()
	host_cur = {"who": "host", "text": text, "dur": float(e[0]), "env": Marshalls.base64_to_raw(e[1])}
	# the host has the floor: a bot mid-sentence stops
	if cur != null:
		p3.stop()
		cur = null

func speaking(who: String) -> bool:
	return cur != null and cur.who == who

func busy() -> bool:
	return cur != null or not q.is_empty()

## Loudness 0..1 of whoever is talking right now (for jaw and lips).
func level(who: String) -> float:
	var c = host_cur if who == "host" else (cur if cur != null and cur.who == who else null)
	if c == null:
		return 0.0
	var pl: Node = p2 if who == "host" else p3
	if not pl.playing:
		return 0.0
	var tpos: float = pl.get_playback_position()
	var env: PackedByteArray = c.env
	var i := int(tpos * 30.0)
	if i < 0 or i >= env.size():
		return 0.0
	var a := env[i] / 255.0
	var b := env[mini(i + 1, env.size() - 1)] / 255.0
	return lerpf(a, b, fmod(tpos * 30.0, 1.0))

## Mouth shape [open, wide] of the syllable being said right now, from the line's own letters spread over its length
func mouth(who: String) -> Array:
	var c = host_cur if who == "host" else (cur if cur != null and cur.who == who else null)
	if c == null:
		return []
	var pl: Node = p2 if who == "host" else p3
	if not pl.playing:
		return []
	var txt: String = String(c.text)
	if txt.length() == 0:
		return []
	var i := clampi(int(pl.get_playback_position() / maxf(0.1, float(c.dur)) * txt.length()), 0, txt.length() - 1)
	return Person.viseme_of(txt[i].to_lower())

func stop_all() -> void:
	q.clear()
	p3.stop()
	cur = null

func _process(delta: float) -> void:
	if host_cur != null and not p2.playing:
		host_cur = null
	if cur != null and not p3.playing:
		cur = null
		gap = 0.22
	if cur != null and world and world.AV.has(cur.who):
		p3.global_position = world.AV[cur.who].rig.head.global_position
	gap = maxf(0.0, gap - delta)
	if cur == null and host_cur == null and gap <= 0.0 and not q.is_empty():
		var now := Time.get_ticks_msec()
		q = q.filter(func(x): return now - x.at < 9000)
		if q.is_empty():
			return
		var n: Dictionary = q.pop_front()
		_play_bot(n.who, n.text)

func _play_bot(who: String, text: String) -> void:
	if text.begins_with("("):
		# a silent beat: no words, just what they do
		subtitle.emit(who, text, 2.4)
		if world:
			world.speaker = who
			world.speaker_t = 1.5
		gap = 1.0
		return
	var e = entry(who, text)
	var d := 1.2 + text.length() * 0.05
	var st: AudioStream = null
	if e != null and enabled:
		st = _stream(who, text)
		d = float(e[0])
	if st == null:
		missing += 1
	if subs or st == null:
		subtitle.emit(who, text, d + 0.6)
	if world:
		world.speaker = who
		world.speaker_t = d + 0.3
		if world.AV.has(who):
			world.AV[who].rig.say(d)
			p3.global_position = world.AV[who].rig.head.global_position
	if st == null:
		gap = d * 0.6
		return
	p3.stream = st
	p3.play()
	cur = {"who": who, "text": text, "dur": d, "env": Marshalls.base64_to_raw(e[1])}
