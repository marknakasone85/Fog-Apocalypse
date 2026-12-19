extends "res://tests/base.gd"
## Abandoned buildings, supplies, the medikit, saving and loading.

func run() -> void:
	var v: Dictionary = game.my()
	var st: Dictionary = game.st
	clear_foes()
	while not game.world.all_paths():
		await get_tree().physics_frame
	await wait(0.5)
	check("there are abandoned buildings to search", GD.PLACES.size() == 24 and game.world.containers.size() > 40, game.world.containers.size())
	# every cupboard can be walked to from the bunker, and reached
	var lost: Array = []
	var walled: Array = []
	for i in game.world.containers.size():
		var c: Dictionary = game.world.containers[i]
		var at := Vector3(c["pos"].x, 0, c["pos"].z)
		var path: PackedVector3Array = game.find_path(Vector3(0, 0, 8), at)
		if path.is_empty() or Vector2(path[-1].x - at.x, path[-1].z - at.z).length() > 1.7:
			lost.append("%s/%s" % [c["place"], c["kind"]])
			continue
		put(path[-1] + Vector3(0, 0.05, 0))
		look_at(c["pos"])
		await get_tree().physics_frame
		await get_tree().process_frame
		await get_tree().process_frame
		if game.me.target.get("kind", "") != "search":
			walled.append("%s/%s" % [c["place"], c["kind"]])
	check("you can get to every one of them", lost.is_empty(), lost)
	check("and open every one of them", walled.is_empty(), walled)
	# the Old House has masks
	v["has"] = false
	for i in game.world.containers.size():
		if not (game.world.containers[i]["fixed"] as Dictionary).is_empty():
			put(game.world.containers[i]["pos"] * Vector3(1, 0, 1) + Vector3(0, 0.05, 0))
			game.do("search", i)
	check("gas masks in the Old House", v["has"] and v["pack"]["mask"] == 1, v["pack"])
	var got := {"food": 0, "water": 0, "scrap": 0, "medikit": 0}
	for i in game.world.containers.size():
		put(game.world.containers[i]["pos"] * Vector3(1, 0, 1) + Vector3(0, 0.05, 0))
		game.do("search", i)
		for k: String in got:
			got[k] += v["pack"][k]
			v["pack"][k] = 0
	check("food, water and supplies in the buildings", got["food"] > 15 and got["water"] > 10 and got["scrap"] > 30 and got["medikit"] >= 3, got)
	check("a piece of intel in each of the 14 far places", st["papers"].size() == 14 and game.world.containers.filter(func(c: Dictionary) -> bool: return c["far"]).size() > 40, st["papers"].size())
	check("a searched cupboard stays empty", game.empty.size() == game.world.containers.size())
	# death, and the medikit
	put(Vector3(0, 0.05, 0))
	fresh()
	v["pack"]["medikit"] = 1
	game.hurt_person(game.me, 999.0, Vector3.ZERO, "a test")
	await wait(1.0)
	check("you can die", v["dead"])
	await wait(6.0)
	check("with a medikit it isn't over", not st["over"])
	Input.action_press("use")
	await wait(0.1)
	Input.action_release("use")
	await wait(0.2)
	check("the medikit gets you back up", not v["dead"] and v["hp"] > 30.0 and v["pack"]["medikit"] == 0, v["hp"])
	# saving and loading
	st["food"] = 17
	st["day"] = 4
	v["pack"]["scrap"] = 9
	game.add_trap("turret", Vector3(2, 0, 8), 1.0)
	game._save()
	var s := Profile.read_save()
	st["food"] = 0
	v["pack"]["scrap"] = 0
	game.traps.clear()
	game._load_save()
	game._merge_vitals(v, game._loaded_packs[game._pids[1]])
	check("saving and loading", st["food"] == 17 and st["day"] == 4 and v["pack"]["scrap"] == 9 and game.traps.size() == 1, s.keys())
	fresh()
	game.hurt_person(game.me, 999.0, Vector3.ZERO, "a test")
	var over: float = await until(func() -> bool: return st["over"], 8.0)
	check("no medikit: the game's over", over > 0.0 and game.hud.panel_kind == "over")
