extends Node
## Push-to-talk speech recognition, fully offline. The microphone feeds a muted "Mic" bus with a capture effect.
## When you let go, the audio is cut to 16 kHz mono, written to a small WAV, and handed to a tiny helper program
## (asr/vhelper_*) that runs the Vosk small English model. The helper stays open for the whole session and answers
## one line of text per request. Everything runs on a worker thread, so the game never waits on it.
signal heard(text: String)
signal voice_chunk(data: PackedByteArray)   # human voice chat: int16 mono 16 kHz, only while tx_voice is on
signal state(s: String)        # "idle", "listening", "thinking", "off"

const MODEL_FILES := ["am/final.mdl", "conf/mfcc.conf", "conf/model.conf", "graph/HCLr.fst", "graph/Gr.fst",
	"graph/disambig_tid.int", "graph/phones/word_boundary.int", "ivector/final.dubm", "ivector/final.ie",
	"ivector/final.mat", "ivector/global_cmvn.stats", "ivector/online_cmvn.conf", "ivector/splice.conf"]
const VERSION := "vosk-small-en-0.15-h1"

var ready_ok := false          # the helper answered READY
var mic_ok := false            # a microphone stream could be opened
var failed := ""
var listening := false
var level := 0.0
var _cap: AudioEffectCapture
var _player: AudioStreamPlayer
var _buf := PackedFloat32Array()
var _rate := 44100.0
var _thread: Thread
var _mutex := Mutex.new()
var _sem := Semaphore.new()
var _jobs: Array = []
var _quit := false
var _pipe: FileAccess
var _pid := -1
var _dir := ""
var last_tone: Dictionary = {}   # how the last utterance sounded: lead-in hesitation, voiced seconds, wobble

# web build: the browser's Web Speech API does the recognising (no runtime audio bus, so web audio stays alive)
var web_sr := false
var _web_cb: JavaScriptObject
var _web_text := ""

## Voice chat On/Off (Settings). Off means no microphone use at all: no push to talk, no open mic, no web
## getUserMedia or Web Speech, no voice sent online. Saved with the other settings, default On.
const VCFG := "user://voice_cfg.cfg"
var voice_on := true

func _load_voice_on() -> void:
	var cf := ConfigFile.new()
	if cf.load(VCFG) == OK: voice_on = bool(cf.get_value("voice", "on", true))

func set_voice_on(b: bool) -> void:
	voice_on = b
	if b: mic_denied = false
	if b and OS.has_feature("web"):
		JavaScriptBridge.eval("window._dg_denied=false;", true)   # the player turned voice on again: ask once more
	var cf := ConfigFile.new()
	cf.set_value("voice", "on", b)
	cf.save(VCFG)
	if not b:
		if open_mic: set_open_mic(false)
		if listening: stop()
		if tx_voice: set_voice_tx(false)
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window._dg_open=false;window._dg_vtx=false;try{window._dg_sr&&window._dg_sr.abort();}catch(e){}", true)
		listening = false
		speaking_now = false

func available() -> bool:
	return voice_on and (web_sr or (ready_ok and mic_ok))

func _setup_web() -> void:
	if not OS.has_feature("web"): return
	var ok = JavaScriptBridge.eval("""(function(){
	var R = window.SpeechRecognition || window.webkitSpeechRecognition;
	if(!R) return false;
	var r = new R(); r.lang='en-US'; r.interimResults=false; r.maxAlternatives=1; r.continuous=false;
	window._dg_text=''; window._dg_state='idle';
	window._dg_q=[]; window._dg_open=false; window._dg_denied=false;
	r.onresult=function(e){ var t=''; for(var i=0;i<e.results.length;i++){ t+=e.results[i][0].transcript+' '; if(i>=e.resultIndex && e.results[i].isFinal){ window._dg_q.push(e.results[i][0].transcript.trim()); } } window._dg_text=t.trim(); };
	r.onend=function(){ window._dg_state='done'; if(window._dg_open&&!window._dg_denied){ try{ r.start(); }catch(e){} } };
	r.onerror=function(e){ window._dg_state='done'; if(e&&(e.error=='not-allowed'||e.error=='service-not-allowed')){ window._dg_denied=true; window._dg_open=false; } };
	window._dg_sr=r; return true; })()""", true)
	web_sr = bool(ok)
	if web_sr: set_process(true)

