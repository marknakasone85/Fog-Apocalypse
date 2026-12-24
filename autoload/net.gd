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
const QUERY_PORT := 24692          # a host answers "any games here?" questions sent straight to it on this one
const TAG := "fog-apocalypse"

var players := {}          # peer id -> {name}
var in_game := false
var cfg := {"difficulty": "normal", "seed": 1, "load": false}
var found_hosts := {}      # session -> {ip, port, host, players, in_game, same, code, direct, warned, first, seen}
var end_reason := ""
var last_status := ""

var _listener: PacketPeerUDP
var _sender: PacketPeerUDP
var _bcast_t := 0.0
var _session := ""
var _connecting := 0.0
var _kick_after := {}
var _next_scene := ""
var join_code := ""        # the host: "" = anybody on the Wi-Fi may join (the usual); else four digits friends must type
var typed_code := ""       # a friend: what they typed
var need_code := false     # a friend: a host has turned this computer away for the code (the menu shows the box)
var _responder: PacketPeerUDP   # the host: answers questions sent straight to it
var _scan: Array = []      # a friend: the addresses still to ask in this round
var _scan_t := 0.0
var _wrong := {}           # address -> [wrong tries, no more until]
var _join_ip := ""         # a friend: where the host is
var lan_blocked := false   # this computer won't let the game send on the Wi-Fi (a Mac with Local Network off for it)
var _lan_bad := 0          # how many times in a row nothing got out
var _ask: PacketPeerUDP    # a friend looking for games: sends a word every 2 s, only to find out whether it can
var _ask_t := 0.0
var _let_in := false       # a friend: the host has said yes
var _log: FileAccess       # the connection log (see note())
var _heard := {}           # who -> [last heard (ms), how many since the last report, warned about the silence, counting since (ms)]
var _report_ms := 0
var _addr: RegEx
var _frame_ms := 0
const KEEP := 6 * 3600     # how long (s) "Join again" and the host's join code stay good
## Joining keeps trying for JOIN_SECS, with a NEW connection every RETRY_MS (learnt in Goat War Front). One connection
## alone sends its "let me in" at 0, 0.5, 1.5, 3.5, 7.5 and 15.5 s: a few lost ones and the time was up.
const JOIN_SECS := 24.0
const RETRY_MS := 4000
var _try_ip := ""
var _try_port := 0
var _try_n := 0
var _try_t := 0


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
	multiplayer.connection_failed.connect(func() -> void:
		if _connecting > 2.0:          # (this try is over: the next one comes within a second)
			_try_t = mini(_try_t, Time.get_ticks_msec() - RETRY_MS + 1000)
		else:
			_on_connection_failed())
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
	var h: Array = _heard.get(who, [now, 0, false, now])
	if h[2]:
		note("Heard from %s again after %.1f s of nothing." % [_who(who), (now - int(h[0])) / 1000.0])
	_heard[who] = [now, int(h[1]) + 1, false, h[3]]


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
		_report_ms = now
		var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		for who: int in _heard:
			var ep := p.get_peer(who) if p else null
			var secs := (now - int(_heard[who][3])) / 1000.0          # (somebody who joined 10 s ago is measured over 10 s)
			_heard[who][3] = now
			if ep and secs > 5.0:
				# (the host sends 15 a second, a friend 20)
				var got := clampi(roundi(int(_heard[who][1]) / (secs * (15.0 if who == 1 else 20.0)) * 100.0), 0, 100)
				note("Link to %s: %d ms there and back, %d%% of what they sent arrived." % [_who(who), int(ep.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)), got])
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


## Tests: --code=1234 on the host makes it ask for that code; on a friend it's the code they give.
func _test_code() -> String:
	return Settings.arg("code", "") if Settings.has_arg("code") else ""


func is_online() -> bool:
	var p := multiplayer.multiplayer_peer
	return p != null and not (p is OfflineMultiplayerPeer) and p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func is_host() -> bool:
	return is_online() and multiplayer.is_server()


func game_port() -> int:
	return int(Settings.arg("port", str(GAME_PORT)))


## Tests have their own pair of ports for finding games (--disc-port=N: N and N + 1), so they never turn up in the
## list of a real game on this Wi-Fi, and never ask one questions. A test on --port alone doesn't look or shout at all.
func disc_port() -> int:
	return int(Settings.arg("disc-port", str(DISCOVERY_PORT)))


func query_port() -> int:
	return disc_port() + 1 if Settings.has_arg("disc-port") else QUERY_PORT


