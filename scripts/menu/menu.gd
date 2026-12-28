extends Node3D
## The main menu, with the bunker sitting in the fog behind it.

const GD := preload("res://scripts/data/game_data.gd")
const Ui := preload("res://scripts/game/ui.gd")
const World := preload("res://scripts/game/world.gd")
const Monster := preload("res://scripts/game/monster_model.gd")
const People := preload("res://scripts/game/people.gd")
const Licences := preload("res://scripts/menu/licences.gd")

var world: World
var cam: Camera3D
var ui: CanvasLayer
var page: Control
var _watchers: Array = []
var _t := 0.0
var _status: Label
var _list: VBoxContainer
var _roster: VBoxContainer
var _page_name := ""
var _code_row: Control    # the box for a host's code: only there when a host asks for one
var _fix: Button          # "open the Mac's Local Network setting", shown while the Mac keeps the game off the Wi-Fi


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	if _flags():
		return
	world = World.new()
	add_child(world)
	world.build(7, false)
	cam = Camera3D.new()
	cam.fov = 55.0
	add_child(cam)
	cam.current = true
	for e: Array in [["stalker", Vector3(-3.6, 0, 11.5), 2.6], ["stalker", Vector3(10.6, 0, 6.8), 2.6], ["crawler", Vector3(8.6, 0, 10.0), 2.9], ["brute", Vector3(17.0, 0, -2.0), 2.0]]:
		var m := Monster.build(e[0])
		m.position = e[1]
		m.rotation.y = e[2]
		add_child(m)
		_watchers.append(m)
	ui = CanvasLayer.new()
	add_child(ui)
	Net.roster_changed.connect(_refresh)
	Net.hosts_changed.connect(_refresh)
	Net.status.connect(func(s: String) -> void:
		if _status:
			_status.text = s
		if not Net.is_online() and _page_name == "lobby":
			show_together()
		elif _page_name == "together" and Net.need_code:          # (turned away for the code: the box appears)
			_refresh())
	Sfx.music_play("menu")
	if Net.is_online():
		show_lobby()
	else:
		show_main()
		if Net.last_status != "" and _status:
			_status.text = Net.last_status
			Net.last_status = ""
	var p := Settings.arg("page")
	if p == "lobby" and not Net.is_online():          # (a picture of the host's lobby)
		Net.host_game()
	if p != "":
		call("show_" + p)
	if Settings.has_arg("press"):             # tests: --press="After the fog,Start after" clicks those buttons, one page after another
		_press(Settings.arg("press").split(","))
	if Settings.has_arg("shots"):
		_shot()


func _press(texts: PackedStringArray) -> void:
	for t: String in texts:
		await get_tree().create_timer(0.5).timeout
		var hit := false
		var todo: Array = [ui]
		while not todo.is_empty() and not hit:
			var n: Node = todo.pop_back()
			if n is Button and (n as Button).text.begins_with(t) and (n as Button).is_visible_in_tree():
				print("PRESSED ", (n as Button).text)
				hit = true
				(n as Button).pressed.emit()
			todo.append_array(n.get_children())
		if not hit:
			print("FAILED no button that starts with: ", t)


## Straight into a game, for tests: --solo, --host, --join=ip
func _flags() -> bool:
	var c := {"difficulty": Settings.arg("difficulty", "normal"), "seed": int(Settings.arg("seed", "7")), "load": Settings.has_arg("load")}
	if Settings.has_arg("solo"):
		Settings.args.erase("solo")
		Net.start_offline.call_deferred(c)
		return true
	if Settings.has_arg("host"):
		Settings.args.erase("host")
		Net.host_game()
		Net.start_game.call_deferred(c)
		return true
	if Settings.has_arg("join"):
		var ip := Settings.arg("join")
		Settings.args.erase("join")
		Net.join_game(ip)
		return true
	return false


func _shot() -> void:
	await get_tree().create_timer(float(Settings.arg("shot-delay", "4"))).timeout
	get_viewport().get_texture().get_image().save_png(Settings.arg("shots") + "/menu_%s.png" % _page_name)
	Settings.quit_game()