## Open mic: the microphone stays on and each spoken phrase is sent when you stop talking (desktop: a loudness gate,
## web: the browser's continuous recognition). Push to talk still works when it is off.
var open_mic := false
var tx_voice := false          # stream the microphone to the other humans online (open or held key, set by ui.gd)

func voice_tx_ok() -> bool:
	return voice_on and (mic_ok or (OS.has_feature("web") and bool(JavaScriptBridge.eval("!!(navigator.mediaDevices && navigator.mediaDevices.getUserMedia)", true))))

## Web players send voice through their own Web Audio capture (16 kHz int16 chunks, polled each frame). The browser
## cancels echo and noise itself. No audio bus is touched, so web playback stays alive.
func _web_tx(on: bool) -> void:
	JavaScriptBridge.eval("""(function(){
	window._dg_vtx=%s;
	if(!%s||window._dg_vmic||window._dg_denied) return; window._dg_vmic=true; window._dg_vq=[];
	navigator.mediaDevices.getUserMedia({audio:{echoCancellation:true,noiseSuppression:true,autoGainControl:true}}).then(function(st){
	  var ac=new (window.AudioContext||window.webkitAudioContext)(); var src=ac.createMediaStreamSource(st);
	  var sp=ac.createScriptProcessor(2048,1,1);
	  sp.onaudioprocess=function(e){ if(!window._dg_vtx) return; var d=e.inputBuffer.getChannelData(0); var r=ac.sampleRate/16000; var n=Math.floor(d.length/r); var o=new Int16Array(n); var pk=0;
	    for(var i=0;i<n;i++){ var v=Math.max(-1,Math.min(1,d[Math.floor(i*r)])); o[i]=v*32767; pk=Math.max(pk,Math.abs(v)); }
	    if(pk>0.015) window._dg_vq.push(o); };
	  src.connect(sp); sp.connect(ac.destination);
	}).catch(function(){ window._dg_vmic=false; window._dg_vtx=false; window._dg_open=false; window._dg_denied=true; });
	})()""" % [str(on).to_lower(), str(on).to_lower()], true)

func _web_tx_poll() -> void:
	var b64 := str(JavaScriptBridge.eval("(function(){var a=window._dg_vq||[];if(!a.length)return '';window._dg_vq=[];var n=0;a.forEach(function(x){n+=x.length;});var o=new Int16Array(n);var k=0;a.forEach(function(x){o.set(x,k);k+=x.length;});var u=new Uint8Array(o.buffer);var s='';for(var i=0;i<u.length;i++)s+=String.fromCharCode(u[i]);return btoa(s);})()", true))
	if b64 != "": voice_chunk.emit(Marshalls.base64_to_raw(b64))

func set_voice_tx(on: bool) -> void:
	if on and not voice_on: return
	if OS.has_feature("web"):
		tx_voice = on
		_web_tx(on)
		return
	if on and not mic_ok: return
	tx_voice = on
	if on and not listening and not open_mic: _player.play()
	elif not on and not listening and not open_mic and _player: _player.stop()

