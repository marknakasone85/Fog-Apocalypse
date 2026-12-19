extends "res://tests/base.gd"
## Bad Wi-Fi, the friend's side (real seconds): silences, monsters jumping, and how long a button press takes to count.

func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func run() -> void:
	var w := Node.new()
	w.set_script(load("res://tests/party_after.gd"))
	get_tree().root.add_child(w)
	var loaded := now()
	await until(func() -> bool: return game.st["cars"].size() > 0, 40.0)
	print("FRIEND first news from the host %.1f s after loading" % (now() - loaded))
	game.do("masks")
	var t0 := now()
	var last_hour: float = game.st["hour"]
	var heard := now()
	var worst := 0.0
	var snaps := 0
	var was := {}
	var asked := -1.0
	var want := false
	var delays: Array = []
	var said := 0
	while now() - t0 < 40.0:
		await get_tree().process_frame
		if game.st["hour"] != last_hour:
			last_hour = game.st["hour"]
			heard = now()
		worst = maxf(worst, now() - heard)
		for uid: int in game.foes:
			var p: Vector3 = game.foes[uid].global_position
			if was.has(uid) and p.distance_to(was[uid]) > 1.5:
				snaps += 1
			was[uid] = p
		if asked < 0.0 and fmod(now() - t0, 2.0) < 0.05:
			want = not game.my()["on"]
			asked = now()
			game.do("mask")
		elif asked >= 0.0 and game.my()["on"] == want:
			delays.append(now() - asked)
			asked = -1.0
		if int(now() - t0) / 11 > said:
			said += 1
			delays.sort()
			print("FRIEND %2d s: monsters=%d, longest silence %.1f s, monsters jumped %d times, a button press took %.2f s (worst %.2f)" % [now() - t0, game.foes.size(), worst, snaps,
				delays[delays.size() / 2] if delays.size() > 0 else -1.0, delays[-1] if delays.size() > 0 else -1.0])
	print("FRIEND still in the game at the end")
