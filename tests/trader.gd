extends "res://tests/base.gd"
## Somebody's knocking.
const Trader := preload("res://scripts/game/trader.gd")


func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	var pack: Dictionary = v["pack"]
	st["hour"] = 9.0
	clear_foes()
	put(Vector3(-3.0, 0.05, 3.3))
	var t: Node3D = game.send_trader(false)
	var here: float = await until(func() -> bool: return t.mode == Trader.WAIT, 55.0)
	check("a trader walks up and knocks", here > 0.0, "%.0f s" % here)
	await wait(0.3)
	check("with a lantern", t.has_node("Lantern"))
	look_at(t.global_position + Vector3(0, 1.45, 0))
	await wait(0.2)
	check("E through the window: trade", game.me.target.get("kind", "") == "trade", game.me.target)
	Input.action_press("use")
	await wait(0.1)
	Input.action_release("use")
	await wait(0.2)
	check("the trade window opens", game.hud.panel_kind == "trade")
	pack["mil"] = 25
	pack["food"] = 1
	game.do("buy", 0)
	check("buy a medikit with army rounds", pack["medikit"] == 1 and pack["mil"] == 5, pack["mil"])
	game.do("buy", 4)
	check("no money, no deal", pack["intel"] == 0)
	game.do("sell", 0)
	check("sell some food", pack["food"] == 0 and pack["mil"] == 7, pack["mil"])
	game.hud.close_panel()
	t.take_hit(999.0, 0.0, Vector3.ZERO, 1)
	check("a real trader can't be shot dead, and nobody stays away for it", not t.is_down() and is_equal_approx(t.hp, t.max_hp) and st["no_trader"] == 0 and game.bags.is_empty(), [t.hp, st["no_trader"]])
	check("  ... and you're told not to", game.hud._msgs.any(func(m: Array) -> bool: return str(m[0]).begins_with("DON'T SHOOT")), game.hud._msgs)
	clear_foes()
	for b: int in game.bags.keys():
		game.bags.erase(b)
	# the fake: no lantern from the first moment (it used to get one), and E at the window springs the trap
	st["no_trader"] = 0
	fresh()
	put(Vector3(-3.0, 0.05, 3.3))
	await get_tree().process_frame
	t = game.send_trader(true)
	await wait(0.2)
	check("a fake trader never shows a lantern", not t.has_node("Lantern"))
	t.global_position = Trader.SPOT
	t.mode = Trader.WAIT
	t._knock = 99.0
	await wait(0.3)
	look_at(t.global_position + Vector3(0, 1.45, 0))
	await wait(0.2)
	Input.action_press("use")
	await wait(0.1)
	Input.action_release("use")
	await wait(0.3)
	check("press E at a fake and it's a trap", st["raid"] > 0 and v["hp"] < 100.0 and game.hud.panel_kind != "trade", v["hp"])
	clear_foes()
	st["raid"] = 0
	fresh()
	t = game.send_trader(true)
	t.take_hit(999.0, 0.0, Vector3.ZERO, 1)
	check("shoot a fake first: no punishment, and intel in his bag", st["no_trader"] == 0 and game.bags.values().any(func(b: Dictionary) -> bool: return int(b["has"].get("intel", 0)) == 1))
	clear_foes()
	# not a trader
	put(Vector3(0, 0.05, 1.4))
	t = game.spawn_foe("trader", Trader.SPOT)
	t.fake = true
	await wait(1.0)
	check("a fake one has no lantern", not t.has_node("Lantern"))
	game.do("door")
	var turned: float = await until(func() -> bool: return st["raid"] > 0, 4.0)
	var raiders := 0
	for uid: int in game.foes:
		raiders += 1 if game.foes[uid].kind == "raider" else 0
	check("open the door to one and it's a raid", turned >= 0.0 and raiders == 3, raiders)
