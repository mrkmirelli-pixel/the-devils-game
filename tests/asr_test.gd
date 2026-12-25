extends Node
## Headless check of the voice path: Piper WAVs (22 kHz) go through the same resampler, WAV writer, helper and
## intent matcher the microphone uses. Prints each transcript and intent, then word error rate and intent accuracy.
##   godot --headless --path . -- --asr-test --dir=/path/with/wavs (phr.tsv beside them: intent<TAB>phrase)
var asr
var dir := ""
var rows: Array = []
var files: Array = []
var k := 0
var res: Array = []
var started := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="): dir = a.substr(6)
	for l in FileAccess.get_file_as_string(dir.path_join("phr.tsv")).split("\n", false):
		rows.append(l.split("\t"))
	var da := DirAccess.open(dir)
	for f in da.get_files():
		if f.ends_with(".wav"): files.append(f)
	files.sort()
	asr = load("res://scripts/asr.gd").new()
	add_child(asr)
	asr.heard.connect(_on_heard)
	asr.state.connect(func(s): if s == "idle" and not started: started = true; _next())
	asr.state.connect(func(s): if s == "off": print("ASR OFF: ", asr.failed); get_tree().quit(1))

func _next() -> void:
	if k >= files.size():
		_report()
		return
	var f: String = files[k]
	var b := FileAccess.get_file_as_bytes(dir.path_join(f))
	var rate := b.decode_u32(24)
	var off := 12
	var pcm := PackedFloat32Array()
	while off + 8 <= b.size():
		var id := b.slice(off, off + 4).get_string_from_ascii()
		var ln := b.decode_u32(off + 4)
		if id == "data":
			var n := int(ln / 2)
			pcm.resize(n)
			for j in n: pcm[j] = b.decode_s16(off + 8 + j * 2) / 32768.0
			break
		off += 8 + ln + (ln & 1)
	var p := OS.get_user_data_dir().path_join("asr/test.wav")
	asr.write_wav(p, asr.resample16(pcm, float(rate)))
	asr.submit(p)

func _on_heard(t: String) -> void:
	var f: String = files[k]
	var i := int(f.get_slice("_", 1).get_basename())
	var exp_it: String = rows[i][0]
	var ref: String = rows[i][1]
	var P := Intent.parse(t, ["Theo", "Amara", "Kang", "Ines", "Jun", "Callum", "Priya"])
	var ok: bool = P.intent == exp_it
	res.append({"f": f, "ref": ref, "hyp": t, "ok": ok, "it": P.intent, "exp": exp_it, "arg": P.arg})
	print("%s  %s  | %s => %s | %s %s" % ["OK " if ok else "BAD", f, ref, t, P.intent, P.arg])
	k += 1
	_next()

func _wer(r: String, h: String) -> Array:
	var a := Intent.norm(r); var b := Intent.norm(h)
	var d: Array = []
	for x in a.size() + 1:
		var row: Array = []
		for y in b.size() + 1: row.append(0)
		d.append(row)
	for x in a.size() + 1: d[x][0] = x
	for y in b.size() + 1: d[0][y] = y
	for x in range(1, a.size() + 1):
		for y in range(1, b.size() + 1):
			d[x][y] = mini(mini(d[x - 1][y] + 1, d[x][y - 1] + 1), d[x - 1][y - 1] + (0 if a[x - 1] == b[y - 1] else 1))
	return [d[a.size()][b.size()], a.size()]

func _report() -> void:
	var E := 0; var N := 0; var ok := 0; var ex := 0
	for r in res:
		var w := _wer(r.ref, r.hyp)
		E += w[0]; N += w[1]
		if w[0] == 0: ex += 1
		if r.ok: ok += 1
	print("ASR_RESULT clips=%d WER=%.1f%% exact=%d intent_ok=%d (%.0f%%)" % [res.size(), 100.0 * E / maxi(1, N), ex, ok, 100.0 * ok / maxi(1, res.size())])
	asr.shutdown()
	get_tree().quit()