func _process(delta: float) -> void:
	if world == null:
		return
	if is_instance_valid(_fix):
		var deaf: bool = _page_name == "together" and Net.found_hosts.values().any(func(h: Dictionary) -> bool: return h["warned"] and not h["direct"])
		_fix.visible = (Net.lan_blocked or deaf) and OS.get_name() == "macOS" and _page_name in ["together", "lobby"]
		if _fix.visible and Net.lan_blocked and is_instance_valid(_status) and _status.text == "":
			_status.text = Net.lan_help()
	_t += delta
	var dens := world.show_time(18.9, 0, 30.0, 0.0, delta)
	world.bunker.show_state({"door_open": false, "door_hp": 100.0, "broken": false, "shut": [false, false], "fog": 0.0, "food": 12, "water": 12, "masks": 2,
		"medikits": 2, "intel": 0, "flamer": false, "night": 0.8, "density": dens, "warn": false}, delta)
	cam.position = Vector3(5.5 + sin(_t * 0.07) * 1.2, 1.9 + sin(_t * 0.11) * 0.15, 17.0)
	cam.look_at(Vector3(1.2, 2.5, 0))
	for i in _watchers.size():
		Monster.animate(_watchers[i], {"speed": 0.0, "mood": "calm" if i != 2 or fmod(_t, 9.0) < 6.0 else "angry", "attack": 0.0, "stun": false, "melt": 0.0}, delta)
	Sfx.loop3d("wind", "wind", cam.position, -3.0)


# ---------------------------------------------------------------- pages
func _show(n: String, items: Array, wide := 460.0) -> void:
	_page_name = n
	if page:
		page.queue_free()
	page = MarginContainer.new()
	page.theme = Ui.theme()
	page.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	for side: String in ["left", "top", "bottom"]:
		page.add_theme_constant_override("margin_" + side, 56)
	var v := Ui.column([], 14)
	v.custom_minimum_size.x = wide
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := Ui.label("FOG\nAPOCALYPSE" if n == "main" else "FOG APOCALYPSE", 84 if n == "main" else 34, Ui.ACID)
	title.add_theme_constant_override("line_spacing", -16)
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.03))
	v.add_child(title)
	for i: Control in items:
		v.add_child(i)
	_status = Ui.label("", 19, Ui.AMBER, wide)
	v.add_child(_status)
	_fix = Ui.button("Open that setting", func() -> void: Net.open_lan_settings(), 300)
	_fix.visible = false
	v.add_child(_fix)
	page.add_child(v)
	ui.add_child(page)


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c


func show_main() -> void:
	Net.stop_listening()
	var items: Array = [Ui.label("Two windows. One door. Don't let the fog in.", 22, Ui.INK), _gap(10)]
	var save := Profile.read_save()
	var back := Net.rejoin_info()
	if not back.is_empty():          # dropped out? one click and you're back in, with your things
		var jb := Ui.button("Join %s's bunker again" % str(back.get("host", "the host")).substr(0, 16), func() -> void:
			var err := Net.rejoin()
			_status.text = err if err != "" else "Joining again...", 400)
		jb.add_theme_color_override("font_color", Ui.ACID)
		items.append(jb)
	if not save.is_empty():
		items.append(Ui.button(_continue(save), func() -> void: Net.start_offline(_save_cfg(save)), 400))
	items.append(Ui.button("New game on your own", func() -> void: show_new(), 400))
	items.append(Ui.button("After the fog: rebuild the valley", func() -> void: show_after(), 400))
	items.append(Ui.button("Play together on the Wi-Fi", func() -> void: show_together(), 400))
	items.append(Ui.button("How to play", func() -> void: show_how(), 400))
	items.append(Ui.button("Settings", func() -> void: show_settings(), 400))
	items.append(Ui.button("Quit", func() -> void: Settings.quit_game(), 400))
	if int(Profile.data["best_nights"]) > 0:
		items.append(Ui.label("Best: %d nights" % int(Profile.data["best_nights"]), 20, Ui.DIM))
	_show("main", items)


