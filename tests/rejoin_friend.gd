extends "res://tests/base.gd"
## The friend whose Wi-Fi drops (they leave and join again).

func run() -> void:
	if Settings.has_arg("did"):
		var v: Dictionary = game.my()
		check("back in, with your things", v["has"] and v["pack"]["scrap"] == 7 and v["hp"] > 60.0 and v["hp"] < 75.0, [v["has"], v["pack"]["scrap"], v["hp"]])
		var miss := log_has(["The host let me in as Pal", "Left the game.", "Join again pressed.", "Connected. Joining...", "In the game: the host's world has arrived"])
		check("the connection log tells the story, with no addresses", miss == "" and net_log().count("In the game:") == 2, miss)
		return
	check("you've got things", await until(func() -> bool: return game.my()["pack"]["scrap"] == 7, 12.0) >= 0.0)
	Settings.args["did"] = "1"
	var w := Node.new()
	w.set_script(load("res://tests/rejoin_after.gd"))
	get_tree().root.add_child(w)
	await wait(30.0)
