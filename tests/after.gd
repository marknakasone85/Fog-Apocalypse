extends "res://tests/base.gd"
## After the fog: the host keeps the game going from the end screen, the air is clean, the last monsters fade away
## over a few nights, and the valley gets rebuilt: garden, well, radio mast, four homes, a wall. Then the second ending.

const Trader := preload("res://scripts/game/trader.gd")
const Kit := preload("res://scripts/game/kit.gd")


func press(text: String) -> bool:
	var todo: Array = [game.hud.panel]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n == null:
			continue
		if n is Button and (n as Button).text.begins_with(text):
			(n as Button).pressed.emit()
			return true
		todo.append_array(n.get_children())
	return false


func build(pid: String) -> void:
	var pr := GD.project(pid)
	put((GD.site(pr)[0] as Vector3) + Vector3(0, 0.05, 1.2))
	await wait(0.2)
	for i in int(pr["cost"]) + 2:
		game.do("build", pid)
	await wait(0.2)


func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	v["has"] = true
	v["on"] = true
	v["pack"]["scrap"] = 0
	st["scrap"] = 0
	st["day"] = 6
	check("nothing can be built while the fog lasts", game.rebuild.targets().is_empty() and game.cant_build("garden") != "")
	game.do("build", "garden")
	check("  ... even if somebody asks", st["built"].is_empty())
	game.win()
	var end: float = await until(func() -> bool: return game.hud.panel_kind == "over", 34.0)
	check("win, and the end screen comes", end > 15.0, end)
	check("the end screen has a button to keep going, and it works", press("Keep going") and st["after"] and not st["won"], [st["after"], st["won"]])
	await wait(0.5)
	check("you're back in your own eyes, outside, with nothing in the way", game.me.cam.current and not game.me.busy and game.hud.panel == null and game.hud.visible and game.get_node_or_null("Finale") == null and not game.me.inside())
	check("it's the next morning", int(st["day"]) == 7 and absf(st["hour"] - 8.0) < 0.5 and int(st["after_day"]) == 7, [st["day"], st["hour"]])
	check("the sky is clear and has days and nights", game.world.clear >= 1.0 and game.world.cycle)
	check("the mask comes off", not v["on"])
	check("the game was saved as a game after the fog", Profile.read_save().get("st", {}).get("after", false) == true)
	v["hp"] = 80.0
	st["door_open"] = true
	put(Vector3(0, 0.05, 12))
	await wait(3.0)
	check("no mask, outside: the air doesn't hurt", v["hp"] >= 80.0 and not v["sick"], v["hp"])
	check("the door can stay open: no fog comes in", st["fog"] <= 0.0 and st["door_t"] <= 0.0)
	# what the screen says
	var a: Array = game.hud._advice(v, game.me)
	check("with no scrap the screen sends you to find some, for the garden", a[0] == "FIND SCRAP" and str(a[1]).contains("plant a garden") and a.size() == 4, a)
	v["pack"]["scrap"] = 30
	a = game.hud._advice(v, game.me)
	check("with scrap it sends you to the garden's sign", a[0] == "PLANT A GARDEN" and a.size() == 4 and (a[3] as Vector3).distance_to(GD.site(GD.project("garden"))[0]) < 0.1, a)
	# build the garden the way a player does: stand at the sign, hold E
	var at: Vector3 = GD.site(GD.project("garden"))[0]
	put(at + Vector3(0, 0.05, 1.7))
	look_at(at + Vector3(0, 1.35, 0))
	await wait(0.3)
	check("the sign can be pointed at", game.me.target.get("kind", "") == "build" and game.me.target.get("arg", "") == "garden" and str(game.me.target.get("long", "")).contains("8 more scrap"), game.me.target)
	Input.action_press("use")
	var took: float = await until(func() -> bool: return game.built("garden"), 6.0)
	Input.action_release("use")
	check("hold E and the garden gets built", took > 1.0 and took < 4.0, took)
	await wait(0.3)
	check("  ... it took 8 scrap from your pack", v["pack"]["scrap"] == 22, v["pack"]["scrap"])
	check("  ... there's a garden there now, and no sign", game.rebuild.get_node_or_null("garden/Garden") != null and not game.rebuild._signs.has("garden"))
	check("  ... and it paid experience", int(v["xp"]) >= GD.XP["build"], v["xp"])
	# the well: scrap from the bench will do, and the paths go round it
	v["pack"]["scrap"] = 0
	st["scrap"] = 8
	var straight: float = game.find_path(Vector3(-9.5, 0, -3.0), Vector3(-9.5, 0, 3.6)).size()
	await build("well")
	check("the well can be built with scrap from the bench", game.built("well") and st["scrap"] == 0, st["scrap"])
	check("  ... the paths are worked out again", await until(func() -> bool: return game.world.all_paths(), 20.0) >= 0.0)
	await wait(0.3)
	var round_it: PackedVector3Array = game.find_path(Vector3(-9.5, 0, -3.0), Vector3(-9.5, 0, 3.6))
	var clear := true
	for q: Vector3 in round_it:
		if Vector2(q.x + 9.5, q.z - 0.4).length() < 0.9:
			clear = false
	check("  ... and go round it", clear and round_it.size() >= 3 and round_it.size() >= straight, [straight, round_it])
	check("  ... and the bunker can still be walked into", game.find_path(Vector3(0, 0, 12), Bunker.PANTRY)[-1].distance_to(Bunker.PANTRY) < 1.5)
	# houses need the mast
	v["pack"]["scrap"] = 30
	check("the houses can't be mended before the mast works", not game.rebuild.targets().any(func(e: Array) -> bool: return str(e[1]).begins_with("home_")) and game.cant_build("home_farm").contains("Radio Mast"))
	await build("home_farm")
	check("  ... even standing at the door", not st["built"].has("home_farm"))
	await build("radio")
	await wait(0.3)
	check("get the mast working", game.built("radio") and game.rebuild.get_node_or_null("radio/Radio") != null)
	check("  ... and the four houses can be mended", game.rebuild.targets().filter(func(e: Array) -> bool: return str(e[1]).begins_with("home_")).size() == 4, game.rebuild.targets())
	check("  ... and every other place can be opened again", game.rebuild.targets().filter(func(e: Array) -> bool: return str(e[1]).begins_with("open_")).size() == GD.REOPEN.size(), GD.projects().size())
	var always := true
	for i in 12:
		game._plan_day()
		always = always and game._trader_hour >= 0.0
	check("  ... and a trader comes every day", always)
	for h: String in ["home_oldhouse", "home_farm", "home_redhouse", "home_cabin"]:
		v["pack"]["scrap"] = 30
		await build(h)
	await wait(0.3)
	check("mend all four: a family in each", game.homes() == 4 and game.rebuild._folk.size() == 12 and game.rebuild.get_node_or_null("home_cabin/Home") != null, [game.homes(), game.rebuild._folk.size()])
	check("not everything's built yet: no second ending", not st["rebuilt"])
	check("the grass and the trees have only just started to come back", game.green() < 0.4 and game.mended() > 0.2 and game.mended() < 0.4, [game.green(), game.mended()])
	# a night goes by
	check("the first night has monsters still, but fewer", game.share() > 0.3 and game.share() < 0.8 and ceili(GD.night_monsters(7, 1, 1.0) * game.share()) < GD.night_monsters(7, 1, 1.0), game.share())
	var food: int = st["food"]
	var water: int = st["water"]
	st["scrap"] = 0
	st["hour"] = GD.DAWN - 0.3
	game._was_night = true
	check("morning comes", await until(func() -> bool: return int(st["day"]) == 8, 30.0) >= 0.0)
	check("the garden, the well and the settlers have something for you", st["food"] == food + 2 and st["water"] == water + 2 and st["scrap"] == 8, [st["food"] - food, st["water"] - water, st["scrap"]])
	check("no intel any more", game.hud._msgs.all(func(m: Array) -> bool: return not str(m[0]).contains("intel")), game.hud._msgs)
	var shares: Array = []
	for n in 6:
		shares.append(GD.after_share(n))
	check("fewer monsters each night, none from the fifth", shares[0] > shares[1] and shares[1] > shares[2] and shares[2] > shares[3] and shares[3] > 0.0 and shares[4] == 0.0 and shares[5] == 0.0, shares)
	st["day"] = int(st["after_day"]) + GD.AFTER_NIGHTS
	a = game.hud._advice(v, game.me)
	st["hour"] = 23.0
	await wait(0.2)
	var night: Array = game.hud._advice(v, game.me)
	check("when they're gone, night is nothing to hide from", game.share() == 0.0 and night[0] != "GET INSIDE!" and night[0] != "STAY INSIDE UNTIL MORNING", night)
	check("and the nights are dark, with lamps on in the houses", game.world.sun.light_energy < 0.5 and (game.rebuild._lamps[0][0] as OmniLight3D).light_energy > 1.0, game.world.sun.light_energy)
	st["hour"] = 10.0
	game._was_night = false
	st["day"] = int(st["after_day"]) + 1
	await wait(0.4)
	st["day"] = int(st["after_day"]) + 1
	# the power, and the rest of the map
	put(Vector3(0, 0.05, 10))
	a = game.hud._advice(v, game.me)
	check("next by the bunker: the power", a[0] == "GET THE POWER BACK ON", a)
	v["pack"]["scrap"] = 30
	await build("power")
	await wait(0.3)
	check("the power's on: a lamp on every pole", game.built("power") and game.world.poles.size() > 30 and game.rebuild.get_node_or_null("power/Bulbs") != null and game.rebuild._street.size() == 6, game.world.poles.size())
	st["hour"] = 23.0
	put(Vector3(20, 0.05, 22))
	await wait(1.0)
	check("  ... lit at night, with real light on the ones near you", game.rebuild._bulbs.visible and (game.rebuild._street[0] as OmniLight3D).visible and (game.rebuild._street[0] as OmniLight3D).global_position.distance_to(game.me.global_position) < 30.0)
	st["hour"] = 10.0
	game._was_night = false
	await wait(0.4)
	st["day"] = int(st["after_day"]) + 1
	check("  ... and off by day", not game.rebuild._bulbs.visible)
	for pid: String in ["open_shop", "open_clinic", "open_gas"]:
		v["pack"]["scrap"] = 30
		await build(pid)
	await wait(0.3)
	check("open the shop, the clinic and the gas station again: people at each", game.built("open_shop") and game.rebuild.get_node_or_null("open_shop/Open") != null and game.rebuild._folk.size() == 18, game.rebuild._folk.size())
	food = st["food"]
	var kits: int = st["medikits"]
	st["hour"] = GD.DAWN - 0.3
	game._was_night = true
	var day0: int = st["day"]
	check("another morning", await until(func() -> bool: return int(st["day"]) == day0 + 1, 30.0) >= 0.0)
	check("  ... food from the garden and the shop, a medikit from the clinic, and the pumps full", st["food"] == food + 3 and st["medikits"] == kits + 1 and st["pump"] == 12, [st["food"] - food, st["medikits"] - kits, st["pump"]])
	check("  ... and somebody's out on the road", game.rebuild._walkers.size() == 3, game.rebuild._walkers.size())
	var raids := 0
	for i in 40:
		game._plan_day()
		raids += 1 if game._raid_hour >= 0.0 else 0
	check("raiders still come some days", raids > 3 and raids < 30, raids)
	v["pack"]["scrap"] = 30
	await build("open_police")
	raids = 0
	var fakes := 0
	for i in 40:
		game._plan_day()
		raids += 1 if game._raid_hour >= 0.0 else 0
	check("  ... until the police station is open again", game.built("open_police") and raids == 0, raids)
	for pr: Dictionary in GD.projects():
		if pr["id"] != "wall" and not game.built(pr["id"]):
			v["pack"]["scrap"] = 30
			await build(pr["id"])
	for i in 40:
		game._plan_day()
		fakes += 1 if game._trader_fake else 0
	var left: Array = GD.projects().filter(func(pr: Dictionary) -> bool: return not game.built(pr["id"]))
	check("every place on the map is open again, and no false traders get past the checkpoint", left.size() == 1 and fakes == 0 and game.rebuild._walkers.size() == 6, [left.size(), fakes])
	st["day"] = int(st["after_day"]) + 3
	await wait(0.4)
	check("three days on, the grass is green and the trees are in leaf", game.green() >= 1.0 and (game.world._leaves[0] as MultiMeshInstance3D).visible and (game.world._leaves[0] as MultiMeshInstance3D).multimesh.visible_instance_count == (game.world._leaves[0] as MultiMeshInstance3D).multimesh.instance_count
		and is_equal_approx(game.world._ground_mat.get_shader_parameter("green"), 1.0), game.green())
	# the wall
	put(Vector3(0, 0.05, 10))
	a = game.hud._advice(v, game.me)
	check("the last thing to build is the wall", a[0] == "BUILD A WALL AND GATE", a)
	var car: int = st["cars"].keys()[0]
	var was: Vector3 = st["cars"][car]["pos"]
	st["cars"][car]["pos"] = Vector3(13.2, 0, 4.0)
	v["pack"]["scrap"] = 30
	await build("wall")
	check("a vehicle where the wall goes: move it first", not game.built("wall") and int(st["built"].get("wall", 0)) == 0 and game.cant_build("wall").contains("in the way"), game.cant_build("wall"))
	st["cars"][car]["pos"] = was
	(game.cars[car] as Node3D).global_position = was
	await build("wall")
	check("the wall goes up", game.built("wall") and game.rebuild.get_node_or_null("wall/Wall") != null)
	check("  ... everything's built: that's the second ending", st["rebuilt"] and await until(func() -> bool: return game.get_node_or_null("Finale") != null, 2.0) >= 0.0)
	check("  ... the paths are worked out again", await until(func() -> bool: return game.world.all_paths(), 20.0) >= 0.0)
	await wait(0.3)
	var way: PackedVector3Array = game.find_path(Vector3(22, 0, 0), Vector3(0, 0, 7.5))
	var gate := false
	var through := false
	for i in way.size():
		if absf(way[i].x) < GD.GATE_W * 0.5 and absf(way[i].z - GD.YARD.end.y) < 1.6:
			gate = true
		if i > 0:                                   # (no step of the way crosses the east wall)
			var p: Vector3 = way[i - 1]
			var q: Vector3 = way[i]
			if (p.x - 13.0) * (q.x - 13.0) < 0.0:
				var z := lerpf(p.z, q.z, (13.0 - p.x) / (q.x - p.x))
				through = through or (z > GD.YARD.position.y and z < GD.YARD.end.y)
	check("  ... and the only way in is through the gate", gate and not through and way[-1].distance_to(Vector3(0, 0, 7.5)) < 1.0, way)
	check("  ... the walls have lost their grime and the roads are mended", is_equal_approx(game.mended(), 1.0) and absf(float(Kit.material().get_shader_parameter("grime")) - 0.3) < 0.01)
	var film: float = await until(func() -> bool: return game.hud.panel_kind == "rebuilt", 45.0)
	check("the pictures of the rebuilt valley play, then a page", film > 20.0, film)
	check("  ... 'Stay a while' puts you back in the game", press("Stay a while") and game.hud.panel == null and game.me.cam.current and not game.me.busy and st["after"] and not st["over"])
	a = game.hud._advice(v, game.me)
	check("  ... and the screen says the valley is yours", a[0] == "THE VALLEY IS YOURS", a)
	var t := game.send_trader(false) as Trader
	check("a trader walks in through the gate to the window", await until(func() -> bool: return t.mode == 1, 60.0) >= 0.0, t.global_position)
	var d := Profile.read_save()
	check("all of it is in the save", d.get("st", {}).get("after", false) == true and d["st"].get("rebuilt", false) == true and int(d["st"]["built"].get("wall", 0)) == 24, d.get("st", {}).get("built"))
