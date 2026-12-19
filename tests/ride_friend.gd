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
	var took: float = await until(func() -> bool: return game.me.riding == id and game.me.seat == 0, 8.0)
	check("you're at the wheel", took >= 0.0 and took < 4.0, "%.1f s" % took)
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
	var down := func() -> bool: return game.foes.values().any(func(f: Node3D) -> bool: return f.kind == "raider" and f.mode == Raider.DOWN)
	check("you see the dead raider", await until(down, 8.0) >= 0.0)
	await wait(0.3)
	var body: Node3D = game.foes.values().filter(func(f: Node3D) -> bool: return f.kind == "raider")[0]
	check("a body doesn't stop your bullets", body.collision_layer == 0)
	check("you see the fire", await until(func() -> bool: return game.fires.size() == 1, 5.0) >= 0.0)
	await until(func() -> bool: return game.st["scrap"] == 777, 8.0)
	await wait(0.8)
	print("SUM %s" % summary())
	var out: float = await until(func() -> bool: return game.fires.is_empty(), GD.FIRE_TIME + 3.0)
	check("and it burns out on your computer too", out > 1.0, "%.1f s" % out)
