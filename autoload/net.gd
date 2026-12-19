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
var _join_ip := ""         # a friend: where the host is
var lan_blocked := false   # this computer won't let the game send on the Wi-Fi (a Mac with Local Network off for it)
var _lan_bad := 0          # how many times in a row nothing got out
var _ask: PacketPeerUDP    # a friend looking for games: sends a word every 2 s, only to find out whether it can
var _ask_t := 0.0
var _let_in := false       # a friend: the host has said yes
var _log: FileAccess       # the connection log (see note())
var _heard := {}           # who -> [last heard (ms), how many since the last report, warned about the silence]
var _report_ms := 0
var _addr: RegEx
var _frame_ms := 0
const KEEP := 6 * 3600     # how long (s) "Join again" and the host's join code stay good


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_open_log()
	status.connect(func(t: String) -> void:
		last_status = t
		note(t)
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


# ---------------------------------------------------------------- the connection log
## What happened to the connection, in plain words and with the time: user://connection.log. Every line is written
## at once, so it's all there after a crash. It stays on this computer and holds no addresses.
## Tests with --profile=X write connection_X.log.
func log_path() -> String:
	return "user://connection%s.log" % (("_" + Settings.arg("profile").validate_filename()) if Settings.has_arg("profile") else "")


func _open_log() -> void:
	var p := log_path()
	var crashed := false
	if FileAccess.file_exists(p):
		var old := FileAccess.open(p, FileAccess.READ)
		if old:
			var n := old.get_length()
			old.seek(maxi(0, n - 300))
			var tail := old.get_buffer(mini(n, 300)).get_string_from_utf8().strip_edges()
			crashed = n > 0 and not tail.ends_with("Closed.")
			old.close()
			if n > 400000:               # (about a week of evenings: start again, keep the old one)
				DirAccess.remove_absolute(p.replace(".log", ".old.log"))
				DirAccess.rename_absolute(p, p.replace(".log", ".old.log"))
	_log = FileAccess.open(p, FileAccess.READ_WRITE) if FileAccess.file_exists(p) else FileAccess.open(p, FileAccess.WRITE)
	if _log == null:
		return
	_log.seek_end()
	_log.store_line("")
	_log.store_line("---- Fog Apocalypse %s (%s) on %s, %s" % [GD.GAME_VERSION, GD.NET_VERSION, OS.get_name(), Time.get_datetime_string_from_system(false, true)])
	if crashed:
		note("The game before this one never said it closed (it crashed, froze, was force quit, or is still open).")
	_log.flush()


func note(text: String) -> void:
	if _log == null:
		return
	if _addr == null:
		_addr = RegEx.create_from_string("\\b\\d{1,3}(\\.\\d{1,3}){3}\\b")
	_log.store_line("%s  %s" % [Time.get_time_string_from_system(), _addr.sub(text, "(address)", true)])
	_log.flush()


func _exit_tree() -> void:
	if is_online():
		note("Still connected when the game was closed.")
		_say_bye()
	note("Closed.")


## The host is going: friends hear it now, instead of after 20 seconds of nothing.
func _say_bye() -> void:
	if multiplayer.is_server() and players.size() > 1:
		_rejected.rpc("The host closed the game.")
		(multiplayer.multiplayer_peer as ENetMultiplayerPeer).host.flush()
		OS.delay_msec(150)          # (so the reason is read before the goodbye: in the same frame the goodbye wins)


## game.gd says when something arrives: who = 1 for the host (a friend's computer), or the friend (the host's).
func heard(who: int) -> void:
	var now := Time.get_ticks_msec()
	var h: Array = _heard.get(who, [now, 0, false])
	if h[2]:
		note("Heard from %s again after %.1f s of nothing." % [_who(who), (now - int(h[0])) / 1000.0])
	_heard[who] = [now, int(h[1]) + 1, false]


func _who(id: int) -> String:
	return "the host" if id == 1 else player_name(id)


## A friend, in a game: seconds since anything came from the host (the screen says so after 3: hud._advice).
func silence() -> float:
	if not in_game or not is_online() or multiplayer.is_server() or not _heard.has(1):
		return 0.0
	return (Time.get_ticks_msec() - int(_heard[1][0])) / 1000.0


func _watch_link() -> void:
	var now := Time.get_ticks_msec()
	if _frame_ms > 0 and now - _frame_ms > 700:
		note("This computer stopped for %.1f s (loading, or something slow)." % ((now - _frame_ms) / 1000.0))
		for who: int in _heard:          # (that isn't the Wi-Fi's silence)
			_heard[who][0] = now
	_frame_ms = now
	if not in_game or not is_online():
		_heard.clear()
		_report_ms = now
		return
	for who: int in _heard.keys():
		if who != 1 and not players.has(who):
			_heard.erase(who)
		elif not _heard[who][2] and now - int(_heard[who][0]) > 1500:
			_heard[who][2] = true
			note("Nothing from %s for 1.5 s..." % _who(who))
	if now - _report_ms >= 30000:
		var secs := (now - _report_ms) / 1000.0
		_report_ms = now
		var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		for who: int in _heard:
			var ep := p.get_peer(who) if p else null
			if ep:
				# (the host sends 15 a second, a friend 20)
				var got := clampi(roundi(int(_heard[who][1]) / (secs * (15.0 if who == 1 else 20.0)) * 100.0), 0, 100)
				note("Link to %s: %d ms there and back, %d%% of the last 30 s arrived." % [_who(who), int(ep.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)), got])
			_heard[who][1] = 0


