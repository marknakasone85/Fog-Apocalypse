extends "res://tests/base.gd"
## The game that tests/after.gd saved, opened again: still after the fog, everything that was built is standing, and
## the paths go round it.

func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	check("it's still after the fog", st["after"] and not st["won"] and st["rebuilt"] and game.world.clear >= 1.0, [st["after"], st["rebuilt"]])
	var all := true
	for pr: Dictionary in GD.projects():
		all = all and game.built(pr["id"]) and game.rebuild._nodes.has(pr["id"])
	check("everything that was built is standing", all and game.rebuild._folk.size() == 12 + 2 * GD.REOPEN.size() and game.rebuild._bulbs != null and game.rebuild._signs.is_empty(), st["built"])
	check("no pictures play again", not game.has_node("Finale") and game.hud.panel == null and game.me.cam.current and not game.me.busy)
	check("the paths are worked out with the wall in", await until(func() -> bool: return game.world.all_paths() and game.world._new_kits.is_empty(), 30.0) >= 0.0)
	await wait(0.5)
	var way: PackedVector3Array = game.find_path(Vector3(22, 0, 0), Vector3(0, 0, 7.5))
	var gate := false
	for q: Vector3 in way:
		gate = gate or (absf(q.x) < GD.GATE_W * 0.5 and absf(q.z - GD.YARD.end.y) < 1.6)
	check("  ... the way in is through the gate", gate and way[-1].distance_to(Vector3(0, 0, 7.5)) < 1.0, way)
	check("  ... and up the stairs", game.find_path(Vector3(0, 0, 12), Bunker.PANTRY)[-1].distance_to(Bunker.PANTRY) < 1.5)
	put(Vector3(0, 0.05, 11))
	v["hp"] = 80.0
	await wait(2.0)
	check("the air is still clean", v["hp"] >= 80.0 and not v["on"])
	var a: Array = game.hud._advice(v, game.me)
	check("the screen says the valley is yours", a[0] == "THE VALLEY IS YOURS", a)