static func pcm_bytes(pcm: PackedFloat32Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(pcm.size() * 2)
	for k in pcm.size(): b.encode_s16(k * 2, int(clampf(pcm[k], -1.0, 1.0) * 32767.0))
	return b
## Echo gate: while a bot, the dealer or the host is speaking (and for a moment after), an open microphone hears
## nothing, so their voice does not come back in through the speakers. ui.gd sets `gate_on` from the voice player.
var gate_on := false
var _gate_tail := 0.0
func gated() -> bool:
	return _gate_tail > 0.0
var speaking_now := false      # your voice is being picked up right now (drives the speaking indicator)
var _om_quiet := 0.0

func set_open_mic(on: bool) -> void:
	if on and not available(): return
	if on == open_mic: return
	open_mic = on
	speaking_now = false
	_om_quiet = 0.0
	if web_sr:
		JavaScriptBridge.eval("window._dg_open=%s;window._dg_sr.continuous=%s;try{window._dg_sr.%s();}catch(e){}" % [str(on).to_lower(), str(on).to_lower(), "start" if on else "stop"], true)
		state.emit("listening" if on else "idle")
		return
	if on:
		_buf = PackedFloat32Array()
		if _cap: _cap.clear_buffer()
		_player.play()
		state.emit("listening")
	else:
		listening = false
		if not tx_voice: _player.stop()
		state.emit("idle")

func _open_tick(d: float) -> void:
	_pull()
	if gated():
		speaking_now = false
		_om_quiet = 0.0
		_buf = PackedFloat32Array()
		return
	var cap := int(_rate * 0.4)
	if not speaking_now:
		if level > 0.04:
			speaking_now = true
			_om_quiet = 0.0
		elif _buf.size() > cap:
			_buf = _buf.slice(_buf.size() - cap)
		return
	if level < 0.02: _om_quiet += d
	else: _om_quiet = 0.0
	if _om_quiet > 0.8 or _buf.size() > _rate * 12.0:
		speaking_now = false
		_om_quiet = 0.0
		if _buf.size() < int(_rate * 0.4):
			_buf = PackedFloat32Array()
			return
		state.emit("thinking")
		var pcm := resample16(_buf, _rate)
		_buf = PackedFloat32Array()
		last_tone = tone_of(pcm)
		write_wav(_dir.path_join("utt.wav"), pcm)
		submit(_dir.path_join("utt.wav"))

func _web_start() -> void:
	JavaScriptBridge.eval("window._dg_text='';window._dg_state='live';try{window._dg_sr.start();}catch(e){}", true)
	listening = true
	state.emit("listening")

func _web_stop() -> void:
	listening = false
	JavaScriptBridge.eval("try{window._dg_sr.stop();}catch(e){}", true)
	state.emit("thinking")
	_web_wait = 0.0
	_web_pending = true

var _web_pending := false
var _web_wait := 0.0

func _ready() -> void:
	_load_voice_on()
	_dir = OS.get_user_data_dir().path_join("asr")
	_setup_web()
	_setup_mic()
	if web_sr: return
	_thread = Thread.new()
	_thread.start(_worker)

func _setup_mic() -> void:
	# web: no offline recogniser in the browser build, and adding a muted Mic bus at runtime silences all web audio
	if OS.has_feature("web") or DisplayServer.get_name() == "headless" or not ProjectSettings.get_setting("audio/driver/enable_input", false):
		mic_ok = false
		return
	var bi := AudioServer.get_bus_index("Mic")
	if bi < 0:
		AudioServer.add_bus()
		bi = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bi, "Mic")
		AudioServer.set_bus_mute(bi, true)
		AudioServer.add_bus_effect(bi, AudioEffectCapture.new())
	_cap = AudioServer.get_bus_effect(bi, 0) as AudioEffectCapture
	_player = AudioStreamPlayer.new()
	_player.stream = AudioStreamMicrophone.new()
	_player.bus = "Mic"
	add_child(_player)
	_rate = AudioServer.get_mix_rate()
	mic_ok = _cap != null

# ---------------------------------------------------------------- push to talk
func start() -> void:
	if not voice_on: return
	if web_sr:
		if not listening: _web_start()
		return
	if listening or not mic_ok: return
	listening = true
	_buf = PackedFloat32Array()
	if _cap: _cap.clear_buffer()
	_player.play()
	state.emit("listening")

func stop() -> void:
	if web_sr:
		if listening: _web_stop()
		return
	if not listening: return
	listening = false
	_pull()
	if not tx_voice: _player.stop()
	if _buf.size() < int(_rate * 0.25):
		state.emit("idle")
		return
	state.emit("thinking")
	var path := _dir.path_join("utt.wav")
	var pcm := resample16(_buf, _rate)
	last_tone = tone_of(pcm)
	write_wav(path, pcm)
	submit(path)

## Mic permission denied in the browser: stop asking and leave voice off until the player turns it on in Settings.
var mic_denied := false
var _deny_t := 0.0
func _check_denied(d: float) -> void:
	_deny_t -= d
	if _deny_t > 0.0: return
	_deny_t = 0.5
	if not voice_on or not bool(JavaScriptBridge.eval("!!window._dg_denied", true)): return
	mic_denied = true
	set_voice_on(false)
	JavaScriptBridge.eval("window._dg_denied=true;", true)   # set_voice_on(false) keeps it denied
	state.emit("off")

