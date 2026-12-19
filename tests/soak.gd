extends "res://tests/base.gd"
## Three days and nights at 6x speed with somebody wandering about, to shake out errors.

func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	v["has"] = true
	v["on"] = true
	game.me.take_gun("rifle")
	game.add_trap("turret", Vector3(0, 0, 8), 0.0)
	game.add_trap("lure", Vector3(-12, 0, 8), 0.0)
	game.add_trap("shock", Vector3(0, 0, 2), 0.0)
	game.add_trap("mine", Vector3(0, 0, 11), 0.0)
	game.add_trap("sensor", Vector3(3, 0, 12), 0.0)
	st["cave"] = true
	st["intel"] = 9
	var start: int = st["day"]
	var n := 0
	while st["day"] < start + 3 and n < 400:
		n += 1
		if st["over"] or v["dead"]:
			v["dead"] = false
			st["over"] = false
		fresh()
		if n % 12 == 0:
			game.start_raid(2) if not game.is_night() else game.do("door")
		if n % 7 == 0:
			put(Vector3(randf_range(-60, 60), 0.05, randf_range(24, 30)) if not game.is_night() else Vector3(0, 0.05, 1))
		if n % 9 == 0:
			game.send_trader(n % 2 == 0)
		if n % 25 == 0:
			put(Vector3(-107, 0.05, -107))
		v["pack"]["fire"] = 1
		game.do("throw", [game.me.cam.global_position, Vector3(randf_range(-1, 1), 0.2, randf_range(-1, 1))])
		game.me.refill()
		look_at(game.me.global_position + Vector3(randf_range(-5, 5), 1.5, randf_range(-5, 5)))
		Input.action_press("fire")
		await wait(0.3)
		Input.action_release("fire")
		game.do("fix")
		await wait(0.5)
	check("three days and nights", st["day"] >= start + 3, "day %d, %d foes, %d bags, %d nodes" % [st["day"], game.foes.size(), game.bags.size(), get_tree().get_node_count()])
