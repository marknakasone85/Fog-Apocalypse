extends Node
var bad := 0

func check(what: String, ok: bool) -> void:
	bad += 0 if ok else 1
	print("%s %s" % ["ok    " if ok else "FAILED", what])


func rest(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func find(n: Node, text: String) -> Button:
	if n is Button and (n as Button).is_visible_in_tree() and text.to_lower() in (n as Button).text.to_lower():
		return n
	for c in n.get_children():
		var b := find(c, text)
		if b:
			return b
	return null


func click(text: String) -> void:
	var b := find(get_tree().root, text)
	check("there's a button: " + text, b != null)
	if b:
		b.pressed.emit()
	await rest(0.3)


## A scene with this name, loaded and going.
func until_scene(n: String) -> Node:
	for i in 200:
		var s := get_tree().current_scene
		if s and s.name == n and s.is_node_ready():
			await rest(0.4)
			return s
		await rest(0.05)
	return null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	check("the menu opens", await until_scene("Menu") != null)
	for p: String in ["How to play", "Back", "Settings", "Back", "New game", "Start"]:
		await click(p)
	var g := await until_scene("Game")
	check("a new game starts", g != null and g.me != null)
	g.hud.open_pause()
	await rest(0.3)
	var h: float = g.st["hour"]
	await rest(0.4)
	check("pausing stops the clock on your own", get_tree().paused and g.st["hour"] == h)
	await click("Back to the game")
	check("and it goes on", not get_tree().paused)
	g.hud.open_pause()
	await click("What the buttons do")
	check("the menu lists every button, on foot and in a vehicle", g.hud.panel_kind == "keys" and get_tree().paused and g.hud.keys(false, true).size() > 20 and g.hud.keys(true, true).size() > 10)
	var missing: Array = []
	var all := str(g.hud.keys(false, true)) + str(g.hud.keys(true, true))
	for k: String in ["W A S D", "Shift", "Space", "Click", "Right click", "1 to 0, wheel", "E", "R", "G", "F", "V", "Q", "T", "X", "Z", "N", "B", "Y", "Tab", "M", "C", "H", "Esc"]:
		if not all.contains('"%s"' % k):
			missing.append(k)
	check("with none left out %s" % str(missing), missing.is_empty())
	var tick := find(get_tree().root, "Keep the buttons on the screen") as CheckBox
	var was: bool = Settings.show_help
	check("there's a tick for keeping them on the screen", tick != null and tick.button_pressed == was)
	if tick:
		tick.button_pressed = not was
		check("which hides the list, or shows it", Settings.show_help != was)
		tick.button_pressed = was
	await click("Back")
	check("Back is the menu again, with ticks for the buttons and for the map", g.hud.panel_kind == "pause" and find(get_tree().root, "Show the buttons") != null and find(get_tree().root, "Show the map and scanner") != null)
	await click("Back to the game")
	check("and then the game", not get_tree().paused and g.hud.panel == null)
	g.hud.open_bench()
	await click("Noise Maker")
	check("the workbench makes a trap", g.my()["pack"]["lure"] == 1)
	await click("Close")
	g._morning()
	await rest(0.2)
	g.hud.open_pause()
	await click("Leave the game")
	check("back to the menu", await until_scene("Menu") != null)
	await click("Continue")
	g = await until_scene("Game")
	check("the saved game carries on", g != null and g.st["day"] == 2 and g.my()["pack"]["lure"] == 1)
	g.hurt_person(g.me, 999.0, Vector3.ZERO, "a test")
	g.hurt_person(g.me, 999.0, Vector3.ZERO, "a test")
	for i in 120:
		if g.hud.panel_kind == "over":
			break
		await rest(0.1)
	await click("Try again")
	await rest(1.0)
	g = await until_scene("Game")
	check("try again after game over", g != null and not g.st["over"] and not g.my()["dead"])
	Net.leave()
	await until_scene("Menu")
	await click("Play together")
	await click("Open my bunker")
	check("hosting works", Net.is_host())
	await click("Start a new game")
	g = await until_scene("Game")
	check("a hosted game starts", g != null and g.me != null and Net.is_host())
	print("RESULT flow: %d FAILED" % bad)
	Settings.quit_game()