func _process(d: float) -> void:
	if OS.has_feature("web") and (web_sr or tx_voice): _check_denied(d)
	_gate_tail = 0.6 if gate_on else maxf(0.0, _gate_tail - d)
	if tx_voice and OS.has_feature("web"): _web_tx_poll()
	if open_mic and not web_sr:
		_open_tick(d)
		return
	if web_sr:
		if open_mic:
			var q := str(JavaScriptBridge.eval("(function(){var a=window._dg_q||[];window._dg_q=[];return a.join(' ');})()", true)).strip_edges()
			if q != "" and gated(): q = ""
			if q != "":
				last_tone = {"dur": 1.0}
				_emit_heard(q)
			return
		if _web_pending:
			_web_wait += d
			var st := str(JavaScriptBridge.eval("window._dg_state", true))
			if st == "done" or _web_wait > 4.0:
				_web_pending = false
				var tx := str(JavaScriptBridge.eval("window._dg_text", true))
				last_tone = {"dur": 1.0}
				_emit_heard(tx.strip_edges())
		return
	if listening or tx_voice: _pull()

func _pull() -> void:
	if _cap == null: return
	var n := _cap.get_frames_available()
	if n <= 0: return
	var fr := _cap.get_buffer(n)
	var pk := 0.0
	var keep := listening or open_mic
	var base := _buf.size()
	if keep: _buf.resize(base + fr.size())
	var mono := PackedFloat32Array()
	if tx_voice: mono.resize(fr.size())
	for k in fr.size():
		var v: float = (fr[k].x + fr[k].y) * 0.5
		if keep: _buf[base + k] = v
		if tx_voice: mono[k] = v
		pk = maxf(pk, absf(v))
	level = lerpf(level, pk, 0.5)
	if tx_voice and pk > 0.015: voice_chunk.emit(pcm_bytes(resample16(mono, _rate)))

## Delivery, measured from the 16 kHz audio in 20 ms frames: how long before the voice starts after the key went down
## (hesitation), how long the voice ran, and how much its loudness wobbled. The words per second are added once the
## text is back. Mind.nerves turns this into a 0..1 read.
static func tone_of(pcm: PackedFloat32Array) -> Dictionary:
	var hop := 320
	var en: Array = []
	var k := 0
	while k + hop <= pcm.size():
		var s := 0.0
		for j in hop: s += pcm[k + j] * pcm[k + j]
		en.append(sqrt(s / hop))
		k += hop
	if en.is_empty(): return {"typed": false, "hes": 0.0, "dur": 0.0, "wob": 0.0}
	var pk: float = en.max()
	var thr := maxf(0.02, pk * 0.18)
	var first := -1
	var last := -1
	for i in en.size():
		if en[i] > thr:
			if first < 0: first = i
			last = i
	if first < 0: return {"typed": false, "hes": en.size() * 0.02, "dur": 0.0, "wob": 0.0}
	var v: Array = en.slice(first, last + 1).filter(func(x): return x > thr)
	var m := 0.0
	for x in v: m += x
	m /= maxf(1.0, v.size())
	var sd := 0.0
	for x in v: sd += (x - m) * (x - m)
	sd = sqrt(sd / maxf(1.0, v.size()))
	return {"typed": false, "hes": first * 0.02, "dur": v.size() * 0.02, "wob": clampf(sd / maxf(0.001, m), 0.0, 1.0)}

