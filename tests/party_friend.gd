extends "res://tests/base.gd"
## Four players: what each friend sees (tests/party.sh).

func run() -> void:
	check("you see all four", await until(func() -> bool: return game.people_nodes.size() == 4 and game.vit.size() == 4, 40.0) >= 0.0, game.people_nodes.size())
	game.do("masks")
	put(Vector3({"Ann": -2.0, "Bob": 0.0, "Cat": 2.0}.get(Profile.player_name(), 1.0), 0.05, 1.8))        # (apart: the host checks)
	check("you see the monsters", await until(func() -> bool: return game.foes.size() >= 10, 25.0) >= 0.0, game.foes.size())
	var moved := {}
	for uid: int in game.foes:
		moved[uid] = game.foes[uid].global_position
	await wait(2.0)
	var n := 0
	for uid: int in moved:
		if game.foes.has(uid) and game.foes[uid].global_position.distance_to(moved[uid]) > 1.0:
			n += 1
	check("and they move", n >= 6, n)
	check("the shelves agree with the host", await until(func() -> bool: return game.st["food"] == 7, 12.0) >= 0.0)
	print("RESULT %s: %d ok, %d FAILED" % [Settings.arg("name"), good, bad])
	# the host quits: back to the menu, with a reason
	var w := Node.new()
	w.set_script(load("res://tests/party_after.gd"))
	get_tree().root.add_child(w)
	await wait(60.0)