## What the Continue button says: a game that was won goes on after the fog.
func _continue(save: Dictionary) -> String:
	var s: Dictionary = save["st"]
	if s.get("won", false) and not s.get("after", false):
		return "Continue after the fog (day %d)" % (int(s["day"]) + 1)
	return "Continue (day %d)" % int(s["day"])


## Straight to the part after the fog, for anybody who's beaten it before (or just wants to build).
func show_after() -> void:
	var hs: Dictionary = GD.HEAD_START
	var items: Array = [Ui.label("AFTER THE FOG", 26), Ui.label("Skip the fog. She's dead, the sky is clear, and the valley is waiting to be rebuilt.\nYou start at level %d with a full shelf. The last monsters still come at night for a few days." % hs["level"], 19, Ui.DIM, 440),
		Ui.label("How hard?", 24), _difficulty_row(), _gap(8)]
	if Profile.has_save():
		items.append(Ui.label("This replaces your saved game at the first morning.", 18, Ui.AMBER, 440))
	items.append(Ui.button("Start after the fog", func() -> void: Net.start_offline({"difficulty": Settings.difficulty, "seed": randi() % 100000, "load": false, "after": true}), 400))
	items.append(Ui.button("Back", show_main, 400))
	_show("after", items)


func _save_cfg(save: Dictionary) -> Dictionary:
	return {"difficulty": save["difficulty"], "seed": save["seed"], "load": true}


func _difficulty_row() -> Control:
	var g := ButtonGroup.new()
	var h := Ui.row([])
	for d: String in ["easy", "normal", "hard"]:
		var b := Ui.button(GD.DIFFICULTY[d]["name"], func() -> void:
			Settings.difficulty = d
			Settings.save(), 130)
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = Settings.difficulty == d
		h.add_child(b)
	return h


func show_new() -> void:
	var items: Array = [Ui.label("How hard?", 24), _difficulty_row(), _gap(8)]
	if Profile.has_save():
		items.append(Ui.label("This replaces your saved game at the first morning.", 18, Ui.AMBER, 440))
	items.append(Ui.button("Start", func() -> void: Net.start_offline({"difficulty": Settings.difficulty, "seed": randi() % 100000, "load": false}), 400))
	items.append(Ui.button("Back", show_main, 400))
	_show("new", items)


func _name_row() -> Control:
	var e := LineEdit.new()
	e.text = Profile.player_name()
	e.max_length = 16
	e.custom_minimum_size.x = 260
	e.text_changed.connect(func(s: String) -> void:
		Profile.data["name"] = s
		Profile.save())
	return Ui.row([Ui.label("Your name", 22), e])


func show_together() -> void:
	_list = Ui.column([], 8)
	var ip := LineEdit.new()
	ip.placeholder_text = "192.168.1.20"
	ip.text = str(Profile.data["last_ip"])
	ip.custom_minimum_size.x = 230
	var code := LineEdit.new()
	code.placeholder_text = "1234"
	code.text = Net.typed_code
	code.max_length = 4
	code.custom_minimum_size.x = 110
	code.text_changed.connect(func(s: String) -> void: Net.typed_code = s.strip_edges())
	_code_row = Ui.row([Ui.label("This host asks for a code (it's on their screen):", 20), code])
	_code_row.visible = false
	var items: Array = [_name_row(), _gap(6),
		Ui.button("Open my bunker to friends", func() -> void:
			var err := Net.host_game()
			if err == "":
				show_lobby()
			else:
				_status.text = err, 440),
		_gap(6), Ui.label("Games on this Wi-Fi (click one to join):", 22), _list, _code_row,
		Ui.row([ip, Ui.button("Join this address", func() -> void:
			Profile.data["last_ip"] = ip.text
			Profile.save()
			var err := Net.join_game(ip.text)
			if err != "":
				_status.text = err, 240)]),
		Ui.row([Ui.button("Back", func() -> void:
			Net.leave(false)
			show_main(), 200),
			# (for working out what went wrong: connection.log says what the connection did, with the time)
			Ui.button("Show the connection log", func() -> void: OS.shell_show_in_file_manager(ProjectSettings.globalize_path(Net.log_path())), 320)])]
	_show("together", items, 560)
	if not Net.start_listening():
		_status.text = "Can't look for games (is the game open twice?). Use the address instead."
	_refresh()
	if Settings.has_arg("find"):
		_find_test()