## average down to 16 kHz (box filter, then pick), enough for speech
static func resample16(src: PackedFloat32Array, rate: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if src.is_empty(): return out
	var ratio := rate / 16000.0
	var n := int(src.size() / ratio)
	out.resize(n)
	var w := maxi(1, int(ratio))
	for k in n:
		var c := int(k * ratio)
		var s := 0.0
		var m := 0
		for j in w:
			if c + j < src.size(): s += src[c + j]; m += 1
		out[k] = s / maxf(1, m)
	# normalise quiet speech up to a healthy level
	var pk := 0.0
	for v in out: pk = maxf(pk, absf(v))
	if pk > 0.001 and pk < 0.5:
		var g := minf(0.5 / pk, 8.0)
		for k in n: out[k] *= g
	return out

static func write_wav(path: String, pcm: PackedFloat32Array) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return
	var n := pcm.size()
	f.store_buffer("RIFF".to_ascii_buffer()); f.store_32(36 + n * 2); f.store_buffer("WAVE".to_ascii_buffer())
	f.store_buffer("fmt ".to_ascii_buffer()); f.store_32(16); f.store_16(1); f.store_16(1); f.store_32(16000); f.store_32(32000); f.store_16(2); f.store_16(16)
	f.store_buffer("data".to_ascii_buffer()); f.store_32(n * 2)
	var b := PackedByteArray(); b.resize(n * 2)
	for k in n: b.encode_s16(k * 2, int(clampf(pcm[k], -1.0, 1.0) * 32767.0))
	f.store_buffer(b)
	f.close()

## a WAV on disk straight to the recogniser (used by the tests, and by the mic path above)
func submit(path: String) -> void:
	_mutex.lock()
	_jobs.append(path)
	_mutex.unlock()
	_sem.post()

# ---------------------------------------------------------------- the worker thread
func _helper_names() -> Array:
	match OS.get_name():
		"macOS": return ["vhelper_mac", "libvosk.dylib"]
		"Linux": return ["linux/vhelper", "linux/libvosk.so"]
	return []

func _copy(src: String, dst: String) -> bool:
	if FileAccess.file_exists(dst): return true
	var b := FileAccess.get_file_as_bytes(src)
	if b.is_empty(): return false
	DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
	var f := FileAccess.open(dst, FileAccess.WRITE)
	if f == null: return false
	f.store_buffer(b)
	f.close()
	return true

func _install() -> bool:
	var hn := _helper_names()
	if hn.is_empty():
		failed = "no recogniser for this system"
		return false
	var stamp := _dir.path_join("version.txt")
	if FileAccess.get_file_as_string(stamp) != VERSION:
		DirAccess.make_dir_recursive_absolute(_dir)
		for f in [_dir.path_join("vhelper"), _dir.path_join("libvosk")]:
			if FileAccess.file_exists(f): DirAccess.remove_absolute(f)
		for m in MODEL_FILES:
			var mf := _dir.path_join("model").path_join(m)
			if FileAccess.file_exists(mf): DirAccess.remove_absolute(mf)
	if not _copy("res://asr/" + hn[0], _dir.path_join("vhelper")): failed = "helper missing"; return false
	if not _copy("res://asr/" + hn[1], _dir.path_join("libvosk")): failed = "library missing"; return false
	for m in MODEL_FILES:
		if not _copy("res://asr/model/" + m, _dir.path_join("model").path_join(m)): failed = "model missing"; return false
	OS.execute("chmod", ["+x", _dir.path_join("vhelper")])
	var f2 := FileAccess.open(stamp, FileAccess.WRITE)
	if f2: f2.store_string(VERSION); f2.close()
	return true

func _worker() -> void:
	if not _install():
		call_deferred("_set_state", "off")
		return
	var d := OS.execute_with_pipe(_dir.path_join("vhelper"), [_dir.path_join("libvosk"), _dir.path_join("model")], false)
	if d.is_empty():
		failed = "helper did not start"
		call_deferred("_set_state", "off")
		return
	_pipe = d.stdio
	_pid = int(d.pid)
	var first := _read_line(30000)
	if first != "READY":
		failed = "helper said: " + first
		call_deferred("_set_state", "off")
		return
	ready_ok = true
	call_deferred("_set_state", "idle")
	while true:
		_sem.wait()
		if _quit: break
		_mutex.lock()
		var job: String = _jobs.pop_front() if not _jobs.is_empty() else ""
		_mutex.unlock()
		if job == "": continue
		_pipe.store_line(job + "\t")
		_pipe.flush()
		var txt := _read_line(20000)
		call_deferred("_emit_heard", txt.strip_edges())

func _read_line(timeout_ms: int) -> String:
	var t0 := Time.get_ticks_msec()
	var s := ""
	while Time.get_ticks_msec() - t0 < timeout_ms:
		if _quit: return ""
		var b := _pipe.get_buffer(1)
		if b.size() == 0:
			if _pid > 0 and not OS.is_process_running(_pid): return s
			OS.delay_msec(4)
			continue
		var c := b[0]
		if c == 10: return s
		s += char(c)
	return s

func _set_state(s: String) -> void:
	state.emit(s)

func _emit_heard(t: String) -> void:
	state.emit("idle")
	heard.emit(t)

func shutdown() -> void:
	_quit = true
	_sem.post()
	if _pipe:
		_pipe.store_line("QUIT")
		_pipe.flush()
	if _thread and _thread.is_started(): _thread.wait_to_finish()
	if _pid > 0 and OS.is_process_running(_pid): OS.kill(_pid)
	_pid = -1

func _exit_tree() -> void:
	shutdown()
