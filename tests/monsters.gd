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
	await odd_ones(v, me_id)


## The three newer kinds: the pale one, the howler and the spitter.
func odd_ones(v: Dictionary, me_id: int) -> void:
	var me: Node3D = game.me
	fresh()
	# what turns up, and when
	var seen := {}
	game.st["day"] = 1
	for i in 400:
		seen[game.pick_kind(true)] = true
	check("on the first day only the old three turn up", not seen.has("shade") and not seen.has("howler") and not seen.has("spitter"), seen.keys())
	game.st["day"] = 6
	seen = {}
	for i in 600:
		seen[game.pick_kind(false)] = true
	check("later, by day: howlers and spitters too, never a pale one", seen.has("howler") and seen.has("spitter") and not seen.has("shade"), seen.keys())
	seen = {}
	for i in 600:
		seen[game.pick_kind(true)] = true
	check("  ... and at night all six", seen.size() == 6, seen.keys())
	game.st["day"] = 1
	# the pale one and the light
	game.st["hour"] = 23.0
	put(Vector3(0, 0.05, 30))
	var sh: Node3D = one("shade", Vector3(0, 0, 44))
	sh.mode = Monster.HUNT
	look_at(sh.global_position + Vector3(0, 1.6, 0))
	me.light_on = true
	me.battery = GD.BATTERY
	await wait(0.3)
	var was: Vector3 = sh.global_position
	await wait(2.0)
	check("a pale one in your torch doesn't move", sh.global_position.distance_to(was) < 0.2 and sh.flags & 2 != 0, sh.global_position.distance_to(was))
	check("  ... and you're told what it is, once", game.st["met"].has("shade"), game.st["met"])
	look_at(me.global_position + Vector3(0, 1.6, -10))          # look away
	await wait(1.5)
	check("look away and it comes", sh.global_position.distance_to(was) > 3.0, sh.global_position.distance_to(was))
	me.light_on = false
	look_at(sh.global_position + Vector3(0, 1.6, 0))
	game._flares.append([sh.global_position + Vector3(2, 0, 0), game._time + 30.0])
	await wait(0.3)
	was = sh.global_position
	await wait(1.2)
	check("a flare stops it too", sh.global_position.distance_to(was) < 0.2, sh.global_position.distance_to(was))
	game._flares.clear()
	sh.mode = Monster.STUN
	sh.stun_t = 99.0
	var st2: Node3D = game.spawn_foe("stalker", sh.global_position + Vector3(3, 0, 0))
	st2.mode = Monster.STUN
	st2.stun_t = 99.0
	var kinds: Array = game.hud.scanned().map(func(e: Array) -> String: return e[1])
	check("the scanner finds the stalker, not the pale one", kinds == ["stalker"], kinds)
	var lvl: int = game.st["vision"]
	game.st["vision"] = GD.VISION.size() - 1
	me.vision = 2
	await wait(0.3)
	check("  ... and neither does thermal", st2.hot and not sh.hot, [st2.hot, sh.hot])
	me.vision = 0
	game.st["vision"] = lvl
	game._morning()
	check("in the morning the pale ones go", sh.leaving)
	game.st["day"] = 1
	# the howler
	clear_foes()
	game.st["hour"] = 12.0
	await wait(0.4)          # (the clock sees a new morning: let it, before anything is put down)
	game.st["day"] = 1
	fresh()
	put(Vector3(0, 0.05, 30))
	var ho: Node3D = game.spawn_foe("howler", Vector3(0, 0, 50))
	var far: Node3D = game.spawn_foe("stalker", Vector3(30, 0, 60))
	far.rest = 99.0
	ho.provoke(me.global_position)
	ho.angry_t = 99.0
	check("a howler sees you: it stops and howls", await until(func() -> bool: return ho.flags & 2 != 0, 6.0) >= 0.0)
	check("  ... and the others come running", await until(func() -> bool: return far.mode == Monster.HUNT, 5.0) >= 0.0, far.mode)
	put(ho.global_position + (me.global_position - ho.global_position).normalized() * 6.0 + Vector3(0, 0.05, 0))
	await wait(2.5)
	check("get close and it backs off", ho.global_position.distance_to(me.global_position) > 6.5, ho.global_position.distance_to(me.global_position))
	var a: Array = game.hud._advice(v, me)
	check("the screen says to kill it first, and points at it", a[0] == "KILL THE HOWLER FIRST" and a.size() == 4, a)
	# the spitter
	clear_foes()
	fresh()
	put(Vector3(0, 0.05, 30))
	var sp: Node3D = game.spawn_foe("spitter", Vector3(0, 0, 44))
	sp.provoke(me.global_position)
	sp.angry_t = 99.0
	check("a spitter spits from where it stands", await until(func() -> bool: return not game._dangers.is_empty(), 6.0) >= 0.0 and sp.global_position.distance_to(me.global_position) > 8.0,
		sp.global_position.distance_to(me.global_position))
	check("stand in the ring and it burns, and smears your mask", await until(func() -> bool: return v["hp"] < 99.0, 2.0) >= 0.0 and me.blood > 0.1, [v["hp"], me.blood])
	fresh()
	v["glass"] = 100.0          # (the acid cracked the mask: a new one, or the fog gets in and spoils the next check)
	check("  ... and the next one comes", await until(func() -> bool: return not game._dangers.is_empty(), 6.0) >= 0.0)
	put(Vector3(6, 0.05, 30))
	await wait(1.3)
	check("step out of the ring and it misses", v["hp"] > 99.0 and game._dangers.is_empty(), v["hp"])
	sp.take_hit(999.0, 0.0, me.global_position, me_id)
	check("killing it pays 35 XP and 2 army rounds", str(game.hud._note[0]).begins_with("Spitter: +35 XP, bounty 2"), game.hud._note)
	v["xp"] = 0
	clear_foes()
