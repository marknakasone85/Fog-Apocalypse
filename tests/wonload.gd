extends "res://tests/base.gd"
## The game tests/won.gd won, opened with the main menu's own "Continue after the fog" button.

func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	check("Continue opened the game that was won", Net.cfg["load"] and not Net.cfg["after"])
	check("it goes on after the fog, the next morning", st["after"] and not st["won"] and not st["head"] and int(st["day"]) == 5 and int(st["after_day"]) == 5 and st["hour"] >= 8.0 and st["hour"] < 9.0, [st["after"], st["day"], st["hour"]])
	check("with everything you had", int(v["xp"]) == 300 and int(v["pack"]["scrap"]) == 5 and st["mods"].has("rifle"), [v["xp"], v["pack"]["scrap"]])
	check("no pictures, no end screen: you're outside under a clear sky", game.hud.panel == null and not game.has_node("Finale") and game.me.cam.current and game.world.clear >= 1.0 and not v["on"])
	var d := Profile.read_save()
	check("the saved game is now one after the fog", d["st"]["after"] == true and d["st"]["won"] == false)
	check("the garden can be planted", game.cant_build("garden") == "" and game.rebuild.targets().size() > 0)