func _finding() -> bool:
	return Settings.has_arg("disc-port") or not Settings.has_arg("port")


func player_name(id: int) -> String:
	return str(players.get(id, {}).get("name", "Survivor"))


# ---------------------------------------------------------------- host / join / leave
func host_game() -> String:
	leave(false)
	var peer := ENetMultiplayerPeer.new()
	# (more connections than seats: somebody whose joining keeps failing can't use up the seats while they try again,
	# and a fifth player is told "full" instead of getting no answer; _register keeps it to MAX_PLAYERS)
	if peer.create_server(game_port(), 16) != OK:
		return "Couldn't host. Is the game already open in another window?"
	multiplayer.multiplayer_peer = peer
	_session = str(randi())
	_pick_code()
	note("Opened my bunker to friends%s." % (" (they need the code)" if join_code != "" else ""))
	players = {1: {"name": Profile.player_name(), "pid": Profile.player_id()}}
	stop_listening()
	if _finding():
		_sender = PacketPeerUDP.new()
		_sender.set_broadcast_enabled(true)
		_bcast_t = 0.0
		_responder = PacketPeerUDP.new()
		if _responder.bind(query_port()) != OK:
			_responder = null
			note("Couldn't open the port that answers friends' questions (is the game open twice?).")
	roster_changed.emit()
	return ""


## No code is the usual (the owner, for Goat War Front and this game: kids at home don't need one). A host who ticks
## "Ask friends for a code" gets four digits, the same for the evening: if they have to start again, friends'
## "Join again" still works.
func _pick_code() -> void:
	join_code = ""
	if _test_code() != "":
		join_code = _test_code()
	elif Profile.data.get("ask_code", false) == true:
		var kept: Dictionary = Profile.data["host_code"]
		var now := int(Time.get_unix_time_from_system())
		join_code = str(kept.get("code", "")) if str(kept.get("code", "")).length() == 4 and now - int(kept.get("at", 0)) < KEEP else "%04d" % (randi() % 10000)
		Profile.data["host_code"] = {"code": join_code, "at": now}
		Profile.save()


## The host's tick in the lobby.
func set_ask_code(on: bool) -> void:
	Profile.data["ask_code"] = on
	Profile.save()
	if is_host():
		_pick_code()
		note("Friends need the code now." if on else "Friends need no code now.")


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
	return join_game(str(r["ip"]), int(r.get("port", 0)))


func join_game(ip: String, port := 0) -> String:
	leave(false)
	ip = ip.strip_edges()
	if not ip.is_valid_ip_address():
		return "Type the host's address, like 192.168.1.20 (it's on the host's screen)."
	port = port if port >= 1024 and port <= 65535 else game_port()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, port) != OK:
		return "Couldn't start connecting to %s." % ip
	multiplayer.multiplayer_peer = peer
	_join_ip = ip
	_let_in = false
	_connecting = JOIN_SECS          # (the host may be loading, or the Wi-Fi may still be coming back)
	_try_ip = ip
	_try_port = port
	_try_n = 1
	_try_t = Time.get_ticks_msec()
	var direct := true
	for k: String in found_hosts:
		if found_hosts[k]["ip"] == ip:
			direct = found_hosts[k]["direct"]
	note("Joining a game%s." % ("" if direct else " that has not answered this computer's questions"))
	status.emit("Connecting to %s..." % ip)
	return ""


## Still no answer: throw the connection away and start a new one.
func _try_again() -> void:
	_try_n += 1
	_try_t = Time.get_ticks_msec()
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(_try_ip, _try_port) != OK:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()          # (the next try comes in 4 s)
		note("No answer yet; couldn't start try %d." % _try_n)
		return
	multiplayer.multiplayer_peer = peer
	status.emit("No answer yet. Trying again... (try %d)" % _try_n)


func leave(go_to_menu := true) -> void:
	if is_online():
		note("Left the game." if not multiplayer.is_server() else "Closed my bunker (friends in it: %d)." % (players.size() - 1))
		_say_bye()
	if _sender:
		_sender.close()
		_sender = null
	if _responder:
		_responder.close()
		_responder = null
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
	status.emit("Connected%s. Joining..." % ("" if _try_n <= 1 else " on try %d" % _try_n))
	_patience(1)
	_register.rpc_id(1, Profile.player_name(), TAG, GD.NET_VERSION, Profile.player_id(), _my_code())


func _my_code() -> String:
	return _test_code() if _test_code() != "" else typed_code


