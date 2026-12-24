extends "res://tests/base.gd"
## Two players, the host's side (tests/together.sh runs it with friend.gd in a second copy of the game).

var pal := 0


func run() -> void:
	clear_foes()
	game.st["hour"] = 12.0
	var came: float = await until(func() -> bool: return game._ready_peers.size() == 1, 30.0)
	check("a friend joins", came >= 0.0, "%.1f s" % came)
	if came < 0.0:
		return
	pal = game._ready_peers.keys()[0]
	var p: Node3D = game.people_nodes[pal]
	var v: Dictionary = game.vit[pal]
	check("their name shows", Net.player_name(pal) == "Pal", Net.player_name(pal))
	check("they took a gas mask", await until(func() -> bool: return v["has"], 10.0) >= 0.0)
	check("they opened the door", await until(func() -> bool: return game.st["door_open"], 10.0) >= 0.0)
	check("you see them walk outside", await until(func() -> bool: return p.global_position.z > 8.0, 15.0) >= 0.0, p.global_position)
	var m: Node3D = game.spawn_foe("stalker", Vector3(6, 0, 24))
	m.rest = 99.0
	check("they shoot a monster and it counts", await until(func() -> bool: return m.hp < m.max_hp, 15.0) >= 0.0, "hp %d" % m.hp)
	check("it goes for them", m.mode == Monster.HUNT, m.mode)
	await wait(2.0)
	clear_foes()
	v["pack"]["lure"] = 1
	v["pack"]["medikit"] = 1
	check("they put a trap down", await until(func() -> bool: return game.traps.size() == 1, 15.0) >= 0.0)
	# the host dies, the friend brings them back
	put(Vector3(1.5, 0.05, 12.0))
	game.hurt_person(game.me, 999.0, Vector3.ZERO, "a test")
	await wait(0.3)
	check("you go down, and the game goes on", game.my()["dead"] and not game.st["over"])
	check("they revive you with a medikit", await until(func() -> bool: return not game.my()["dead"], 20.0) >= 0.0, game.my()["hp"])
	check("the medikit's used up", v["pack"]["medikit"] == 0)
	# the new things: a marked spot, a torn body, a fitted gun, the cave and the ending
	check("they marked a spot", await until(func() -> bool: return game.hud._pings.has(pal), 10.0) >= 0.0)
	game.st["mods"]["rifle"] = ["silencer"]
	var killer: Monster = game.spawn_foe("stalker", p.global_position + Vector3(0, 0, 1.7))      # a stalker gets them: the death scene
	killer.mode = Monster.HUNT
	killer.angry_t = 99.0
	game.hurt_person(p, 999.0, killer.global_position, "a Stalker", 2, killer.uid)
	await wait(0.5)
	var scene: Node = game.deaths.get(pal)
	check("a stalker kills them: it stays on them and you see it happen", killer.mode == Monster.FEED and is_instance_valid(scene) and not scene.mine and scene.doll != null and p.torn_shown == 0 and not p.model.visible
		and game.vit[pal]["by"]["kind"] == "stalker", game.vit[pal]["by"])
	check("  ... with your own camera still your own", game.me.cam.position.length() < 2.0 and not is_instance_valid(game.me.death))
	check("you see them ripped apart", await until(func() -> bool: return p.torn_shown == 2 and game.gore._bodies.size() == 1, 6.0) >= 0.0)
	await wait(1.5)
	game._raise(pal)
	await wait(0.3)
	check("  ... helped up: the scene's gone and the stalker has left them", game.deaths.is_empty() and killer.mode != Monster.FEED and killer.feed_on == null, [game.deaths, killer.mode])
	game.remove_foe(killer)
	var xp0: int = game.vit[pal]["xp"]
	for k: String in ["shade", "howler", "spitter"]:          # (the friend must see the newer kinds as what they are)
		var odd: Node3D = game.spawn_foe(k, Vector3(60 + 4 * GD.MONSTER_ORDER.find(k), 0, -60))
		odd.mode = Monster.STUN
		odd.stun_t = 99.0
	game.spawn_foe("crawler", Vector3(0, 0, -40)).take_hit(500.0, 0.0, Vector3.ZERO, game.multiplayer.get_unique_id())
	check("you kill a monster: all the experience for you, half for them", game.my()["xp"] == 15 and game.vit[pal]["xp"] - xp0 == 8, [game.my()["xp"], game.vit[pal]["xp"] - xp0])
	game.st["cave"] = true
	await wait(2.5)
	game.st["mother"] = false
	await wait(1.5)
	game.win()
	check("you both win", game.st["won"])
	await wait(5.0)
	# the host keeps the game going: both are out in the clear air, and build together
	game.vit[pal]["pack"]["scrap"] = 3
	game.go_on()
	await wait(0.5)
	check("you keep going after the fog", game.st["after"] and not game.st["won"] and game.me.cam.current and not game.me.busy and not game.has_node("Finale"))
	game.st["scrap"] = 8
	put((GD.site(GD.project("garden"))[0] as Vector3) + Vector3(0, 0.05, 1.2))
	await wait(0.3)
	for i in 8:
		game.do("build", "garden")
	check("you plant the garden", game.built("garden"))
	check("their scrap goes into the well", await until(func() -> bool: return int(game.st["built"].get("well", 0)) == 3 and game.vit[pal]["pack"]["scrap"] == 0, 20.0) >= 0.0, game.st["built"])
	await wait(1.0)
	check("they leave and the game goes on", await until(func() -> bool: return game.people_nodes.size() == 1, 40.0) >= 0.0 and game.vit.size() == 1)