## Tests (--find): joins the first game that turns up, by pressing its own button in the list, the way a kid does.
## (Goat War Front's lesson: a test that calls the function behind a button doesn't notice a button that does nothing.)
func _find_test() -> void:
	for i in 300:
		await get_tree().create_timer(0.1).timeout
		if not is_inside_tree() or _page_name != "together" or not is_instance_valid(_list):
			return
		for c: Node in _list.get_children():
			if c is Button and not c.is_queued_for_deletion() and not (c as Button).disabled:
				print("ok     found a game on the list and pressed its button: %s" % (c as Button).text)
				(c as Button).pressed.emit()
				return
	print("FAILED no game turned up on the list")


func show_lobby() -> void:
	_roster = Ui.column([], 6)
	var items: Array = [Ui.label("IN THE BUNKER", 26), _roster, _gap(6)]
	if Net.is_host():
		if Net.join_code != "":
			items.append(Ui.label("JOIN CODE:  %s" % Net.join_code, 40, Ui.ACID))
		items.append(Ui.label("Friends on your Wi-Fi pick Play together, then click your bunker%s.\nYour address: %s" % [" and type this code" if Net.join_code != "" else "", ", ".join(Net.local_addresses())], 19, Ui.DIM, 560))
		var ask := CheckBox.new()
		ask.text = "Ask friends for a code"
		ask.button_pressed = Net.join_code != ""
		ask.toggled.connect(func(on: bool) -> void:
			Net.set_ask_code(on)
			show_lobby.call_deferred())
		items.append(ask)
		items.append(_difficulty_row())
		var save := Profile.read_save()
		if not save.is_empty():
			items.append(Ui.button(_continue(save), func() -> void: Net.start_game(_save_cfg(save)), 440))
		items.append(Ui.button("Start a new game", func() -> void: Net.start_game({"difficulty": Settings.difficulty, "seed": randi() % 100000, "load": false}), 440))
		items.append(Ui.button("Start after the fog (skip to rebuilding)", func() -> void: Net.start_game({"difficulty": Settings.difficulty, "seed": randi() % 100000, "load": false, "after": true}), 440))
	else:
		items.append(Ui.label("Waiting for the host to start...", 22, Ui.AMBER))
	items.append(Ui.button("Leave", func() -> void:
		Net.leave(false)
		show_together(), 200))
	_show("lobby", items, 580)
	_refresh()


func _refresh() -> void:
	if not is_inside_tree() or ui == null:
		return
	if Net.is_online() and _page_name in ["together", "main"] and not Net.is_host():
		show_lobby()
		return
	if _page_name == "together" and is_instance_valid(_list):
		for c in _list.get_children():
			c.queue_free()
		if Net.found_hosts.is_empty():
			_list.add_child(Ui.label("Looking...", 20, Ui.DIM))
		var coded := Net.need_code
		for k: String in Net.found_hosts:
			var h: Dictionary = Net.found_hosts[k]
			coded = coded or (h["code"] and h["same"])
			var b := Ui.button("%s's bunker  (%d/%d%s%s)" % [h["host"], h["players"], GD.MAX_PLAYERS, ", playing now" if h["in_game"] else "", ", needs a code" if h["code"] else ""], func() -> void:
				if h["code"] and Net._my_code() == "":
					_status.text = "That host asks for a code. It's on their screen: type it in the box, then click the bunker again."
				else:
					Net.join_game(h["ip"], h["port"]), 440)
			b.disabled = not h["same"] or h["players"] >= GD.MAX_PLAYERS
			if not h["same"]:
				b.text = "%s's bunker: a different version" % h["host"]
			_list.add_child(b)
			if not h["same"]:
				_list.add_child(Ui.label("Put the newest Fog Apocalypse on both computers.", 18, Ui.AMBER, 540))
			elif h["warned"] and not h["direct"]:
				_list.add_child(Ui.label(Net.cant_reach(), 18, Ui.AMBER, 540))
		if is_instance_valid(_code_row):
			_code_row.visible = coded
	elif _page_name == "lobby" and is_instance_valid(_roster):
		for c in _roster.get_children():
			c.queue_free()
		var i := 0
		for id: int in Net.players:
			_roster.add_child(Ui.label("%s%s" % [Net.player_name(id), "  (host)" if id == 1 else ""], 24, GD.TEAM_COLORS[i % 4].lightened(0.3)))
			i += 1


