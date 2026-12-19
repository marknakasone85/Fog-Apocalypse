extends Node
## Home-network play: hosting, finding games on the Wi-Fi, joining, the lobby, and starting the game.
## Adapted from War Front's net.gd (ENet + a UDP "here's a game" broadcast every second).
## The host runs the world; friends send where they are and what they do, and get the world back (game.gd).

signal roster_changed
signal status(text: String)
signal hosts_changed
signal player_left(id: int)

const GD := preload("res://scripts/data/game_data.gd")
const GAME_PORT := 24690
const DISCOVERY_PORT := 24691
const TAG := "fog-apocalypse"

var players := {}          # peer id -> {name}
var in_game := false
var cfg := {"difficulty": "normal", "seed": 1, "load": false}
var found_hosts := {}      # session -> {ip, host, players, in_game, seen}
var end_reason := ""
var last_status := ""

var _listener: PacketPeerUDP
var _sender: PacketPeerUDP
var _bcast_t := 0.0
var _session := ""
var _connecting := 0.0
var _kick_after := {}
var _next_scene := ""
var join_code := ""        # the host: four digits, new for every game they open; friends have to type it
var typed_code := ""       # a friend: what they typed
var _wrong := {}           # address -> [wrong tries, no more until]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	status.connect(func(t: String) -> void:
		last_status = t
		if Settings.has_arg("probe"):
			print("NET ", t))
	# a connection that doesn't say who it is within 5 s is dropped (so idle ones can't fill the seats)
	multiplayer.peer_connected.connect(func(id: int) -> void:
		_patience(id)
		if multiplayer.is_server():
			_kick_after[id] = 8.0)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


## Change scene, but not right now: Net._process does it, after this frame's network messages have been read and
## right before the old scene is freed. A change made from a click takes the old scene out of the tree at once, and
## a friend's message that arrives in between runs on it there (`multiplayer` is null): in the built app that crashes.
func go_to(scene: String) -> void:
	_next_scene = scene


## ENet gives up on a computer that says nothing for about 5 seconds, and a slow laptop loading the world (or a Wi-Fi
## hiccup) can take longer than that. Wait 20 to 60 seconds instead.
func _patience(id: int) -> void:
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if p and (multiplayer.is_server() or id == 1) and p.get_peer(id):          # (friends are only connected to the host)
		p.get_peer(id).set_timeout(32, 20000, 60000)


## Tests (a game on --port) use 0000, or --code= on both.
func _test_code() -> String:
	return Settings.arg("code", "0000") if Settings.has_arg("port") or Settings.has_arg("code") else ""


func is_online() -> bool:
	var p := multiplayer.multiplayer_peer
	return p != null and not (p is OfflineMultiplayerPeer) and p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func is_host() -> bool:
	return is_online() and multiplayer.is_server()


func game_port() -> int:
	return int(Settings.arg("port", str(GAME_PORT)))


func player_name(id: int) -> String:
	return str(players.get(id, {}).get("name", "Survivor"))


# ---------------------------------------------------------------- host / join / leave
func host_game() -> String:
	leave(false)
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(game_port(), GD.MAX_PLAYERS - 1) != OK:
		return "Couldn't host. Is the game already open in another window?"
	multiplayer.multiplayer_peer = peer
	_session = str(randi())
	join_code = _test_code() if _test_code() != "" else "%04d" % (randi() % 10000)
	players = {1: {"name": Profile.player_name(), "pid": Profile.player_id()}}
	stop_listening()
	_sender = PacketPeerUDP.new()
	_sender.set_broadcast_enabled(true)
	_bcast_t = 0.0
	roster_changed.emit()
	return ""


func join_game(ip: String) -> String:
	leave(false)
	ip = ip.strip_edges()
	if not ip.is_valid_ip_address():
		return "Type the host's address, like 192.168.1.20 (it's on the host's screen)."
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, game_port()) != OK:
		return "Couldn't start connecting to %s." % ip
	multiplayer.multiplayer_peer = peer
	_connecting = 8.0
	status.emit("Connecting to %s..." % ip)
	return ""


func leave(go_to_menu := true) -> void:
	if _sender:
		_sender.close()
		_sender = null
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players = {}
	in_game = false
	_connecting = 0.0
	if not go_to_menu or get_tree().current_scene == null or get_tree().current_scene.name != "Game":
		roster_changed.emit()
	if go_to_menu:
		go_to("res://scenes/menu.tscn")


