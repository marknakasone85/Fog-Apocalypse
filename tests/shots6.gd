extends "res://tests/shots.gd"
## Pictures of version 0.8: after the fog. The clear valley, the signs, what gets built, the families, the nights.

func run() -> void:
	var v: Dictionary = game.my()
	var st: Dictionary = game.st
	clear_foes()
	st["day"] = 6
	st["won"] = true
	game.go_on()
	await wait(0.5)
	v["pack"]["scrap"] = 12
	game.me.take_gun("rifle")
	if want("signs"):
		at(Vector3(3.0, 0.05, 21.0), Vector3(1.0, 1.6, 6.0), 10.0)
		await snap("signs", 1.5)
		at(Vector3(9.5, 0.05, 6.1), Vector3(9.5, 1.35, 4.4), 10.0)
		await snap("sign", 1.0)
	for pid: String in ["garden", "well", "radio", "home_oldhouse", "home_farm", "home_redhouse", "home_cabin"]:
		st["built"][pid] = int(GD.project(pid)["cost"])
	if want("yard"):
		at(Vector3(16.0, 0.05, 9.0), Vector3(9.0, 0.6, 0.0), 11.0)
		await snap("garden", 1.5)
		at(Vector3(-13.5, 0.05, 6.5), Vector3(-9.5, 1.0, 0.4), 11.0)
		await snap("well", 1.0)
	if want("home"):
		at(Vector3(-13.0, 0.05, 21.5), Vector3(-20.0, 1.3, 28.5), 15.0)
		await snap("home", 1.5)
		at(Vector3(-11.0, 0.05, 20.0), Vector3(-20.0, 1.6, 30.0), 22.5)
		await snap("homenight", 1.5)
	if want("mast"):
		at(Vector3(-100.0, 0.05, -198.0), Vector3(-108.0, 12.0, -214.0), 21.5)
		await snap("mast", 1.6)
	if want("life"):
		for pr: Dictionary in GD.projects():
			if pr["id"] != "wall":
				st["built"][pr["id"]] = int(pr["cost"])
		st["day"] = int(st["after_day"]) + 3
		at(Vector3(40.0, 0.05, 23.5), Vector3(27.0, 1.8, 31.0), 14.0)
		await snap("shop", 2.0)
		at(Vector3(-40.0, 0.05, 25.0), Vector3(40.0, 3.0, 21.0), 16.0)
		await snap("green", 1.5)
		at(Vector3(-30.0, 0.05, 23.0), Vector3(40.0, 4.0, 21.0), 22.5)
		await snap("lamps", 2.0)
		at(Vector3(-18.0, 0.05, -58.0), Vector3(-26.0, 2.0, -70.0), 11.0)
		await snap("school", 1.5)
		game.hud.map_on = true
		await snap("map", 0.6)
		game.hud.map_on = false
		st["day"] = int(st["after_day"]) + 1
	st["built"]["wall"] = 24
	if want("wall"):
		at(Vector3(5.0, 0.05, 27.0), Vector3(0.0, 1.8, 14.5), 16.0)
		await snap("gate", 1.5)
		at(Vector3(-4.0, 0.05, 25.0), Vector3(1.0, 2.2, 14.5), 22.5)
		await snap("gatenight", 1.5)
		at(Vector3(0.0, 0.05, 6.5), Vector3(0.0, 1.5, 14.5), 12.0)
		await snap("yardin", 1.0)
	if want("far"):
		at(Vector3(40.0, 0.05, 19.0), Vector3(-40.0, 4.0, 19.0), 18.6)
		await snap("road", 1.5)
	if want("end"):
		game.hud.the_end({"day": 6, "nights": 5, "kills": 61, "raiders": 9, "revives": 1}, PackedStringArray(["Sam"]), "And for the first time since Station 9, the fog began to lift.")
		await snap("endpage", 0.6)
		game.hud.close_panel()
		game.hud.rebuilt({"days": 4, "day": 10}, "You did more than live through it. You put it back.")
		await snap("rebuiltpage", 0.6)
		game.hud.close_panel()
