extends "res://tests/base.gd"
## The workbench, the Noise Maker, the Scare Gun, the Shock Plate, night vision and thermal.

func run() -> void:
	var v: Dictionary = game.my()
	var st: Dictionary = game.st
	clear_foes()
	st["scrap"] = 0
	put(Vector3(3.2, 0.05, -1.5))
	game.do("make", "lure")
	check("no scrap, no trap", v["pack"]["lure"] == 0)
	v["pack"]["scrap"] = 30
	game.do("bench")
	check("scrap goes on the workbench", st["scrap"] == 30 and v["pack"]["scrap"] == 0)
	for k: String in GD.TRAP_ORDER:
		game.do("make", k)
	check("make all three traps", v["pack"]["lure"] == 1 and v["pack"]["turret"] == 1 and v["pack"]["shock"] == 1, st["scrap"])
	# put one down with the real controls, inside
	game.me.choose(4)
	put(Vector3(1.0, 0.05, 1.5))
	look_at(Vector3(0.4, 0.0, -0.4))
	await wait(0.6)
	Input.action_press("fire")
	await wait(0.1)
	Input.action_release("fire")
	await wait(0.2)
	check("put a trap down inside the bunker", game.traps.size() == 1 and v["pack"]["shock"] == 0, game.traps.size())
	var shock: Dictionary = game.traps.values()[0]
	var r: Node3D = game.spawn_foe("stalker", shock["pos"] + Vector3(0, 0, 0.2))
	r.mode = Monster.HUNT
	r.angry_t = 99.0
	await wait(0.3)
	check("the Shock Plate zaps what steps on it", r.hp < r.max_hp and r.mode == Monster.STUN, "hp %d mode %d" % [r.hp, r.mode])
	# the Noise Maker, at night, outside
	clear_foes()
	v["has"] = true
	v["on"] = true
	st["hour"] = 22.0
	put(Vector3(0, 0.05, 0))
	var m: Node3D = game.spawn_foe("stalker", Vector3(-30, 0, -10))
	m.mode = Monster.HUNT
	game.add_trap("lure", Vector3(-32, 0, -32), 0.0)
	var lured: float = await until(func() -> bool: return m.mode == Monster.LURED and m.global_position.distance_to(Vector3(-32, 0, -32)) < 4.0, 20.0)
	check("the Noise Maker pulls a hunting monster to it", lured > 0.0, "%.1f s" % lured)
	# the Scare Gun
	clear_foes()
	for id: int in game.traps.keys():
		game.traps[id]["on"] = 0.0
	game.add_trap("turret", Vector3(0, 0, 9), 0.0)
	m = game.spawn_foe("stalker", Vector3(6, 0, 26))
	m.mode = Monster.HUNT
	var ran: float = await until(func() -> bool: return m.mode == Monster.FLEE, 15.0)
	check("the Scare Gun shoots it and scares it off", ran > 0.0 and m.hp < m.max_hp, "%.1f s, hp %d" % [ran, m.hp])
	# calm ones are left alone
	clear_foes()
	st["hour"] = 12.0
	m = game.spawn_foe("stalker", Vector3(5, 0, 24))
	m.rest = 99.0
	await wait(3.0)
	check("by day it doesn't shoot calm ones", m.mode == Monster.CALM and m.hp == m.max_hp)
	# night vision and thermal
	put(Vector3(-3.0, 0.05, 3.0))
	await wait(0.2)
	game.me._next_vision()
	check("night vision works in the bunker", game.me.vision == 1)
	game.me._next_vision()
	await wait(0.2)
	check("thermal shows warm bodies", game.me.vision == 2 and m.hot)
	put(Vector3(0, 0.05, 14))
	await wait(0.2)
	check("level 1 doesn't work outside", game.me.vision == 0)
	put(Vector3(3.2, 0.05, -1.5))
	st["scrap"] = 40
	game.do("make", "vision")
	game.do("make", "vision")
	check("they can be upgraded twice", st["vision"] == 3, st["scrap"])
	put(Vector3(0, 0.05, 14))
	await wait(0.2)
	game.me._next_vision()
	await wait(0.2)
	check("level 3 goggles work outside", game.me.vision == 1)
