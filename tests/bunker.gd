extends "res://tests/base.gd"
## The door, the fog, the mask, the free guns, food and water.

func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	check("you start inside the bunker", game.me.inside())
	check("two windows, one door", game.world.bunker.shutters.size() == 2 and game.world.bunker.door != null)
	# the door and the 10 seconds
	put(Vector3(0, 0.05, 2.6))
	game.do("door")
	await wait(1.0)
	check("the door opens", game.way_in())
	await wait(8.0)
	check("9 s open: no fog yet", st["fog"] == 0.0, st["door_t"])
	await wait(2.5)
	check("over 10 s open: the fog gets in", st["fog"] > 0.0, st["fog"])
	await wait(4.0)
	var hp: float = v["hp"]
	await wait(2.0)
	check("fog in the bunker hurts without a mask", v["hp"] < hp, v["hp"])
	game.do("door")
	await wait(1.0)
	check("the door shuts", not game.way_in())
	var took: float = await until(func() -> bool: return st["fog"] == 0.0, 30.0)
	check("the air clears once it's shut", took > 0.0, "%.1f s" % took)
	# the mask
	fresh()
	game.do("masks")
	check("there's a gas mask on the hook", v["has"])
	put(Vector3(0, 0.05, 12.0))
	await wait(3.0)
	check("outside without a mask hurts", v["hp"] < 92.0, v["hp"])
	game.do("mask")
	hp = v["hp"]
	await wait(5.0)
	check("with the mask on you can breathe in the fog", v["on"] and v["hp"] >= hp, v["hp"])
	# guns, ammo and armour never run out
	put(Vector3(-3.4, 0.05, 1.0))
	fresh()
	for g: String in GD.GUN_ORDER:
		game.me.take_gun(g)
	check("you can take every gun, again and again", game.me.guns[0] != "" and game.me.guns[1] != "", game.me.guns)
	var all_free := true
	for i in 30:
		game.me.spare[game.me.gun()] = 0
		game.me.refill()
		all_free = all_free and game.me.spare[game.me.gun()] > 0
		v["armor"] = 0.0
		game.do("armor")
		all_free = all_free and v["armor"] == GD.ARMOR
	check("ammo and armour never run out", all_free)
	# really fire one, through the front window
	put(Vector3(-3.0, 0.05, 3.2))
	game.me.yaw = PI
	game.me.pitch = 0.0
	await wait(0.6)
	var left: int = game.me.mags[game.me.gun()]
	Input.action_press("fire")
	await wait(0.4)
	Input.action_release("fire")
	check("the gun fires", game.me.mags[game.me.gun()] < left)
	game.me.mags[game.me.gun()] = 0
	Input.action_press("fire")
	await wait(4.6)
	Input.action_release("fire")
	check("an empty gun reloads by itself", game.me.mags[game.me.gun()] > 0, game.me.mags)
	check("you can shoot out of the window", game.clear_line(game.me.cam.global_position, Vector3(-3.0, 1.6, 25.0)))
	game.do("shutter", 0)
	await wait(0.6)
	check("the shutter closes the window", not game.clear_line(Vector3(-3.0, 1.6, 3.2), Vector3(-3.0, 1.6, 25.0)))
	game.do("shutter", 0)
	# upstairs: walk up the stairs with the real controls
	put(Vector3(2.6, 0.05, -3.2))
	game.me.yaw = PI * 0.5
	Input.action_press("forward")
	var up: float = await until(func() -> bool: return game.me.global_position.y > 3.1, 6.0)
	Input.action_release("forward")
	check("you can walk upstairs", up > 0.0, game.me.global_position)
	put(Vector3(3.4, 3.3, 0.6))
	v["pack"]["food"] = 3
	v["pack"]["water"] = 2
	var f: int = st["food"]
	var w: int = st["water"]
	game.do("food")
	game.do("water")
	check("food and water are stored upstairs", st["food"] == f + 3 and st["water"] == w + 2 and v["pack"]["food"] == 0)
	v["food"] = 20.0
	v["water"] = 20.0
	game.do("table")
	check("eating and drinking", v["food"] > 55.0 and v["water"] > 55.0 and st["food"] == f + 2)
	v["food"] = 0.0
	v["water"] = 0.0
	hp = v["hp"]
	await wait(3.0)
	check("no food or water: you get weaker", v["hp"] < hp, v["hp"])
	# the door can be beaten down, and fixed
	fresh()
	put(Vector3(0, 0.05, 2.6))
	for i in 80:
		game.hurt_door(5.0, false)
	await wait(0.6)
	check("a battered door breaks", st["broken"] and game.way_in())
	for i in 20:
		game.do("fix")
	await wait(0.5)
	check("and can be fixed", not st["broken"] and not game.way_in())
