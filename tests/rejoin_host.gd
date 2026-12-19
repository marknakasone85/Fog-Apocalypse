extends "res://tests/base.gd"
## A friend's Wi-Fi drops and they join again: they get their things back.

func run() -> void:
	clear_foes()
	check("a friend joins", await until(func() -> bool: return game._ready_peers.size() == 1, 30.0) >= 0.0)
	var pal: int = game._ready_peers.keys()[0]
	game.vit[pal]["has"] = true
	game.vit[pal]["hp"] = 61.0
	game.vit[pal]["pack"]["scrap"] = 7
	check("they drop out", await until(func() -> bool: return game.people_nodes.size() == 1, 20.0) >= 0.0)
	check("the host remembers what they had", game._gone.size() == 1)
	check("they're back", await until(func() -> bool: return game._ready_peers.size() == 1, 25.0) >= 0.0)
	var now: int = game._ready_peers.keys()[0]
	var v: Dictionary = game.vit[now]
	check("with their mask, their pack and their health", v["has"] and v["pack"]["scrap"] == 7 and v["hp"] > 60.0 and v["hp"] < 75.0 and game._gone.is_empty(), [v["has"], v["pack"]["scrap"], v["hp"]])
	check("still one mask each, no extra", game.st["masks"] == 2, game.st["masks"])
	var miss := log_has(["Opened my bunker to friends.", "Pal joined", "Pal left or dropped out", "Pal is back: they get their things again.", "Pal is in the game"])
	check("the host's connection log tells the story", miss == "", miss)
	await wait(4.0)
