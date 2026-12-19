extends "res://tests/base.gd"
## Blood and guts, and the switch that turns them off.

func run() -> void:
	var v: Dictionary = game.my()
	v["has"] = true
	v["on"] = true
	v["pack"]["medikit"] = 3
	game.st["hour"] = 12.0
	clear_foes()
	check("the dead in the buildings", get_tree().get_nodes_in_group("gore").size() == 11, get_tree().get_nodes_in_group("gore").size())
	for style in [1, 2]:
		put(Vector3(6, 0.05, 14))
		fresh()
		game.hurt_person(game.me, 900.0, Vector3(6, 0, 12), "a Brute", style)
		await wait(2.0)
		var bodies: int = game.gore._bodies.size()
		check("killed by claws: %s" % ["torn open", "ripped apart"][style - 1], v["dead"] and bodies == 1, "%d parts" % (game.gore._bodies[0].get_child_count() if bodies > 0 else 0))
		game.do("selfrevive")
		await wait(0.3)
		check("a medikit still puts you back together", not v["dead"] and game.gore._bodies.is_empty())
	# monsters and raiders fight each other
	put(Vector3(-60, 0.05, 60))
	var r: Node3D = game.spawn_foe("raider", Vector3(20, 0, 20))
	var m: Node3D = game.spawn_foe("brute", Vector3(34, 0, 20))
	m.mode = Monster.HUNT
	m.angry_t = 99.0
	var fell: float = await until(func() -> bool: return r.mode == Raider.DOWN, 30.0)
	check("a Brute rips a raider apart", fell > 0.0 and r.torn == 2, "%.1f s, torn %d" % [fell, r.torn])
	check("and the raider shot back", m.hp < m.max_hp, m.hp)
	await wait(0.3)
	check("guts come out", game.gore._bodies.size() == 1 and game.gore._bodies[0].get_children().any(func(n: Node) -> bool: return n is MeshInstance3D and n.mesh != null))
	clear_foes()
	# monsters: shot dead they drop, a big hit tears them apart, and only plasma melts them
	var beasts: Array = game.gore._beasts
	beasts.clear()
	var s1: Node3D = game.spawn_foe("stalker", Vector3(10, 0, 30))
	s1.take_hit(175.0, 0.0, Vector3(10, 0, 20), 1)
	await wait(0.4)
	check("shot dead: the body drops and stays there", beasts.size() == 1 and s1.flags & 16 != 0 and not s1.model.visible, s1.flags)
	var s2: Node3D = game.spawn_foe("stalker", Vector3(14, 0, 30))
	s2.take_hit(400.0, 0.0, Vector3(14, 0, 20), 1)
	await wait(0.4)
	var pieces: int = (beasts[-1] as Node3D).get_children().filter(func(n: Node) -> bool: return n is RigidBody3D).size() if beasts.size() == 2 else 0
	check("a big hit tears it apart: head, arms and a leg come off", beasts.size() == 2 and s2.flags & 32 != 0 and pieces >= 4, pieces)
	var s3: Node3D = game.spawn_foe("crawler", Vector3(18, 0, 30))
	s3.take_hit(400.0, 0.0, Vector3(18, 0, 20), 1, 3)
	await wait(0.4)
	check("plasma: it melts away and leaves nothing", beasts.size() == 2 and s3.flags & 48 == 0 and s3.model.visible)
	await wait(1.6)
	check("the bodies are still there when the monsters are gone", game.foes.is_empty() and beasts.size() == 2 and is_instance_valid(beasts[0]))
	for k in 14:
		game.gore.beast("crawler", Vector3(20 + k, 0, 34), 0.0, 1)
	check("old bodies are cleared away (12 at most)", beasts.size() == 12, beasts.size())
	Settings.gore = false
	var s4: Node3D = game.spawn_foe("stalker", Vector3(10, 0, 26))
	s4.take_hit(400.0, 0.0, Vector3(10, 0, 20), 1)
	await wait(0.4)
	check("gore off: monsters melt away like before", beasts.size() == 12 and s4.model.visible)
	clear_foes()
	var had: int = game.gore._bodies.size()
	put(Vector3(6, 0.05, 14))
	fresh()
	game.hurt_person(game.me, 900.0, Vector3(6, 0, 12), "a Brute", 2)
	await wait(0.5)
	check("gore off: nobody comes apart", v["dead"] and game.gore._bodies.size() == had)
	Settings.gore = true
