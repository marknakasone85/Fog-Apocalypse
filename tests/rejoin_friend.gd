extends "res://tests/base.gd"
## The friend whose Wi-Fi drops (they leave and join again).

func run() -> void:
	if Settings.has_arg("did"):
		var v: Dictionary = game.my()
		check("back in, with your things", v["has"] and v["pack"]["scrap"] == 7 and absf(v["hp"] - 61.0) < 3.0, [v["has"], v["pack"]["scrap"], v["hp"]])
		return
	check("you've got things", await until(func() -> bool: return game.my()["pack"]["scrap"] == 7, 12.0) >= 0.0)
	Settings.args["did"] = "1"
	var w := Node.new()
	w.set_script(load("res://tests/rejoin_after.gd"))
	get_tree().root.add_child(w)
	await wait(30.0)
