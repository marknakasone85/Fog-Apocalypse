extends "res://tests/base.gd"
## Two players, the friend's side: everything here goes over the network.

func run() -> void:
	var me: Node3D = game.me
	check("you're in, and you see the host", await until(func() -> bool: return game.people_nodes.size() == 2 and game.vit.size() == 2, 10.0) >= 0.0)
	check("the same day and time", absf(game.st["hour"] - 12.0) < 0.5, game.st["hour"])
	put(Vector3(1.6, 0.05, 2.6))
	await wait(0.5)
	game.do("masks")
	check("you get a mask", await until(func() -> bool: return game.my()["has"], 3.0) >= 0.0)
	game.do("mask")
	game.do("door")
	check("the door opens", await until(func() -> bool: return game.way_in(), 4.0) >= 0.0)
	me.take_gun("rifle")
	put(Vector3(0, 0.05, 3.0))
	me.yaw = PI
	me.pitch = 0.0
	Input.action_press("forward")
	await until(func() -> bool: return me.global_position.z > 11.0, 6.0)
	Input.action_release("forward")
	check("you see the monster too", await until(func() -> bool: return game.foes.size() == 1, 8.0) >= 0.0)
	await wait(0.8)
	var m: Node3D = game.foes.values()[0]
	check("in the same place", m.global_position.distance_to(Vector3(6, 0, 24)) < 1.5, m.global_position)
	look_at(m.global_position + Vector3(0, 1.4, 0))
	await wait(0.1)
	Input.action_press("fire")
	await wait(0.3)
	Input.action_release("fire")
	check("its eyes turn red", await until(func() -> bool: return is_instance_valid(m) and m.mode == Monster.HUNT, 3.0) >= 0.0)
	check("you get the trap", await until(func() -> bool: return game.my()["pack"]["lure"] == 1, 8.0) >= 0.0)
	me.choose(2)
	look_at(me.global_position + Vector3(0, 0, 2.0))
	await wait(0.8)
	Input.action_press("fire")
	await wait(0.1)
	Input.action_release("fire")
	check("and put it down", await until(func() -> bool: return game.traps.size() == 1, 4.0) >= 0.0)
	check("the host goes down", await until(func() -> bool: return game.vit[1]["dead"], 10.0) >= 0.0)
	await wait(0.6)
	put(game.people_nodes[1].global_position + Vector3(-1.2, 0.05, 0))
	await wait(0.4)
	look_at(game.people_nodes[1].global_position + Vector3(0, 0.3, 0))
	await wait(0.2)
	check("E says revive", game.me.target.get("kind", "") == "revive", game.me.target)
	Input.action_press("use")
	var up: float = await until(func() -> bool: return not game.vit[1]["dead"], 8.0)
	Input.action_release("use")
	check("hold E and they're back up", up > 2.0, "%.1f s" % up)
	game.do("ping", Vector3(4, 0, 20))
	check("your gun gets the host's silencer", await until(func() -> bool: return me.gun() == "rifle" and game.gun_stats("rifle").get("quiet", false) or not game.st["mods"].is_empty(), 6.0) >= 0.0)
	check("a stalker kills you: you see its face through your own eyes", await until(func() -> bool: return is_instance_valid(me.death) and me.death._own_eyes() and me.death.t > 0.5, 8.0) >= 0.0)
	var took: Node3D = me.death.foe if is_instance_valid(me.death) else null
	check("  ... it's the one the host says, and it's busy with you", took != null and took.kind == "stalker" and took.mode == Monster.FEED and int(game.my()["by"]["uid"]) == took.uid and game.death_of(took.uid) == me.death,
		game.my().get("by"))
	check("you're ripped apart, and you see it", await until(func() -> bool: return me.torn_shown == 2 and game.gore._bodies.size() >= 1, 8.0) >= 0.0)
	check("  ... from outside by then", is_instance_valid(me.death) and not me.death._own_eyes() and me.cam.global_position.distance_to(me.global_position) > 1.5)
	check("and put back together", await until(func() -> bool: return not game.my()["dead"] and me.torn_shown == 0, 6.0) >= 0.0)
	check("the cave's open for you too, with the Mother in it", await until(func() -> bool: return game.world.cave.plug == null and game.foes.values().any(func(f: Node) -> bool: return f.kind == "mother"), 6.0) >= 0.0)
	check("the lab opens", await until(func() -> bool: return game.world.cave.curtain == null, 6.0) >= 0.0)
	var kinds := {}
	for f: Node3D in game.foes.values():
		if GD.MONSTERS.has(f.kind):
			kinds[f.kind] = f.model != null and f.model.get_meta("parts")["look"] == f.kind
	check("the newer monsters are what they are on your computer too", kinds.get("shade", false) and kinds.get("howler", false) and kinds.get("spitter", false), kinds)
	check("the host's kill gave you experience too", await until(func() -> bool: return int(game.my().get("xp", 0)) >= 8, 6.0) >= 0.0, game.my().get("xp", 0))
	check("you see the ending", await until(func() -> bool: return game.has_node("Finale") and game.get_node("Finale").cam != null, 8.0) >= 0.0)
	check("the host keeps going: you're out of the pictures, in clear air, mask off", await until(func() -> bool: return game.st["after"] and not game.has_node("Finale") and me.cam.current and not me.busy and game.world.clear >= 1.0 and not game.my()["on"] and not me.inside(), 12.0) >= 0.0, [game.st["after"], game.has_node("Finale"), me.busy])
	check("you see the garden the host planted", await until(func() -> bool: return game.rebuild.get_node_or_null("garden/Garden") != null, 10.0) >= 0.0)
	check("  ... and the sign for the well", game.rebuild._signs.has("well") and not game.rebuild._signs.has("home_farm"))
	put((GD.site(GD.project("well"))[0] as Vector3) + Vector3(0, 0.05, 1.2))
	await wait(0.4)
	for i in 3:
		game.do("build", "well")
	check("your scrap goes into the well, and the sign counts it", await until(func() -> bool: return int(game.st["built"].get("well", 0)) == 3 and str((game.rebuild._signs["well"][0] as Label3D).text).contains("3 of 8"), 8.0) >= 0.0, game.st["built"])
	await wait(2.0)