## ENet gives up on a computer that says nothing for about 5 seconds, and a slow laptop loading the world (or a Wi-Fi
## hiccup) can take longer than that. Wait 20 to 60 seconds instead.
## ENet also "throttles": when answers come back late it throws away our quick messages (moves, changes) before they
## are sent, and takes seconds to stop. One busy moment (a friend's computer loading the world) and they saw 2.6 s of
## nothing. On home Wi-Fi there is no crowd to be kind to: the 0 switches it off.
func _patience(id: int) -> void:
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if p and (multiplayer.is_server() or id == 1) and p.get_peer(id):          # (friends are only connected to the host)
		p.get_peer(id).set_timeout(32, 20000, 60000)
		p.get_peer(id).throttle_configure(5000, 2, 0)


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
	# The code stays the same for the evening: if the host has to start again, friends' "Join again" still works.
	var kept: Dictionary = Profile.data["host_code"]
	var now := int(Time.get_unix_time_from_system())
	join_code = str(kept.get("code", "")) if str(kept.get("code", "")).length() == 4 and now - int(kept.get("at", 0)) < KEEP else "%04d" % (randi() % 10000)
	if _test_code() != "":
		join_code = _test_code()
	else:
		Profile.data["host_code"] = {"code": join_code, "at": now}
		Profile.save()
	note("Opened my bunker to friends.")
	players = {1: {"name": Profile.player_name(), "pid": Profile.player_id()}}
	stop_listening()
	_sender = PacketPeerUDP.new()
	_sender.set_broadcast_enabled(true)
	_bcast_t = 0.0
	roster_changed.emit()
	return ""


## The game this computer was last in, if it's worth trying again: {} or {"ip", "code", "host"}.
func rejoin_info() -> Dictionary:
	var r: Dictionary = Profile.data["rejoin"]
	if str(r.get("ip", "")).is_valid_ip_address() and int(Time.get_unix_time_from_system()) - int(r.get("at", 0)) < KEEP:
		return r
	return {}


## One click: back into the game you dropped out of (the host gives you your things back).
func rejoin() -> String:
	var r := rejoin_info()
	if r.is_empty():
		return "That game is too long ago. Join it from the list."
	typed_code = str(r.get("code", ""))
	note("Join again pressed.")
	var err := join_game(str(r["ip"]))
	_connecting = 20.0          # (the Wi-Fi may still be coming back)
	return err


func join_game(ip: String) -> String:
	leave(false)
	ip = ip.strip_edges()
	if not ip.is_valid_ip_address():
		return "Type the host's address, like 192.168.1.20 (it's on the host's screen)."
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, game_port()) != OK:
		return "Couldn't start connecting to %s." % ip
	multiplayer.multiplayer_peer = peer
	_join_ip = ip
	_let_in = false
	_connecting = 8.0
	status.emit("Connecting to %s..." % ip)
	return ""


func leave(go_to_menu := true) -> void:
	if is_online():
		note("Left the game." if not multiplayer.is_server() else "Closed my bunker (friends in it: %d)." % (players.size() - 1))
		_say_bye()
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
	_register.rpc_id(1, Profile.player_name(), TAG, GD.NET_VERSION, Profile.player_id(), _my_code())


func _my_code() -> String:
	return _test_code() if _test_code() != "" else typed_code


func _on_connection_failed() -> void:
	_connecting = 0.0
	leave(false)
	# (the host is on the list, so it's the same Wi-Fi: one of the two computers is keeping the game off it)
	status.emit(lan_help() if lan_blocked else "No answer from that game. On the HOST's computer: a Mac needs System Settings > Privacy & Security > Local Network switched on for Fog Apocalypse, and its firewall (Network > Firewall) must let the game in. A PC needs the Wi-Fi set to Private. Then try again.")


func _on_server_disconnected() -> void:
	var reason := end_reason if end_reason != "" else "Lost the connection to the host. If their game is still going, join again: you keep your things."
	end_reason = ""
	var was := in_game
	if reason.begins_with("Wrong code"):          # (the host has opened a new game since)
		Profile.data["rejoin"] = {}
		Profile.save()
	if was:
		note("Dropped out of a game that was going.")
	leave(false)
	status.emit(reason)
	if was:
		go_to("res://scenes/menu.tscn")