# ---------------------------------------------------------------- connection events
func _on_connected() -> void:
	_connecting = 0.0
	status.emit("Connected. Joining...")
	_patience(1)
	_register.rpc_id(1, Profile.player_name(), TAG, GD.NET_VERSION, Profile.player_id(), _test_code() if _test_code() != "" else typed_code)


func _on_connection_failed() -> void:
	_connecting = 0.0
	leave(false)
	status.emit("Couldn't reach that game. Check you're both on the same Wi-Fi.")


func _on_server_disconnected() -> void:
	var reason := end_reason if end_reason != "" else "Lost the connection to the host. If their game is still going, join again: you keep your things."
	end_reason = ""
	var was := in_game
	leave(false)
	status.emit(reason)
	if was:
		go_to("res://scenes/menu.tscn")


func _on_peer_disconnected(id: int) -> void:
	players.erase(id)
	_kick_after.erase(id)
	roster_changed.emit()
	player_left.emit(id)
	if multiplayer.is_server() and is_online():
		_send_roster()


@rpc("any_peer", "call_remote", "reliable")
func _register(nm: String, tag: String, version: String, pid: String, code: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		return
	_kick_after.erase(id)
	if tag != TAG or version != GD.NET_VERSION:
		_reject(id, "That game is a different version. Put the newest one on both computers (theirs is %s)." % GD.GAME_VERSION)
		return
	var ep := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id)
	var addr := ep.get_remote_address() if ep else "?"
	var w: Array = _wrong.get(addr, [0, 0])
	if w[0] >= 5 and Time.get_ticks_msec() < w[1]:
		_reject(id, "Too many wrong codes. Wait a minute, then try again.")
		return
	if code != join_code:
		_wrong[addr] = [w[0] + 1, Time.get_ticks_msec() + 60000]
		_reject(id, "Wrong code. It's on the host's screen (Esc shows it in a game).")
		return
	_wrong.erase(addr)
	if players.size() >= GD.MAX_PLAYERS:
		_reject(id, "That bunker is full (%d players)." % GD.MAX_PLAYERS)
		return
	pid = pid.substr(0, 40)
	for old: int in players.keys():          # the same person again (their Wi-Fi dropped): the old connection goes
		if old != 1 and str(players[old].get("pid", "")) == pid and pid != "":
			multiplayer.multiplayer_peer.disconnect_peer(old, true)
			_on_peer_disconnected(old)
	var clean := nm.strip_edges().substr(0, 16)
	players[id] = {"name": _free_name(clean if clean != "" else "Survivor"), "pid": pid if pid != "" else str(id)}
	_send_roster()
	if in_game:
		_load_game.rpc_id(id, cfg)          # late joiners drop straight in


## Two people can't have the same name on screen.
func _free_name(nm: String) -> String:
	var n := 1
	var out := nm
	while players.values().any(func(p: Dictionary) -> bool: return p["name"] == out):
		n += 1
		out = "%s %d" % [nm.substr(0, 14), n]
	return out


func player_pid(id: int) -> String:
	return str(players.get(id, {}).get("pid", str(id)))


func _reject(id: int, reason: String) -> void:
	_rejected.rpc_id(id, reason)
	_kick_after[id] = 0.5


@rpc("authority", "call_remote", "reliable")
func _rejected(reason: String) -> void:
	end_reason = reason.substr(0, 160)


func _send_roster() -> void:
	_set_roster.rpc(players)
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _set_roster(r: Dictionary) -> void:
	var clean := {}
	for k: Variant in r:
		if typeof(k) == TYPE_INT and typeof(r[k]) == TYPE_DICTIONARY and clean.size() < GD.MAX_PLAYERS:
			clean[k] = {"name": str(r[k].get("name", "Survivor")).substr(0, 16)}
	players = clean
	roster_changed.emit()


# ---------------------------------------------------------------- starting and ending
static func _clean_cfg(c: Dictionary) -> Dictionary:
	var d := str(c.get("difficulty", "normal"))
	# "run": a new number for every game started, so a message meant for the last one isn't taken for this one
	return {"difficulty": d if GD.DIFFICULTY.has(d) else "normal", "seed": int(c.get("seed", 1)), "load": c.get("load", false) == true, "run": int(c.get("run", 0))}