func _on_connection_failed() -> void:
	_connecting = 0.0
	var tries := _try_n
	leave(false)
	# (the host is on the list, so it's the same Wi-Fi: one of the two computers is keeping the game off it)
	status.emit(lan_help() if lan_blocked else "No answer from that game (%d tries). %s" % [tries, what_to_check()])


## A VPN on this computer (Tailscale and the like give it an address from 100.64 to 100.127): it can send the game's
## messages the wrong way.
func vpn_on() -> bool:
	for a: String in IP.get_local_addresses():
		var p := a.split(".")
		if p.size() == 4 and p[0] == "100" and int(p[1]) >= 64 and int(p[1]) <= 127:
			return true
	return false


## What to look at when a game on the list can't be joined. This computer first: in Goat War Front, on two Macs, it
## was the joining one (it heard the host and could send nothing back).
func what_to_check() -> String:
	var vpn := " A VPN is on on this computer: switch it off while you play." if vpn_on() else " Switch off any VPN."
	if OS.get_name() == "macOS":
		return "On THIS Mac: System Settings > Privacy & Security > Local Network, switch Fog Apocalypse off and on again, then quit the game and open it again.%s If that isn't it: the same on the host's Mac, or the host's firewall must let the game in. (A router's guest Wi-Fi does this too.)" % vpn
	return "On THIS computer: let Fog Apocalypse through the firewall (private networks).%s On the host's computer: a Mac needs Local Network switched on for Fog Apocalypse, a PC needs the game let through its firewall. (A router's guest Wi-Fi does this too.)" % vpn


## Under a game that is heard but doesn't answer.
func cant_reach() -> String:
	return "This computer can HEAR that game but can't REACH it. " + what_to_check()


func _on_server_disconnected() -> void:
	var reason := end_reason if end_reason != "" else "Lost the connection to the host. If their game is still going, join again: you keep your things."
	end_reason = ""
	var was := in_game
	if reason.begins_with("Wrong code"):          # (the host has opened a new game since, or asks for a code now)
		need_code = true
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
	if join_code != "" and code != join_code:
		_wrong[addr] = [w[0] + 1, Time.get_ticks_msec() + 60000]
		_reject(id, "Wrong code. It's on the host's screen (Esc shows it in a game)." if code != "" else "Wrong code: this host asks for one. It's on the host's screen (Esc shows it in a game).")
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
		if not Settings.has_arg("port") or Settings.has_arg("keep-rejoin"):
			Profile.data["rejoin"] = {"ip": _join_ip, "port": _try_port, "code": _my_code(), "host": player_name(1), "at": int(Time.get_unix_time_from_system())}
			Profile.save()
	roster_changed.emit()


# ---------------------------------------------------------------- starting and ending
static func _clean_cfg(c: Dictionary) -> Dictionary:
	var d := str(c.get("difficulty", "normal"))
	# "run": a new number for every game started, so a message meant for the last one isn't taken for this one
	return {"difficulty": d if GD.DIFFICULTY.has(d) else "normal", "seed": int(c.get("seed", 1)), "load": c.get("load", false) == true, "run": int(c.get("run", 0)),
		"after": c.get("after", false) == true}          # (after: a new game that starts after the fog, from the menu)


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
	if not _finding():
		return true
	_listener = PacketPeerUDP.new()
	if _listener.bind(disc_port()) != OK:
		_listener = null
		return false
	_ask = PacketPeerUDP.new()
	_ask.set_broadcast_enabled(true)
	_ask_t = 0.0
	_scan.clear()
	_scan_t = 0.0
	note("Looking for games on the Wi-Fi.")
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
		if is_online():
			pass
		elif _connecting <= 0.0:
			_on_connection_failed()
		elif _connecting > 2.0 and Time.get_ticks_msec() - _try_t >= RETRY_MS:
			_try_again()
	if _sender and is_host():
		_bcast_t -= delta
		if _bcast_t <= 0.0:
			_bcast_t = 0.5
			if not Settings.has_arg("no-bcast"):          # (a test of the question-and-answer way alone)
				var bytes := _game_info(false)
				_shout(_sender, bytes)
				_sender.set_dest_address("127.0.0.1", disc_port())          # (two copies on one computer)
				_sender.put_packet(bytes)
	if _responder and is_host():
		_answer()
	if _listener:
		_listen()
		_ask_t -= delta
		if _ask and _ask_t <= 0.0 and not is_online():
			_ask_t = 2.0
			_shout(_ask, JSON.stringify({"tag": TAG + "-ask"}).to_utf8_buffer())
		if not is_online() and _connecting <= 0.0 and not Settings.has_arg("no-ask"):
			# an asking round: a few addresses a frame (a whole home network in about a second), again 2 s later
			if _scan.is_empty():
				_scan_t -= delta
				if _scan_t <= 0.0:
					_scan = _scan_targets()
					_scan_t = 2.0
			for i in mini(6, _scan.size()):
				_listener.set_dest_address(str(_scan.pop_back()), query_port())
				_listener.put_packet((TAG + "?").to_utf8_buffer())


