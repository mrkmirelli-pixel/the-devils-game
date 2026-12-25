extends Node
const Looks := preload("res://scripts/looks.gd")
## Online lobby transport (WebSocket, works on desktop and web clients). Host-authoritative:
## the host owns the roster; clients send their name and Ready flag and get the roster back.
## Lobby only for now: in-match move sync is not built yet.
signal roster_changed
signal started(seed_v: int, seats: Array)
signal failed(msg: String)
signal match_in(kind: String, mp: Array, st: Dictionary)
signal state_in(st: Dictionary, log: Array)
signal move_in(peer: int, id: String)
signal flow_in(ev: String, a: int)
signal res_in(P: Dictionary)
signal pos_in(seat: int, x: float, y: float, z: float, yaw: float, up_: bool)

const PORT := 9420
var up := false
var is_host := false
var roster := {}   # peer id (String) -> {name, ready}
var my_name := "Player"
var my_look := {}   # the look sent with the lobby data (see looks.gd)

func _ready() -> void:
	name = "Net"
	multiplayer.peer_connected.connect(_on_peer)
	multiplayer.peer_disconnected.connect(_on_gone)
	multiplayer.connected_to_server.connect(func(): c_hello.rpc_id(1, my_name, my_look))
	multiplayer.connection_failed.connect(func(): leave(); failed.emit("Could not reach the host."))
	multiplayer.server_disconnected.connect(func(): leave(); failed.emit("The host left the room."))

func host_room(nm: String, port: int = PORT) -> bool:
	leave()
	my_name = nm
	var p := WebSocketMultiplayerPeer.new()
	if p.create_server(port) != OK:
		failed.emit("Could not open port %d." % port)
		return false
	multiplayer.multiplayer_peer = p
	up = true; is_host = true
	roster = {"1": {"name": nm, "ready": false, "look": my_look}}
	roster_changed.emit()
	return true

func join_room(url: String, nm: String) -> bool:
	leave()
	my_name = nm
	var u := url.strip_edges()
	if not u.begins_with("ws://") and not u.begins_with("wss://"):
		u = "ws://" + u
	if u.count(":") < 2: u += ":%d" % PORT
	var p := WebSocketMultiplayerPeer.new()
	if p.create_client(u) != OK:
		failed.emit("Bad address.")
		return false
	multiplayer.multiplayer_peer = p
	up = true; is_host = false
	return true

func leave() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	up = false; is_host = false; roster = {}

func set_ready(b: bool) -> void:
	if is_host:
		roster["1"].ready = b
		_push()
	elif up:
		c_ready.rpc_id(1, b)

func all_ready() -> bool:
	if roster.is_empty(): return false
	for k in roster:
		if not roster[k].ready: return false
	return true

## host only: start once every human is Ready
func start(seed_v: int) -> void:
	if not is_host or not all_ready(): return
	var seats: Array = []
	for k in roster: seats.append(roster[k].name)
	s_start.rpc(seed_v, seats)

func _on_peer(_id: int) -> void:
	pass

func _on_gone(id: int) -> void:
	if _vp.has(id):
		(_vp[id].pb as Node).queue_free()
		_vp.erase(id)
	if is_host:
		roster.erase(str(id))
		_push()

func _push() -> void:
	roster_changed.emit()
	if is_host and multiplayer.get_peers().size() > 0:
		s_roster.rpc(roster)

@rpc("any_peer", "reliable")
func c_hello(nm: String, look: Dictionary = {}) -> void:
	if not is_host: return
	var id := multiplayer.get_remote_sender_id()
	if roster.size() >= 8:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	roster[str(id)] = {"name": nm.substr(0, 16), "ready": false, "look": Looks.clean(look) if not look.is_empty() else {}}
	_push()

## the look can be changed while waiting in the room; the host keeps the cleaned copy and mirrors the roster
func set_look(d: Dictionary) -> void:
	my_look = d
	if is_host and roster.has("1"):
		roster["1"].look = d
		_push()
	elif up:
		c_look.rpc_id(1, d)

@rpc("any_peer", "reliable")
func c_look(look: Dictionary) -> void:
	if not is_host: return
	var k := str(multiplayer.get_remote_sender_id())
	if roster.has(k):
		roster[k].look = Looks.clean(look)
		_push()

@rpc("any_peer", "reliable")
func c_ready(b: bool) -> void:
	if not is_host: return
	var k := str(multiplayer.get_remote_sender_id())
	if roster.has(k):
		roster[k].ready = b
		_push()

@rpc("authority", "reliable")
func s_roster(r: Dictionary) -> void:
	roster = r
	roster_changed.emit()

@rpc("authority", "call_local", "reliable")
func s_start(seed_v: int, seats: Array) -> void:
	started.emit(seed_v, seats)

## player index of every human seat: roster order, the host is index 0 (Mark), the others take the next bot seats
func seat_of(peer: int) -> int:
	return roster.keys().find(str(peer))

func my_seat() -> int:
	if not up: return -1
	return seat_of(1 if is_host else multiplayer.get_unique_id())

