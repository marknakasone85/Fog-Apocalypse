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
	var xp0: int = v["xp"]
	var mil0: int = v["pack"]["mil"]
	m = one("crawler", Vector3(0, 0, -34))
	m.take_hit(500.0, 0.0, Vector3.ZERO, 1)
	await wait(2.2)
	check("enough bullets and it drops dead, and the body stays", game.foes.is_empty() and game.gore._beasts.size() == 1, game.gore._beasts.size())
	# what a kill is worth
	check("killing it was worth 15 XP and a bounty of one army round", v["xp"] - xp0 == 15 and v["pack"]["mil"] - mil0 == 1, [v["xp"] - xp0, v["pack"]["mil"] - mil0])
	check("  ... and the screen said so", str(game.hud._note[0]).begins_with("Crawler: +15 XP"), game.hud._note)
	xp0 = v["xp"]
	mil0 = v["pack"]["mil"]
	m = one("brute", Vector3(0, 0, -34))
	game._shared = true
	m.take_hit(5000.0, 0.0, Vector3.ZERO, 1)
	game._shared = false
	check("fire or a blast: half for everybody, no bounty", v["xp"] - xp0 == 45 and v["pack"]["mil"] == mil0, [v["xp"] - xp0, v["pack"]["mil"] - mil0])
	var me_id: int = game.multiplayer.get_unique_id()
	v["xp"] = 90
	v["hp"] = 50.0
	m = one("crawler", Vector3(0, 0, -34))
	m.take_hit(500.0, 0.0, Vector3.ZERO, me_id)
	check("100 XP is level 2: more health, and it patches you up", game.level_of(me_id) == 2 and is_equal_approx(game.max_hp(me_id), 106.0) and is_equal_approx(v["hp"], 106.0), [v["xp"], v["hp"]])
	var lost: Array = []
	put(Vector3(0, 0.05, -14))
	game.st["hour"] = 12.0
	for xp: int in [0, 1000]:          # level 1, then level 5
		v["xp"] = xp
		m = one("brute", Vector3(0, 0, -30))
		await wait(1.0)
		var from := Vector3(0, 1.5, -14)
		game._shot(me_id, game.me, ["rifle", from, Vector3(0, 0, -1), [[m.uid, false]], false])
		lost.append(m.max_hp - m.hp)
	check("at level 5 the same shot hits 20% harder", lost[0] > 1.0 and absf(lost[1] / lost[0] - 1.2) < 0.01, lost)
	v["xp"] = 99999
	check("level 10 is the top", game.level_of(me_id) == 10 and is_equal_approx(game.max_hp(me_id), 154.0))
	v["xp"] = 700
	var back: Dictionary = game._new_vitals()
	game._merge_vitals(back, v.duplicate(true))
	check("your experience comes back with you (a save, or joining again)", back["xp"] == 700, back["xp"])
	v["xp"] = 0
	clear_foes()
