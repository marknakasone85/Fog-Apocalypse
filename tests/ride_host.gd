extends "res://tests/base.gd"
## Riding together, the host's side: the friend drives, you're in the passenger seat.

func run() -> void:
	clear_foes()
	var st: Dictionary = game.st
	st["hour"] = 12.0
	check("a friend joins", await until(func() -> bool: return game._ready_peers.size() == 1, 30.0) >= 0.0)
	var pal: int = game._ready_peers.keys()[0]
	game.vit[pal]["has"] = true
	game.vit[pal]["on"] = true
	game.my()["has"] = true
	game.my()["on"] = true
	var id := 0
	for c: int in st["cars"]:
		if st["cars"][c]["kind"] == "car":
			id = c
	var i: Dictionary = st["cars"][id]
	i["run"] = true
	i["hp"] = 420.0
	i["fuel"] = 60.0
	var c: Node3D = game.cars[id]
	c.global_position = Vector3(-84, 0.05, 19)
	c.yaw = PI * 0.5
	i["pos"] = c.global_position
	check("the friend gets in and drives", await until(func() -> bool: return i["seats"][0] == pal, 15.0) >= 0.0)
	put(Vector3(-84, 0.1, 21.5))
	game.do("ride", id)
	await wait(0.3)
	check("you get in the seat next to them", game.me.riding == id and game.me.seat == 1)
	var m: Node3D = game.spawn_foe("stalker", Vector3(-122, 0, 19))
	m.rest = 99.0
	check("they drive off with you", await until(func() -> bool: return c.global_position.x < -100.0, 14.0) >= 0.0, c.global_position)
	check("you go along", game.me.global_position.distance_to(c.global_position) < 2.0)
	check("they run a monster over", await until(func() -> bool: return m.hp < m.max_hp, 8.0) >= 0.0, m.hp)
	check("fuel goes down", i["fuel"] < 60.0, i["fuel"])
	check("they park and get out", await until(func() -> bool: return i["seats"][0] == 0, 15.0) >= 0.0)
	await wait(1.0)
	print("CARAT %.1f %.1f" % [c.global_position.x, c.global_position.z])
	game.do("seat", 0)
	await wait(0.3)
	check("you slide over to the wheel", game.me.seat == 0)
	var x0: float = c.global_position.x
	Input.action_press("forward")
	await wait(2.5)
	Input.action_release("forward")
	check("and drive it yourself", absf(c.global_position.x - x0) + absf(c.global_position.z - 19.0) > 5.0, c.global_position)
	await wait(4.0)
