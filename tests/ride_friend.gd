extends "res://tests/base.gd"
## Riding together, the friend's side: you drive.

func run() -> void:
	check("you're in", await until(func() -> bool: return game.people_nodes.size() == 2 and game.cars.size() == 5, 10.0) >= 0.0)
	var id := 0
	for c: int in game.st["cars"]:
		if game.st["cars"][c]["kind"] == "car":
			id = c
	check("the car's where the host says", await until(func() -> bool: return game.cars[id].global_position.distance_to(Vector3(-84, 0, 19)) < 1.0, 10.0) >= 0.0)
	put(Vector3(-84, 0.1, 16.6))
	await wait(0.5)
	game.do("ride", id)
	check("you're at the wheel", await until(func() -> bool: return game.me.riding == id and game.me.seat == 0, 4.0) >= 0.0)
	check("your friend gets in", await until(func() -> bool: return game.st["cars"][id]["seats"][1] == 1, 8.0) >= 0.0)
	await wait(0.6)
	Input.action_press("forward")
	var far: float = await until(func() -> bool: return game.cars[id].global_position.x < -128.0, 12.0)
	Input.action_release("forward")
	check("you can drive it", far > 1.0, "%.1f s" % far)
	check("your friend's sitting in it", game.people_nodes[1].global_position.distance_to(game.cars[id].global_position) < 2.2)
	Input.action_press("back")
	await until(func() -> bool: return game.cars[id].speed < 0.2, 5.0)
	Input.action_release("back")
	await wait(0.3)
	game.do("leave")
	check("you get out", await until(func() -> bool: return game.me.riding == 0, 4.0) >= 0.0)
	await wait(0.8)
	print("CARAT %.1f %.1f" % [game.cars[id].global_position.x, game.cars[id].global_position.z])
	var x0: Vector3 = game.cars[id].global_position
	check("you see them drive off", await until(func() -> bool: return game.cars[id].global_position.distance_to(x0) > 5.0, 8.0) >= 0.0)
