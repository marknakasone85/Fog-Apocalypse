extends "res://tests/base.gd"
## Can they walk into the bunker, up the stairs, and into every building?

func run() -> void:
	while not game.world.all_paths():
		await get_tree().physics_frame
	await wait(0.5)
	for e: Array in [["to the door", Vector3(0, 0, 8), Vector3(0, 0, 5.3)], ["through the door", Vector3(0, 0, 8), Vector3(0, 0, 2)], ["to the stairs", Vector3(0, 0, 2), Vector3(2.3, 0, -3.2)],
			["up the stairs", Vector3(2.3, 0, -3.2), Vector3(-4.2, 3.2, -3.2)], ["to the food", Vector3(0, 0, 8), Bunker.PANTRY], ["back out", Bunker.PANTRY, Vector3(70, 0, 19)],
			["to the cave", Vector3(0, 0, 8), Vector3(-73, 0, -73)], ["into the first nest", Vector3(-73, 0, -73), Vector3(-80, 0, -101)], ["into the second nest", Vector3(-73, 0, -73), Vector3(-99, 0, -82)],
			["to the Mother", Vector3(-73, 0, -73), Vector3(-108, 0, -108)], ["into the lab", Vector3(-108, 0, -108), Vector3(-119, 0, -88)]]:
		var p: PackedVector3Array = game.find_path(e[1], e[2])
		var end: Vector3 = p[-1] if p.size() > 0 else Vector3.INF
		check(e[0], p.size() > 0 and end.distance_to(e[2]) < 1.3, "ends at %s, %d points" % [end, p.size()])