## On your own (no Wi-Fi).
func start_offline(c: Dictionary) -> void:
	leave(false)
	cfg = _clean_cfg(c)
	players = {1: {"name": Profile.player_name(), "pid": Profile.player_id()}}
	in_game = true
	go_to("res://scenes/game.tscn")


## Host: everyone in the lobby goes in.
func start_game(c: Dictionary) -> void:
	if is_host():
		c = c.duplicate()
		c["run"] = randi() % 1000000 + 1
		_load_game.rpc(_clean_cfg(c))


@rpc("authority", "call_local", "reliable")
func _load_game(c: Dictionary) -> void:
	cfg = _clean_cfg(c)
	in_game = true
	go_to("res://scenes/game.tscn")


## Host: everyone starts again (from the last morning).
func restart(c: Dictionary) -> void:
	if is_host():
		start_game(c)
	else:
		start_offline(c)


# ---------------------------------------------------------------- finding games on the Wi-Fi
func local_addresses() -> Array:
	var out: Array = []
	for s: String in IP.get_local_addresses():
		var p := s.split(".")
		if s.begins_with("192.168.") or s.begins_with("10.") or (p.size() == 4 and p[0] == "172" and int(p[1]) >= 16 and int(p[1]) <= 31):
			out.append(s)
	return out


func start_listening() -> bool:
	if _listener:
		return true
	_listener = PacketPeerUDP.new()
	if _listener.bind(DISCOVERY_PORT) != OK:
		_listener = null
		return false
	return true


func stop_listening() -> void:
	if _listener:
		_listener.close()
		_listener = null
	found_hosts.clear()


func _process(delta: float) -> void:
	if _next_scene != "":
		var s := _next_scene
		_next_scene = ""
		get_tree().change_scene_to_file(s)
	for id: int in _kick_after.keys():
		_kick_after[id] -= delta
		if _kick_after[id] <= 0.0:
			_kick_after.erase(id)
			if is_host():
				multiplayer.multiplayer_peer.disconnect_peer(id)
	if _connecting > 0.0:
		_connecting -= delta
		if _connecting <= 0.0 and not is_online():
			_on_connection_failed()
	if _sender and is_host():
		_bcast_t -= delta
		if _bcast_t <= 0.0:
			_bcast_t = 1.0
			var bytes := JSON.stringify({"tag": TAG, "v": GD.NET_VERSION, "s": _session, "host": player_name(1),
				"players": players.size(), "in_game": in_game}).to_utf8_buffer()
			var targets: Array = ["255.255.255.255", "127.0.0.1"]
			for a: String in local_addresses():
				targets.append(a.get_basename() + ".255")
			for t: String in targets:
				_sender.set_dest_address(t, DISCOVERY_PORT)
				_sender.put_packet(bytes)
	if _listener:
		_listen()


func _listen() -> void:
	var changed := false
	var n := 0
	while _listener.get_available_packet_count() > 0 and n < 32:    # a flood can't freeze the frame
		n += 1
		var pkt := _listener.get_packet()
		var ip := _listener.get_packet_ip()
		if pkt.size() > 512:
			continue
		var d: Variant = JSON.parse_string(pkt.get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY or str(d.get("tag", "")) != TAG or found_hosts.size() > 16:
			continue
		var key := str(d.get("s", "")).substr(0, 24)
		var old: Dictionary = found_hosts.get(key, {})
		if old.has("ip") and ip == "127.0.0.1":
			ip = old["ip"]
		var now := {"ip": ip, "host": str(d.get("host", "?")).substr(0, 16), "players": int(d.get("players", 1)),
			"in_game": d.get("in_game", false) == true, "same": str(d.get("v", "")) == GD.NET_VERSION, "seen": Time.get_ticks_msec()}
		changed = changed or old.is_empty() or old["players"] != now["players"] or old["in_game"] != now["in_game"]
		found_hosts[key] = now
	for k: String in found_hosts.keys():
		if Time.get_ticks_msec() - int(found_hosts[k]["seen"]) > 4000:
			found_hosts.erase(k)
			changed = true
	if changed:
		hosts_changed.emit()
