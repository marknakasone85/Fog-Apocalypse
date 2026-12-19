extends "res://tests/base.gd"
## People with guns who come for your loot.

func run() -> void:
	var v: Dictionary = game.my()
	var st: Dictionary = game.st
	v["has"] = true
	v["on"] = true
	clear_foes()
	st["hour"] = 10.0
	st["food"] = 10
	st["water"] = 10
	game._spawn_t = 9999.0
	# nobody stops them: you're far away
	put(Vector3(-100, 0.05, -100))
	game.start_raid(2)
	var at_door: float = await until(func() -> bool: return st["door_hp"] < GD.DOOR_HP, 60.0)
	check("raiders come and try to break in", at_door > 0.0, "%.0f s" % at_door)
	st["door_hp"] = minf(st["door_hp"], 8.0)
	var stole: float = await until(func() -> bool: return st["food"] < 10, 45.0)
	check("they steal your food and water", stole > 0.0, "%.0f s, food %d water %d" % [stole, st["food"], st["water"]])
	# shoot the one with the loot
	var thief: Node3D = null
	for uid: int in game.foes:
		if game.foes[uid].kind == "raider" and game.foes[uid].carrying():
			thief = game.foes[uid]
	check("one is carrying it", thief != null)
	if thief:
		var had: int = thief.loot["food"]
		thief.take_hit(999.0, 0.0, Vector3.ZERO, 1)
		await wait(0.2)
		var bag: Dictionary = game.bags.values()[0] if game.bags.size() > 0 else {}
		check("shoot him and he drops it", not bag.is_empty() and bag["has"]["food"] >= had, bag.get("has", {}))
		put(bag["pos"] + Vector3(0.5, 0.1, 0))
		game.do("bag", bag["id"])
		check("and you can pick it up", v["pack"]["food"] >= mini(had, 1), v["pack"])
	# they shoot back
	clear_foes()
	fresh()
	st["raid"] = 0
	put(Vector3(0, 0.05, 30))
	var r: Node3D = game.spawn_foe("raider", Vector3(16, 0, 22))
	var hurt: float = await until(func() -> bool: return v["hp"] < 100.0, 25.0)
	check("they shoot at you", hurt > 0.0, "%.1f s" % hurt)
	# and you can shoot them, with the real gun
	game.me.take_gun("rifle")
	await wait(0.5)
	Input.action_press("fire")
	var killed := -1.0
	for i in 60 * 8:
		fresh()
		look_at(r.global_position + Vector3(0, 1.2, 0))
		await get_tree().physics_frame
		if r.mode == Raider.DOWN:
			killed = i / 60.0
			break
	Input.action_release("fire")
	check("you can shoot them", killed >= 0.0, "%.1f s" % killed)
