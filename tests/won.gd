extends "res://tests/base.gd"
## Winning keeps the game: tests/wonload.gd then presses the main menu's "Continue after the fog".

func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	st["day"] = 4
	v["xp"] = 300
	v["pack"]["scrap"] = 5
	st["mods"] = {"rifle": ["scope"]}
	game.win()
	await wait(1.0)
	var d := Profile.read_save()
	check("the fog is beaten: the game is kept, as a game that was won", st["won"] and d.get("st", {}).get("won", false) == true and not d["st"]["after"] and int(d["st"]["day"]) == 4, d.get("st", {}).get("won"))
	check("  ... and the menu will say so", (load("res://scripts/menu/menu.gd") as GDScript).new()._continue(d) == "Continue after the fog (day 5)")
