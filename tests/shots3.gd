extends "res://tests/shots.gd"
## Pictures of the gear: the gun wall, the workbench, the trader, lights, sensors, the flamethrower.
const Trader := preload("res://scripts/game/trader.gd")


func run() -> void:
	var v: Dictionary = game.my()
	var st: Dictionary = game.st
	clear_foes()
	st["flamer"] = true
	st["scrap"] = 60
	st["intel"] = 4
	v["pack"].merge({"mil": 42, "flare": 5, "mine": 2, "sensor": 1, "lamp": 2, "fire": 2, "medikit": 1}, true)
	if want("wall"):
		at(Vector3(-2.6, 0.05, 1.1), Vector3(-5, 1.6, 1.1), 10.0)
		await snap("wall", 1.2)
	game.me.take_gun("rifle")
	for m: String in GD.MOD_ORDER:
		if m != "scope":
			game.do("mod", ["rifle", m])
	if want("guns"):
		put(Vector3(3.2, 0.05, -1.5))
		st["mods"]["rifle"] = ["silencer", "laser"]
		game.hud.open_bench("Guns")
		await snap("guns")
		game.hud.close_panel()
		st["mods"]["rifle"] = ["silencer", "mag", "laser", "barrel", "infrared"]
	if want("trader"):
		at(Vector3(-3.0, 0.05, 3.1), Vector3(-3.0, 1.35, 6), 11.0)
		var t := game.spawn_foe("trader", Trader.SPOT) as Node3D
		t.mode = Trader.WAIT
		t._knock = 99.0
		t.yaw = 0.0
		await snap("trader", 1.4)
		game.hud.open_trade(t.uid)
		await snap("trade", 0.4)
		game.hud.close_panel()
		clear_foes()
	v["has"] = true
	v["on"] = true
	if want("guts"):
		at(Vector3(3.2, 0.05, 23.0), Vector3(3.0, 0.1, 20.9), 12.0)
		for e: Array in [[Vector3(2.1, 0, 20.6), 1], [Vector3(4.3, 0, 20.4), 2]]:
			var r := foe("raider", e[0], 0)
			r.take_hit(400.0, 0.0, e[0] + Vector3(0, 0, -2), 0, e[1])
		game.me.blood = 0.7
		game.hud.visible = false
		await snap("guts", 2.8)
		game.hud.visible = true
		clear_foes()
	if want("corpse"):
		at(Vector3(27 + 1.2, 0.05, 35 - 3.4), Vector3(27 + 2.2, 0.1, 35 - 2.2), 12.0)
		await snap("corpse", 1.2)
	if want("lights"):
		at(Vector3(6.5, 0.05, 15.5), Vector3(0, 1.0, 9), 22.0)
		game.add_trap("lamp", Vector3(-1.6, 0, 7.6), PI * 1.15)
		game.add_trap("sensor", Vector3(2.4, 0, 10.5), 0.0)
		game.add_trap("mine", Vector3(3.4, 0, 12.0), 0.0)
		game.fx.flare(Vector3(-2.5, 0, 12.5), 40.0)
		for e: Array in [["stalker", Vector3(-9, 0, 17)], ["crawler", Vector3(-12, 0, 8)]]:
			var f := foe(e[0], e[1], Monster.HUNT)
		await snap("lights", 1.2)
		clear_foes()
		for id: int in game.traps.keys():
			game.traps[id]["node"].queue_free()
			game.traps.erase(id)
	if want("flamer"):
		at(Vector3(3, 0.05, 14.0), Vector3(4.6, 1.3, 20), 21.5)
		game.me.take_gun("flamer")
		foe("stalker", Vector3(4.4, 0, 19.0), Monster.STUN).stun_t = 99.0
		await get_tree().create_timer(0.5).timeout
		Input.action_press("fire")
		await snap("flamer", 0.7)
		Input.action_release("fire")
		clear_foes()
	if want("smashed"):
		at(Vector3(-6, 0.05, 22.0), Vector3(-20, 1.8, 34), 14.0)
		game.me.take_gun("revolver")
		v["glass"] = 25.0
		game.me.dust = 0.8
		game.me.blood = 0.8
		await snap("smashed", 1.0)
