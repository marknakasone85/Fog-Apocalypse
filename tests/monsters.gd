extends "res://tests/base.gd"
## Calm by day, unless you run at them or shoot; hunting at night.

func one(kind: String, at: Vector3) -> Node3D:
	clear_foes()
	return game.spawn_foe(kind, at)


func run() -> void:
	var v: Dictionary = game.my()
	v["has"] = true
	v["on"] = true
	game.st["hour"] = 12.0
	# walking up to one
	var m := one("stalker", Vector3(0, 0, -30))
	m.rest = 99.0
	put(Vector3(0, 0.05, -17))
	look_at(Vector3(0, 1.6, -30))
	Input.action_press("forward")
	await wait(2.4)
	Input.action_release("forward")
	var d: float = game.me.global_position.distance_to(m.global_position)
	check("by day you can walk past one", m.mode == Monster.CALM and d < 7.0, "mode %d, %.1f m away" % [m.mode, d])
	await wait(3.0)
	check("and it leaves you alone", v["hp"] > 99.0, v["hp"])
	# running at it
	m = one("stalker", Vector3(0, 0, -32))
	m.rest = 99.0
	put(Vector3(0, 0.05, -16))
	look_at(Vector3(0, 1.6, -32))
	Input.action_press("forward")
	Input.action_press("sprint")
	var warned: float = await until(func() -> bool: return m.mode == Monster.WARN, 3.0)
	var mad: float = await until(func() -> bool: return m.mode == Monster.HUNT, 3.0)
	Input.action_release("forward")
	Input.action_release("sprint")
	check("run at one: it warns you, then attacks", warned >= 0.0 and mad >= 0.0, "warned %.1f s, angry %.1f s" % [warned, mad])
	var dead: float = await until(func() -> bool: return v["dead"], 25.0)
	check("and it kills you", dead > 0.0, "%.1f s" % dead)
	game.st["over"] = false
	fresh()
	# shooting one, with the real gun
	m = one("stalker", Vector3(0, 0, -34))
	m.rest = 99.0
	put(Vector3(0, 0.05, -14))
	game.me.take_gun("rifle")
	await wait(0.6)
	look_at(m.global_position + Vector3(0, 1.5, 0))
	Input.action_press("fire")
	await wait(0.12)
	Input.action_release("fire")
	await wait(0.2)
	check("shoot one: it attacks", m.mode == Monster.HUNT and m.hp < m.max_hp, "mode %d hp %d" % [m.mode, m.hp])
	# and it calms down again if you get away
	put(Vector3(0, 0.05, 0))
	var calm: float = await until(func() -> bool: return m.mode == Monster.CALM, 45.0)
	check("by day it gives up if you hide in the bunker", calm > 0.0, "%.0f s" % calm)
	# enough bullets beat it
	m = one("crawler", Vector3(0, 0, -34))
	m.take_hit(500.0, 0.0, Vector3.ZERO, 1)
	await wait(2.2)
	check("enough bullets and it drops dead, and the body stays", game.foes.is_empty() and game.gore._beasts.size() == 1, game.gore._beasts.size())