func show_settings() -> void:
	_show("settings", [Ui.settings_rows(), Ui.row([Ui.button("Back", show_main, 200), Ui.button("Credits and licences", show_licences, 300)])], 560)


## Who made what (0.9.1). Godot's licence, and those of the parts inside it, ask every game to carry their text.
func show_licences() -> void:
	var t := RichTextLabel.new()
	t.threaded = true
	t.selection_enabled = true
	t.custom_minimum_size = Vector2(940, 430)
	t.add_theme_font_size_override("normal_font_size", 15)
	t.text = Licences.ours() + "\n\n" + Licences.godot()
	var pc := PanelContainer.new()
	pc.add_child(t)
	_show("licences", [Ui.label("Credits and licences", 26, Ui.ACID), pc, Ui.button("Back to Settings", show_settings, 260)], 980)
	if Settings.arg("test") == "credits":          # (tests/run.sh credits pressed its way here)
		var ok: bool = t.text.contains("FOG APOCALYPSE") and t.text.contains("MIT License") and t.text.contains("Godot Engine contributors") and t.text.contains("FreeType") and t.text.length() > 20000
		print("%s the page has our licence, Godot's and its parts' (%d letters)" % ["ok    " if ok else "FAILED", t.text.length()])
		print("RESULT credits: %d ok, %d FAILED" % [int(ok), int(not ok)])


func show_how() -> void:
	var t := [["The fog", "It's nuclear fallout. You can't breathe it without a gas mask (G)."],
		["The door", "Open for more than 10 seconds and the fog gets in."],
		["Monsters", "White eyes: leave them alone and walk. Run at them or shoot and they turn red. At night they all hunt you."],
		["Food and water", "Search the abandoned buildings, then store it upstairs. Q eats and drinks."],
		["Raiders", "Other people who want your supplies. Shoot them before they reach your shelves. A trader carries a lantern; somebody at the window without one is a trap."],
		["Guns, ammo, armour", "Free and unlimited in the bunker. Fit silencers, scopes and infrared sights at the workbench. The knife (X) is quiet."],
		["Army rounds", "Rare ammo that hits twice as hard (B). It's also money: a trader with a lantern knocks some days. No lantern? Don't open."],
		["Traps", "Made from scrap: Noise Makers, Scare Guns, Shock Plates, land mines, motion sensors, lamps and more."],
		["Night vision and thermal", "Press V inside the bunker. Upgrade them at the workbench."],
		["If a friend goes down", "Hold E next to them with a medikit. Nobody coming? After 45 seconds you can crawl back, without your pack."],
		["Vehicles", "Find them, fix them with scrap (hold E), fill them with fuel, and fit ram bars, armour and guns at the workbench. M is the map."],
		["Intel, and the end", "Attacks leave clues. Pin them on the board to find out what happened, and where it all comes from. Then go there and finish it."]]
	var items: Array = []
	for e: Array in t:
		var h := Ui.label(e[0], 20, Ui.ACID)
		h.custom_minimum_size.x = 250
		items.append(Ui.row([h, Ui.label(e[1], 19, Ui.INK, 620)]))
	items.append(Ui.button("Back", show_main, 200))
	var pc := PanelContainer.new()
	pc.add_child(Ui.column(items, 10))
	_show("how", [pc], 900)