## host: send a freshly created match to every client
func push_match(kind: String, mp: Array, st: Dictionary) -> void:
	if is_host and multiplayer.get_peers().size() > 0: s_match.rpc(kind, mp, st)

## host: send the table state after every applied move
func push_state(st: Dictionary, log: Array) -> void:
	if is_host and multiplayer.get_peers().size() > 0: s_state.rpc(st, log)

## client: send the chosen move id to the host
func send_move(id: String) -> void:
	if up and not is_host: c_move.rpc_id(1, id)

@rpc("authority", "call_remote", "reliable")
func s_match(kind: String, mp: Array, st: Dictionary) -> void:
	match_in.emit(kind, mp, st)

@rpc("authority", "call_remote", "reliable")
func s_state(st: Dictionary, log: Array) -> void:
	state_in.emit(st, log)

@rpc("any_peer", "reliable")
func c_move(id: String) -> void:
	if is_host: move_in.emit(multiplayer.get_remote_sender_id(), id)

## host: a season-flow moment (rules line, prep clock) every client mirrors at once
func push_flow(ev: String, a: int = 0) -> void:
	if is_host and multiplayer.get_peers().size() > 0: s_flow.rpc(ev, a)

@rpc("authority", "call_remote", "reliable")
func s_flow(ev: String, a: int) -> void:
	flow_in.emit(ev, a)

## host: the paid match result (rows and deltas) so every client shows and books the same payout
func push_res(P: Dictionary) -> void:
	if is_host and multiplayer.get_peers().size() > 0: s_res.rpc(P)

@rpc("authority", "call_remote", "reliable")
func s_res(P: Dictionary) -> void:
	res_in.emit(P)

## standing player position (hall walk), unreliable, the host relays it to the other peers
func send_pos(x: float, y: float, z: float, yaw: float, stand: bool) -> void:
	if not up: return
	if is_host:
		if multiplayer.get_peers().size() > 0: s_pos.rpc(1, x, y, z, yaw, stand)
	else:
		c_pos.rpc_id(1, x, y, z, yaw, stand)

@rpc("any_peer", "unreliable")
func c_pos(x: float, y: float, z: float, yaw: float, stand: bool) -> void:
	if not is_host: return
	var from := multiplayer.get_remote_sender_id()
	for p in multiplayer.get_peers():
		if p != from: s_pos.rpc_id(p, from, x, y, z, yaw, stand)
	pos_in.emit(seat_of(from), x, y, z, yaw, stand)

@rpc("authority", "call_remote", "unreliable")
func s_pos(from: int, x: float, y: float, z: float, yaw: float, stand: bool) -> void:
	pos_in.emit(seat_of(from), x, y, z, yaw, stand)

# ---------------------------------------------------------------- human voice chat (16 kHz mono, 16 bit, unreliable relay)
## The host relays every chunk to the other peers. Each sender gets its own generator player, so voices never mix into one buffer.
## voice_gain is a hook (seat -> 0..1) the world can set for proximity; the default is full volume (table talk).
signal voice_in(seat: int, n: int)
var voice_gain: Callable = Callable()
var voice_muted := false
var _vp := {}   # sender peer id -> {pb: AudioStreamPlayer, pl: AudioStreamGeneratorPlayback}

## send one chunk of mic audio (int16 bytes at 16 kHz)
func send_voice(data: PackedByteArray) -> void:
	if not up or voice_muted or data.is_empty(): return
	if is_host:
		if multiplayer.get_peers().size() > 0: s_voice.rpc(1, data)
	else:
		c_voice.rpc_id(1, data)

@rpc("any_peer", "unreliable")
func c_voice(data: PackedByteArray) -> void:
	if not is_host: return
	var from := multiplayer.get_remote_sender_id()
	for p in multiplayer.get_peers():
		if p != from: s_voice.rpc_id(p, from, data)
	_play_voice(from, data)

@rpc("authority", "call_remote", "unreliable")
func s_voice(from: int, data: PackedByteArray) -> void:
	_play_voice(from, data)

func _play_voice(from: int, data: PackedByteArray) -> void:
	if data.size() < 2 or data.size() > 64000: return
	var v: Dictionary = _vp.get(from, {})
	if v.is_empty():
		var pl := AudioStreamPlayer.new()
		var g := AudioStreamGenerator.new()
		g.mix_rate = 16000.0
		g.buffer_length = 0.5
		pl.stream = g
		add_child(pl)
		pl.play()
		v = {"pb": pl, "pl": pl.get_stream_playback()}
		_vp[from] = v
	var gain := 1.0
	if voice_gain.is_valid(): gain = clampf(float(voice_gain.call(seat_of(from))), 0.0, 1.0)
	(v.pb as AudioStreamPlayer).volume_db = linear_to_db(maxf(gain, 0.001))
	var pb: AudioStreamGeneratorPlayback = v.pl
	var n := mini(data.size() / 2, pb.get_frames_available())
	var fr := PackedVector2Array()
	fr.resize(n)
	for k in n:
		var s := data.decode_s16(k * 2) / 32768.0
		fr[k] = Vector2(s, s)
	pb.push_buffer(fr)
	voice_in.emit(seat_of(from), n)
