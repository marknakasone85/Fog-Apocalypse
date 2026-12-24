extends "res://tests/base.gd"
## A game started with the main menu's own buttons "After the fog: rebuild the valley" > "Start after the fog"
## (tests/run.sh skip presses them): no fog from the first minute, a few levels, a full shelf, and the valley to rebuild.

func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	var hs: Dictionary = GD.HEAD_START
	check("the menu's button started a game after the fog", Net.cfg["after"] and st["after"] and st["head"] and not st["won"] and not st["over"], [Net.cfg, st["after"]])
	check("it's the morning after day %d" % hs["day"], int(st["day"]) == hs["day"] + 1 and int(st["after_day"]) == hs["day"] + 1 and st["hour"] >= 8.0 and st["hour"] < 9.0, [st["day"], st["hour"]])
	check("the sky is clear and has days and nights", game.world.clear >= 1.0 and game.world.cycle)
	check("she's dead and the cave is open", not st["mother"] and st["cave"] and game._mother == null)
	check("you're level %d, in full health, with no mask on" % hs["level"], game.level_of(1) == hs["level"] and v["hp"] >= game.max_hp(1) and game.max_hp(1) > GD.HP and not v["on"], [game.level_of(1), v["hp"]])
	check("the shelf and the bench are full", st["food"] == hs["food"] and st["water"] == hs["water"] and st["scrap"] == hs["scrap"] and st["medikits"] == hs["medikits"])
	check("you're in your own eyes, outside, with nothing in the way", game.me.cam.current and not game.me.busy and game.hud.panel == null and not game.has_node("Finale") and game.me.global_position.z > 6.0)
	check("the last monsters are fading", is_equal_approx(game.share(), 0.6), game.share())
	check("no saved game is replaced before the first morning", not Profile.has_save())
	v["hp"] = 60.0
	await wait(3.0)
	check("the air doesn't hurt", v["hp"] >= 60.0 and not v.get("sick", false), v["hp"])
	var a: Array = game.hud._advice(v, game.me)
	check("the screen sends you to the first thing to build by the bunker", a[0] in ["PLANT A GARDEN", "DIG A WELL"] and a.size() == 4, a)
	var pr := GD.project("garden")
	put((GD.site(pr)[0] as Vector3) + Vector3(0, 0.05, 1.2))
	await wait(0.2)
	for i in int(pr["cost"]) + 2:
		game.do("build", "garden")
	await wait(0.3)
	check("  ... and the scrap on the bench builds it", game.built("garden") and st["scrap"] == hs["scrap"] - int(pr["cost"]), [st["built"], st["scrap"]])
	st["hour"] = GD.DAWN - 0.3
	game._was_night = true
	var day0: int = st["day"]
	check("the next morning comes", await until(func() -> bool: return int(st["day"]) == day0 + 1, 30.0) >= 0.0)
	var d := Profile.read_save()
	check("  ... and the game is saved as one after the fog", d.get("st", {}).get("after", false) == true and d["st"].get("head", false) == true and d["st"]["built"].has("garden"))
	check("  ... with food from the garden", st["food"] == hs["food"] + 2, st["food"])