## "Here's a game": what a host tells the Wi-Fi twice a second (direct = false), and what it answers a computer that
## asked it straight (direct = true).
func _game_info(direct: bool) -> PackedByteArray:
	return JSON.stringify({"tag": TAG, "u": direct, "v": GD.NET_VERSION, "s": _session, "host": player_name(1), "port": game_port(),
		"players": players.size(), "in_game": in_game, "code": join_code != ""}).to_utf8_buffer()


## The host: answers "any games here?" straight back to whoever asked.
func _answer() -> void:
	var n := 0
	while _responder.get_available_packet_count() > 0 and n < 32:
		n += 1
		var q := _responder.get_packet()
		var ip := _responder.get_packet_ip()
		var port := _responder.get_packet_port()
		if q.size() > 64 or q.get_string_from_utf8() != TAG + "?" or not ip.is_valid_ip_address():
			continue
		_responder.set_dest_address(ip, port)
		_responder.put_packet(_game_info(true))


## Every address a friend asks "any games here?": the games it has heard first, then the whole home network (its 254
## addresses), one by one. Shouted messages (broadcasts) are the first thing Wi-Fi routers lose or block; a question
## sent straight to an address and its answer straight back get through like any other traffic. And a game that is
## heard but never answers is one this computer can't join: the list says so before anybody presses Join.
func _scan_targets() -> Array:
	var t: Array = []
	var nets := 0
	for a: String in local_addresses():
		if nets >= 2:
			break
		nets += 1
		for n in range(1, 255):
			var ip := "%s.%d" % [a.get_basename(), n]
			if ip != a:
				t.append(ip)
	t.append("127.0.0.1")          # (two copies on one computer)
	for k: String in found_hosts:          # (asked first: the list is taken from the end)
		t.erase(found_hosts[k]["ip"])
		t.append(found_hosts[k]["ip"])
	return t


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
		sock.set_dest_address(t, disc_port())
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
		var ms := Time.get_ticks_msec()
		var now := {"ip": ip, "host": str(d.get("host", "?")).substr(0, 16), "players": int(d.get("players", 1)) if typeof(d.get("players")) == TYPE_FLOAT else 1,
			"in_game": d.get("in_game", false) == true, "same": str(d.get("v", "")) == GD.NET_VERSION, "seen": ms,
			"port": clampi(int(d.get("port", GAME_PORT)), 1024, 65535) if typeof(d.get("port")) == TYPE_FLOAT else GAME_PORT,
			"code": d.get("code", false) == true,
			# "direct": this host has answered a question this computer sent STRAIGHT to it (an older host can't say:
			# no warning for those). A game that is only heard can't be joined.
			"direct": old.get("direct", false) or d.get("u") == true or not d.has("u"),
			"first": int(old.get("first", ms)), "warned": old.get("warned", false)}
		if old.is_empty():
			note("Found a game: %s's bunker%s." % [now["host"], "" if now["same"] else ", a different version"])
		elif now["direct"] and not old["direct"] and old["warned"]:
			note("%s's bunker answers this computer now." % now["host"])
		for f: String in ["players", "in_game", "direct", "code", "ip"]:
			changed = changed or old.is_empty() or old[f] != now[f]
		found_hosts[key] = now
	for k: String in found_hosts.keys():
		var h: Dictionary = found_hosts[k]
		if not h["direct"] and not h["warned"] and h["same"] and Time.get_ticks_msec() - int(h["first"]) > 6000:
			h["warned"] = true
			changed = true
			note("Can hear %s's bunker, but it doesn't answer questions sent straight to it: joining won't work like this." % h["host"])
			if Settings.has_arg("probe"):
				print("NET can hear %s's bunker but can't reach it" % h["host"])
		if Time.get_ticks_msec() - int(h["seen"]) > 8000:          # (was 4 s: a few lost shouts and the game blinked out of the list)
			found_hosts.erase(k)
			changed = true
	if changed:
		hosts_changed.emit()