func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server() and players.has(id):
		note("%s left or dropped out (%d still here)." % [player_name(id), players.size() - 1])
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
			note("%s is joining again while their old connection was still open: it goes." % player_name(old))
			multiplayer.multiplayer_peer.disconnect_peer(old, true)
			_on_peer_disconnected(old)
	var clean := nm.strip_edges().substr(0, 16)
	players[id] = {"name": _free_name(clean if clean != "" else "Survivor"), "pid": pid if pid != "" else str(id)}
	note("%s joined%s (%d here now)." % [players[id]["name"], " a game that's going" if in_game else "", players.size()])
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
	note("Turned somebody away: " + reason)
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
	if not _let_in and players.has(multiplayer.get_unique_id()):
		_let_in = true
		note("The host let me in as %s (%d here)." % [player_name(multiplayer.get_unique_id()), players.size()])
		if _test_code() == "" or Settings.has_arg("keep-rejoin"):
			Profile.data["rejoin"] = {"ip": _join_ip, "code": _my_code(), "host": player_name(1), "at": int(Time.get_unix_time_from_system())}
			Profile.save()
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
	note("The game starts (%s, %d players, I'm %s)." % [cfg["difficulty"], players.size(), "the host" if multiplayer.is_server() else "a friend"])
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
	_ask = PacketPeerUDP.new()
	_ask.set_broadcast_enabled(true)
	_ask_t = 0.0
	return true


func stop_listening() -> void:
	if _listener:
		_listener.close()
		_listener = null
	if _ask:
		_ask.close()
		_ask = null
	found_hosts.clear()


func _process(delta: float) -> void:
	if _next_scene != "":
		var s := _next_scene
		_next_scene = ""
		get_tree().change_scene_to_file(s)
	_watch_link()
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
			_shout(_sender, bytes)
			_sender.set_dest_address("127.0.0.1", DISCOVERY_PORT)          # (two copies on one computer)
			_sender.put_packet(bytes)
	if _listener:
		_listen()
		_ask_t -= delta
		if _ask and _ask_t <= 0.0 and not is_online():
			_ask_t = 2.0
			_shout(_ask, JSON.stringify({"tag": TAG + "-ask"}).to_utf8_buffer())


## Says something to everybody on the Wi-Fi, and notices when this computer won't let it out. A Mac asks once whether
## the game may "find devices on your local network"; until that is allowed (or if it never asks: see
## tools/own_uuid.py) everything the game sends on the Wi-Fi is thrown away, and joining just never gets an answer.
func _shout(sock: PacketPeerUDP, bytes: PackedByteArray) -> void:
	var targets: Array = ["255.255.255.255"]
	for a: String in local_addresses():
		targets.append(a.get_basename() + ".255")
	var out := 0
	var said: Array = []
	for t: String in targets:
		sock.set_dest_address(t, DISCOVERY_PORT)
		var err := sock.put_packet(bytes)
		out += 1 if err == OK else 0
		said.append(error_string(err))
	if Settings.has_arg("lan-check"):
		note("Sending on the Wi-Fi: %s (addresses here: %d)." % [", ".join(said), local_addresses().size()])
	# Measured on a Mac that was keeping the game off the Wi-Fi: the send to 255.255.255.255 fails every time, and the
	# one to the network's own address says OK but goes nowhere. Allowed, both say OK.
	var fine := out == targets.size() if OS.get_name() == "macOS" else out > 0
	if Settings.has_arg("fake-lan-block"):          # (for a picture of what the menu says)
		fine = false
	_lan_bad = 0 if fine else _lan_bad + 1
	var blocked := _lan_bad >= 2
	if blocked != lan_blocked:
		lan_blocked = blocked
		note(lan_help() if blocked else "This computer lets the game use the Wi-Fi.")
		status.emit(lan_help() if blocked else "The Wi-Fi is working now.")


## What to do when this computer won't let the game onto the Wi-Fi.
func lan_help() -> String:
	if local_addresses().is_empty():
		return "This computer isn't on a Wi-Fi or home network."
	if OS.get_name() == "macOS":
		return "This Mac is keeping the game off your Wi-Fi. If it's asking whether Fog Apocalypse may find devices on your local network, press Allow. If not: System Settings > Privacy & Security > Local Network, switch on Fog Apocalypse."
	return "This computer is keeping the game off your network. Let Fog Apocalypse through its firewall (private networks)."


## Opens the page of the Mac's settings where that switch is.
func open_lan_settings() -> void:
	OS.shell_open("x-apple.systempreferences:com.apple.preference.security?Privacy_LocalNetwork")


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
