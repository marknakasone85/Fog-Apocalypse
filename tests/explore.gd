extends "res://tests/base.gd"
## The bigger world: every place and every vehicle can be reached on foot, and it doesn't take long to build.

const V := preload("res://scripts/data/vehicles.gd")


func run() -> void:
	var t0 := Time.get_ticks_msec()
	while not game.world.all_paths():
		await get_tree().physics_frame
	await wait(0.5)
	print("PATHS all squares ready after %d more ms" % (Time.get_ticks_msec() - t0))
	clear_foes()
	var lost: Array = []
	for p: Dictionary in GD.PLACES:
		var f: Vector3 = Vector3(0, 0, 1).rotated(Vector3.UP, float(p["face"]) * PI * 0.5) * (p["size"].y * 0.5 + 1.5)
		var at: Vector3 = Vector3(p["pos"].x, 0, p["pos"].y) + f
		var path: PackedVector3Array = game.find_path(Vector3(0, 0, 8), at)
		if path.is_empty() or Vector2(path[-1].x - at.x, path[-1].z - at.z).length() > 1.6:
			lost.append(p["id"])
	check("you can walk to all %d places" % GD.PLACES.size(), lost.is_empty() and GD.PLACES.size() == 24, lost)
	var stuck: Array = []
	for c: int in game.cars:
		var car: Node3D = game.cars[c]
		var q := PhysicsShapeQueryParameters3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(car.d["half"].x * 2.0 + 0.4, 1.0, car.d["half"].y * 2.0 + 1.5)
		q.shape = b
		q.transform = Transform3D(Basis(Vector3.UP, car.yaw), car.global_position + Vector3(0, 1.1, 0))
		q.collision_mask = 1
		if not game.get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty():
			stuck.append(car.kind)
	check("no vehicle is parked inside something", stuck.is_empty(), stuck)
	# nobody can get out of the world
	put(Vector3(250, 0.05, 30))
	game.me.yaw = -PI * 0.5
	Input.action_press("forward")
	await wait(6.0)
	Input.action_release("forward")
	check("the world has an edge", game.me.global_position.x < 262.0, game.me.global_position.x)
	# monsters turn up wherever you are
	Settings.args.erase("no-foes")
	put(Vector3(60, 0.05, 172))
	game.st["hour"] = 12.0
	game.my()["has"] = true
	game.my()["on"] = true
	var near := func() -> bool: return game.foes.values().any(func(f: Node3D) -> bool: return f.global_position.distance_to(game.me.global_position) < 110.0)
	var came: float = await until(near, 40.0)
	check("monsters live out there too", came >= 0.0, "%.0f s" % came)
