extends "res://tests/base.gd"
## The Metro things: more guns, mods, army rounds, the knife, flares, the torch, mines, sensors, lamps, the radio, the mask.

func tap(action: String, hold := 0.08) -> void:
	Input.action_press(action)
	await wait(hold)
	Input.action_release(action)
	await wait(0.05)


func calm_one(at: Vector3) -> Node3D:
	clear_foes()
	var m: Node3D = game.spawn_foe("stalker", at)
	m.rest = 99.0
	return m


func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	var pack: Dictionary = v["pack"]
	var me: Node3D = game.me
	v["has"] = true
	v["on"] = true
	st["hour"] = 12.0
	clear_foes()
	# the wall, and mods
	put(Vector3(-3.4, 0.05, 1.0))
	for g: String in ["pistol", "revolver", "crossbow"]:
		me.take_gun(g)
		check("take the %s" % GD.GUNS[g]["name"], me.gun() == g)
	me.take_gun("flamer")
	check("the Flamethrower has to be built first", me.gun() != "flamer")
	st["scrap"] = 100
	game.do("make", "plasma")
	me.take_gun("plasma")
	check("the Plasma Rifle needs more intel than that", not st["plasma"] and me.gun() != "plasma")
	var had_intel: int = st["intel"]
	st["intel"] = 9
	game.do("make", "plasma")
	me.take_gun("plasma")
	check("with the lab's drawings you can build it", st["plasma"] and me.gun() == "plasma" and st["scrap"] == 100 - GD.PLASMA_COST, st["scrap"])
	var pm: Node3D = calm_one(Vector3(0, 0, 24))
	pm.hp = 60.0
	put(Vector3(0, 0.05, 14))
	look_at(pm.global_position + Vector3(0, 1.2, 0))
	await wait(0.7)
	await tap("fire")
	await wait(0.3)
	check("what it hits melts away", pm.mode == Monster.MELT and pm.end == 0 and game.gore._beasts.is_empty(), [pm.mode, pm.end])
	clear_foes()
	st["intel"] = had_intel
	st["intel"] = 3
	st["scrap"] = 200
	put(Vector3(3.2, 0.05, -1.5))
	game.do("make", "flamer")
	me.take_gun("flamer")
	check("build it, and it's on the wall", me.gun() == "flamer")
	me.take_gun("rifle")
	var was: Dictionary = game.gun_stats("rifle")
	for m: String in GD.MOD_ORDER:
		game.do("mod", ["rifle", m])
	var now: Dictionary = game.gun_stats("rifle")
	check("fit all six things to the rifle", (st["mods"]["rifle"] as Array).size() == 6 and now["quiet"] and now["zoom"] > 2.5 and now["mag"] > was["mag"] and now["dmg"] > was["dmg"] and now["spread"] < was["spread"], now["mag"])
	await wait(0.3)
	check("they're on the gun in your hands", int(me._gun_node.get_meta("mods")) == 6)
	me.refill()
	check("the bigger magazine fills up", me.mags["rifle"] == 48, me.mags["rifle"])
	# the infrared sight, outside
	var m := calm_one(Vector3(0, 0, 40))
	put(Vector3(0, 0.05, 12))
	look_at(Vector3(6, 1.5, 40))
	Input.action_press("aim")
	await wait(0.6)
	check("the infrared sight works outside", me.vision == 0 and me.seeing() == 2 and m.hot)
	Input.action_release("aim")
	await wait(0.4)
	# quiet and loud
	m = calm_one(Vector3(0, 0, 34))
	var pal: Node3D = game.spawn_foe("stalker", Vector3(7, 0, 34))
	pal.rest = 99.0
	look_at(m.global_position + Vector3(0, 1.6, 0))
	await wait(0.1)
	await tap("fire", 0.05)
	check("silenced: the one you hit attacks, the others don't notice", m.mode == Monster.HUNT and pal.mode == Monster.CALM, "%d %d" % [m.mode, pal.mode])
	me.take_gun("revolver")
	await wait(0.5)
	m = calm_one(Vector3(-26, 0, 14))
	look_at(Vector3(20, 30, 20))
	await wait(0.1)
	await tap("fire")
	await wait(0.3)
	check("a loud gun brings calm ones over for a look", m.mode == Monster.CALM and m.goal.distance_to(me.global_position) < 9.0, m.goal.distance_to(me.global_position))
	# loud and close: orange, then red
	me.take_gun("revolver")
	me.refill()
	await wait(0.5)
	m = calm_one(Vector3(0, 0, 24))
	look_at(Vector3(30, 30, 12))
	await wait(0.1)
	await tap("fire")
	await wait(0.3)
	check("a loud shot close to a calm one: its eyes go orange", m.mode == Monster.WARN, m.mode)
	for k in 2:
		await wait(0.55)
		await tap("fire")
	await wait(0.3)
	check("the third shot and it attacks", m.mode == Monster.HUNT, m.mode)
	clear_foes()
	await wait(0.6)
	# army rounds
	pack["mil"] = 5
	m = calm_one(Vector3(0, 0, 24))
	me._wait = 0.0
	look_at(m.global_position + Vector3(0, 1.2, 0))
	await tap("ammo")
	await tap("fire")
	check("an army round hits twice as hard, and it's spent", pack["mil"] == 4 and m.max_hp - m.hp > 130.0, "%d damage" % (m.max_hp - m.hp))
	me.mil_on = false
	# the knife
	m = calm_one(Vector3(0, 0, 14.2))
	look_at(m.global_position + Vector3(0, 1.4, 0))
	await wait(0.1)
	await tap("knife")
	await wait(0.2)
	check("a knife kills a calm one in one go", m.hp <= 0.0, m.hp)
	# the flamethrower
	m = calm_one(Vector3(0, 0, 17))
	m.mode = Monster.HUNT
	m.angry_t = 99.0
	me.take_gun("flamer")
	await wait(0.5)
	look_at(m.global_position + Vector3(0, 1.0, 0))
	Input.action_press("fire")
	var ran: float = await until(func() -> bool: return m.mode in [Monster.FLEE, Monster.MELT], 4.0)
	Input.action_release("fire")
	check("the Flamethrower burns them and they run", ran >= 0.0 and m.hp < m.max_hp, "%.1f s" % ran)
	clear_foes()
	# torch, flares, mask
	me.battery = 5.0
	Input.action_press("light")
	await wait(1.4)
	Input.action_release("light")
	check("hold F and the torch winds up", me.battery > 30.0 and not me.light_on, me.battery)
	await tap("light")
	check("tap F and it's on", me.light_on)
	me.light_on = false
	pack["flare"] = 2
	look_at(Vector3(0, 0, 18))
	await tap("flare")
	await wait(1.5)
	check("throw a flare", pack["flare"] == 1 and game.fx.get_children().any(func(n: Node) -> bool: return n.has_node("Light") and (n as Node3D).global_position.y < 0.4))
	me.dust = 0.9
	me.blood = 0.8
	await tap("wipe")
	await wait(0.6)
	check("wipe your mask clean", me.dust < 0.05 and me.blood < 0.05)
	game.hurt_person(me, 60.0, Vector3(0, 0, 20), "a test", 0)
	fresh()
	game.hurt_person(me, 60.0, Vector3(0, 0, 20), "a test", 0)
	fresh()
	game.hurt_person(me, 60.0, Vector3(0, 0, 20), "a test", 0)
	fresh()
	check("hits crack the glass", v["glass"] < 1.0, v["glass"])
	put(Vector3(2.2, 0.05, 2.6))
	game.do("masks")
	check("new glass at the bunker", v["glass"] == 100.0)
	# mines and sensors
	game.add_trap("mine", Vector3(10, 0, 24), 0.0)
	m = calm_one(Vector3(10, 0, 24.5))
	await wait(0.4)
	check("a calm one is safe on a mine", m.hp == m.max_hp and game.traps.size() == 1)
	m.mode = Monster.HUNT
	m.angry_t = 99.0
	await wait(0.4)
	check("an angry one isn't", m.hp <= 0.0 and game.traps.is_empty(), m.hp)
	game.add_trap("sensor", Vector3(-20, 0, 26), 0.0)
	game.add_trap("lamp", Vector3(4, 0, 9), 0.0)
	clear_foes()
	check("lamps and sensors go down", game.traps.size() == 2)
	# the map on the screen and its scanner
	put(Vector3(0, 0.05, 12))
	var near := calm_one(Vector3(10, 0, 30))          # about 21 m away
	game.spawn_foe("stalker", Vector3(90, 0, 12)).rest = 99.0          # 90 m: too far
	await wait(0.2)
	var got: Array = game.hud.scanned()
	check("the scanner picks up what's within %d m, and that it isn't hunting" % int(GD.SCAN_RANGE), got.size() == 1 and got[0][2] == false, got)
	near.mode = Monster.HUNT
	near.angry_t = 99.0
	check("  ... and when it is", game.hud.scanned().size() == 1 and game.hud.scanned()[0][2] == true)
	check("the map is on the screen", game.hud.scan.visible)
	Settings.show_scanner = false
	await wait(0.1)
	check("  ... and its tick puts it away", not game.hud.scan.visible)
	Settings.show_scanner = true
	clear_foes()
	put(Vector3(70, 0.05, 70))
	var mover := calm_one(Vector3(-22, 0, 28))        # far from me, 3 m from the motion sensor
	mover.speed_now = 1.0
	check("a motion sensor shows what moves near it on the map, however far away I am", game.hud.scanned().size() == 1)
	mover.speed_now = 0.0
	check("  ... and not what stands still", game.hud.scanned().is_empty())
	clear_foes()
	# marks, radio calls, the radio
	put(Vector3(0, 0.05, 12))
	look_at(Vector3(0, 0, 20))
	await wait(0.1)
	await tap("ping")
	check("mark a spot", game.hud._pings.has(1))
	await tap("radio")
	check("the radio list opens", game.hud.panel_kind == "say")
	await tap("slot2")
	check("and sends a message", game.hud.panel_kind == "" and str(game.hud._msgs[-1][0]).contains("Monsters"))
	put(Vector3(3.2, 0.05, 2.8))
	st["day"] = 3
	game.do("radio")
	check("the radio marks a supply drop", st["drop"] != Vector3.ZERO and game.hud.telling.size() > 0 and game.bags.size() == 1)
	var bag: Dictionary = game.bags.values()[0]
	put(bag["pos"] + Vector3(0.4, 0.1, 0))
	game.do("bag", bag["id"])
	check("and it's got good things in it", pack["mil"] >= 15 and pack["medikit"] == 1 and st["drop"] == Vector3.ZERO, pack)
