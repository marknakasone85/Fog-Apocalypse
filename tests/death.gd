extends "res://tests/base.gd"
## Killed by a monster: it stays on you and every computer plays what it does (death.gd), the ones near join in,
## the screen says what killed you, and "the fog wins" waits until it's finished. Being helped up, the monster
## being shot off you, gore switched off, and deaths that aren't a monster's.

const Death := preload("res://scripts/game/death.gd")
const HERE := Vector3(0, 0.05, 12)


func foe(kind: String, at: Vector3) -> Monster:
	var m: Monster = game.spawn_foe(kind, at)
	m.mode = Monster.HUNT
	m.angry_t = 99.0
	return m


func clear() -> void:
	for uid: int in game.foes.keys():
		game.remove_foe(game.foes[uid])
	game._raise(1) if game.my()["dead"] else null
	fresh()
	game.st["over"] = false
	game._over_t = 0.0
	put(HERE)
	await wait(0.3)


func scene() -> Node:
	return game.me.death if is_instance_valid(game.me.death) else null


func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	st["hour"] = 12.0
	check("a feeding monster has a face to make on every computer", Monster.MOODS.size() == Monster.FEED + 1)
	# ---- a stalker, with its own claws
	await clear()
	v["pack"]["medikit"] = 1
	v["hp"] = 4.0
	var s := foe("stalker", HERE + Vector3(0, 0, 1.7))
	check("a stalker kills you", await until(func() -> bool: return v["dead"], 8.0) >= 0.0)
	var by: Dictionary = v["by"]
	check("  ... and it's written down what did", by.get("kind") == "stalker" and int(by["uid"]) == s.uid and by["scene"] == true and int(by["n"]) == 1 and not by.has("with"), by)
	check("  ... it stays on you", s.mode == Monster.FEED and s.feed_on == game.me)
	await wait(0.2)
	var d := scene()
	check("  ... and the death scene starts", d != null and game.deaths.get(1) == d and game.death_of(s.uid) == d and d.frame == "stalker" and d.mine and not d.tame, game.deaths)
	if d == null:
		return
	check("  ... your body's still in one piece, in its hands", d.doll != null and game.me.torn_shown == 0 and not d.ripped)
	await until(func() -> bool: return d.t > 1.9, 4.0)
	check("it picks you up", d.doll.global_position.y > HERE.y + 0.4 and s.global_position.distance_to(game.me.global_position) < 1.6, [d.doll.global_position, s.global_position])
	check("  ... you see it through your own eyes, its face in yours", d._own_eyes() and game.me.cam.global_position.distance_to(d.doll.global_transform * Vector3(0, 1.6, -0.08)) < 0.05
		and (-game.me.cam.global_transform.basis.z).dot((d._head() - game.me.cam.global_position).normalized()) > 0.97 and not d.doll.visible)
	check("  ... with nothing dimming the screen", game.hud._dead < 0.4, game.hud._dead)
	await until(func() -> bool: return d.t > 2.9, 4.0)
	check("then from outside", not d._own_eyes() and d.doll.visible and game.me.cam.global_position.distance_to(HERE) > 2.0 and game.me.cam.global_position.y > HERE.y + 0.2, game.me.cam.global_position)
	check("  ... looking at the two of you", (-game.me.cam.global_transform.basis.z).dot(((HERE + s.global_position) * 0.5 + Vector3(0, 1.15, 0) - game.me.cam.global_position).normalized()) > 0.9)
	await until(func() -> bool: return d.t > 3.5, 4.0)
	check("it pulls you apart: what's left lies where it let go", d.ripped and d.doll == null and game.me.torn_shown == int(v["torn"]) and int(v["torn"]) > 0 and game.me.tear_at == Vector3.INF, [d.ripped, game.me.torn_shown, v["torn"]])
	check("  ... and it's still over you", s.mode == Monster.FEED)
	await until(func() -> bool: return scene() == null, 5.0)
	await wait(0.3)
	check("it ends: the camera is yours again and the monster moves on", scene() == null and game.deaths.is_empty() and s.mode != Monster.FEED and game.death_of(s.uid) == null, s.mode)
	check("  ... the game isn't over (you have a medikit)", not st["over"] and v["dead"])
	check("  ... and the screen shows what killed you", game.hud._killers_picture(v["by"]) != null and game.hud._lineup_models.size() == 1 and GD.killers(v["by"]) == "a Stalker" and GD.KILLED.has("stalker"))
	# ---- a pack of crawlers, and somebody helps you up in the middle of it
	await clear()
	check("  ... which goes away when you're up", game.hud._lineup == null or not is_instance_valid(game.hud._lineup) or game.hud._lineup.is_queued_for_deletion())
	v["pack"]["medikit"] = 1
	var c := foe("crawler", HERE + Vector3(0, 0, 1.2))
	var c2 := foe("crawler", HERE + Vector3(3.0, 0, 1.5))
	var c3 := foe("crawler", HERE + Vector3(-3.0, 0, 2.0))
	var far := foe("stalker", HERE + Vector3(0, 0, 30.0))
	game.hurt_person(game.me, 5.0, c2.global_position, "a Crawler", 1, c2.uid)
	game.hurt_person(game.me, 999.0, c.global_position, "a Crawler", 1, c.uid)
	by = v["by"]
	check("three crawlers: one did it, two had a hand in it", by["kind"] == "crawler" and by["pack"] == {"crawler": 2} and int(by["n"]) == 2 and GD.killers(by) == "a Crawler and 2 Crawlers", by)
	check("  ... all three are on you, and the one far off isn't", c.mode == Monster.FEED and c2.mode == Monster.FEED and c3.mode == Monster.FEED and far.mode == Monster.HUNT)
	await wait(1.2)
	d = scene()
	check("  ... you're on your back with it on top of you", d != null and d.frame == "crawler" and d.doll != null and absf(d.doll.global_position.y - HERE.y) < 0.2 and c.global_position.distance_to(HERE) < 1.5,
		c.global_position.distance_to(HERE))
	check("  ... the picture has all three", game.hud._killers_picture(by) != null and game.hud._lineup_models.size() == 3)
	game._raise(1)
	await wait(0.4)
	check("helped up in the middle of it: the scene stops and you're whole", scene() == null and game.deaths.is_empty() and game.me.torn_shown == 0 and not v["dead"])
	check("  ... and they come for you again", c.mode == Monster.HUNT and c2.mode == Monster.HUNT)
	check("  ... through your own eyes", game.me.cam.position.length() < 2.0 and absf(game.me.cam.position.y - 1.62) < 0.4, game.me.cam.position)
	# ---- a brute, shot off you
	await clear()
	v["pack"]["medikit"] = 1
	var b := foe("brute", HERE + Vector3(0, 0, 2.2))
	game.hurt_person(game.me, 999.0, b.global_position, "a Brute", 2, b.uid)
	await wait(0.2)
	d = scene()
	await until(func() -> bool: return d != null and d.t > 1.15, 4.0)
	check("a brute lifts you over its head", d != null and d.frame == "brute" and d.doll != null and d.doll.global_position.y > HERE.y + 2.2, d.doll.global_position if d and d.doll else null)
	await until(func() -> bool: return d.t > 1.55, 4.0)
	check("  ... and brings you down on the ground", d.doll.global_position.y < HERE.y + 0.5, d.doll.global_position)
	b.take_hit(99999.0, 0.0, HERE, 1)
	await wait(0.3)
	check("it's killed while it has you: you fall, torn, and the scene winds up", b.mode == Monster.MELT and is_instance_valid(d) and d.foe == null and d.ripped and d.t >= float(GD.DEATH["card"]) and game.me.torn_shown == 2, [d.t, game.me.torn_shown])
	await until(func() -> bool: return scene() == null, 4.0)
	check("  ... and is gone a moment later", scene() == null and game.deaths.is_empty())
	# ---- gore switched off
	await clear()
	Settings.gore = false
	v["pack"]["medikit"] = 1
	s = foe("stalker", HERE + Vector3(0, 0, 1.7))
	game.hurt_person(game.me, 999.0, s.global_position, "a Stalker", 2, s.uid)
	await wait(0.3)
	d = scene()
	check("with gore off it stands over you and nothing's torn", d != null and d.tame and d.doll == null and s.mode == Monster.FEED and game.me.torn_shown == 0 and not d._own_eyes())
	await until(func() -> bool: return d.t > 3.6, 5.0)
	check("  ... not even when it would have been", d.ripped and game.me.torn_shown == 0 and game.gore.get_child_count() == game.gore.get_children().filter(func(n: Node) -> bool: return not n.has_meta("key")).size())
	Settings.gore = true
	# ---- from far off, and things that aren't monsters
	await clear()
	v["pack"]["medikit"] = 1
	var sp := foe("spitter", HERE + Vector3(0, 0, 16.0))
	sp.mode = Monster.CALM
	game.hurt_person(game.me, 999.0, sp.global_position, "a Spitter", 1, sp.uid)
	await wait(0.3)
	check("killed by spit from far off: no scene, but the screen says who", v["dead"] and v["by"]["kind"] == "spitter" and v["by"]["scene"] == false and scene() == null and sp.mode == Monster.CALM, v["by"])
	await clear()
	v["pack"]["medikit"] = 1
	game._die(1, "the fog")
	await wait(0.3)
	check("killed by the fog: nothing to show", v["dead"] and not v["by"].has("kind") and int(v["by"]["n"]) == 6 and scene() == null, v["by"])
	await clear()
	v["pack"]["medikit"] = 1
	game.hurt_person(game.me, 999.0, HERE + Vector3(0, 0, 9), "a raider")
	check("killed by a raider: it says so", v["by"].get("kind") == "raider" and GD.killers(v["by"]) == "a raider" and game.hud._killers_picture(v["by"]) == null and scene() == null)
	# ---- on your own with no medikit: the end waits for it to finish
	await clear()
	v["pack"]["medikit"] = 0
	s = foe("stalker", HERE + Vector3(0, 0, 1.7))
	game.hurt_person(game.me, 999.0, s.global_position, "a Stalker", 2, s.uid)
	await wait(5.2)
	check("alone with no medikit: the end screen waits until it's done with you", not st["over"] and scene() != null and game.hud.panel_kind != "over", st["over"])
	var over: float = await until(func() -> bool: return st["over"] and game.hud.panel_kind == "over", 12.0)
	check("  ... then THE FOG WINS, and says what killed you", over >= 0.0 and over < 8.0, over)
