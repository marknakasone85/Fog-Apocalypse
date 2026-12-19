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


func _ready() -> void:
	status.connect(func(t: String) -> void: last_status = t)
	# a connection that doesn't say who it is within 5 s is dropped (so idle ones can't fill the seats)
	multiplayer.peer_connected.connect(func(id: int) -> void:
		if multiplayer.is_server():
			_kick_after[id] = 5.0)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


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
	players = {1: {"name": Profile.player_name()}}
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
	roster_changed.emit()
	if go_to_menu:
		get_tree().change_scene_to_file("res://scenes/menu.tscn")


# ---------------------------------------------------------------- connection events
func _on_connected() -> void:
	_connecting = 0.0
	status.emit("Connected. Joining...")
	_register.rpc_id(1, Profile.player_name(), TAG, GD.NET_VERSION)


func _on_connection_failed() -> void:
	_connecting = 0.0
	leave(false)
	status.emit("Couldn't reach that game. Check you're both on the same Wi-Fi.")


func _on_server_disconnected() -> void:
	var reason := end_reason if end_reason != "" else "The host closed the game."
	end_reason = ""
	var was := in_game
	leave(false)
	status.emit(reason)
	if was:
		get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _on_peer_disconnected(id: int) -> void:
	players.erase(id)
	_kick_after.erase(id)
	roster_changed.emit()
	player_left.emit(id)
	if multiplayer.is_server() and is_online():
		_send_roster()


@rpc("any_peer", "call_remote", "reliable")
func _register(nm: String, tag: String, version: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		return
	_kick_after.erase(id)
	if tag != TAG or version != GD.NET_VERSION:
		_reject(id, "That game is a different version. Put the newest one on both computers (theirs is %s)." % GD.GAME_VERSION)
		return
	if players.size() >= GD.MAX_PLAYERS:
		_reject(id, "That bunker is full (%d players)." % GD.MAX_PLAYERS)
		return
	var clean := nm.strip_edges().substr(0, 16)
	players[id] = {"name": clean if clean != "" else "Survivor"}
	_send_roster()
	if in_game:
		_load_game.rpc_id(id, cfg)          # late joiners drop straight in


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
	return {"difficulty": d if GD.DIFFICULTY.has(d) else "normal", "seed": int(c.get("seed", 1)), "load": c.get("load", false) == true}


## On your own (no Wi-Fi).
func start_offline(c: Dictionary) -> void:
	leave(false)
	cfg = _clean_cfg(c)
	players = {1: {"name": Profile.player_name()}}
	in_game = true
	get_tree().change_scene_to_file("res://scenes/game.tscn")


## Host: everyone in the lobby goes in.
func start_game(c: Dictionary) -> void:
	if is_host():
		_load_game.rpc(_clean_cfg(c))


@rpc("authority", "call_local", "reliable")
func _load_game(c: Dictionary) -> void:
	cfg = _clean_cfg(c)
	in_game = true
	get_tree().change_scene_to_file("res://scenes/game.tscn")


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
