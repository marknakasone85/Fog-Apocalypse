extends "res://tests/base.gd"
## Intel, the cave, the Mother, the lab, the source and the ending.

const Cave := preload("res://scripts/game/cave.gd")
const Egg := preload("res://scripts/game/egg.gd")
const Mother := preload("res://scripts/game/mother.gd")


func shoot_at(at: Vector3, time: float) -> void:
	look_at(at)
	await wait(0.08)
	Input.action_press("fire")
	await wait(time)
	Input.action_release("fire")


func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	v["has"] = true
	v["on"] = true
	st["hour"] = 9.0
	clear_foes()
	# intel comes from the attacks
	game.start_raid(1)
	var r: Node3D = game.foes.values()[0]
	r.take_hit(500.0, 0.0, Vector3.ZERO, 1)
	var bag: Dictionary = game.bags.values()[0]
	check("a dead raider has intel on them", int(bag["has"].get("intel", 0)) == 1, bag["has"])
	put(bag["pos"] + Vector3(0.4, 0.1, 0))
	game.do("bag", bag["id"])
	check("you pick it up", v["pack"]["intel"] == 1)
	put(Vector3(4.0, 0.05, 2.9))
	game.do("make", "fire")
	check("no Fire Bombs before you know about fire", v["pack"]["fire"] == 0)
	v["pack"]["intel"] = 3
	game.do("intel")
	check("3 intel: they're afraid of fire", game.intel_step() == 1 and st["intel"] == 3)
	await wait(0.5)
	check("the board shows what you've found out", game.hud.panel_kind == "intel")
	game.hud.close_panel()
	st["scrap"] = 60
	game.do("make", "fire")
	game.do("make", "charge")
	check("Fire Bombs yes, Blast Charges not yet", v["pack"]["fire"] == 1 and v["pack"]["charge"] == 0)
	v["pack"]["intel"] = 3
	game.do("intel")
	game.do("make", "charge")
	check("6 intel: the cave, and Blast Charges", game.intel_step() == 2 and v["pack"]["charge"] == 1)
	v["pack"]["intel"] = 3
	game.do("intel")
	check("9 intel: the Mother's heart", game.intel_step() == 3)
	game.hud.close_panel()
	# fire scares them
	var m: Node3D = game.spawn_foe("stalker", Vector3(0, 0, 26))
	m.mode = Monster.HUNT
	m.angry_t = 99.0
	put(Vector3(0, 0.05, 14))
	game.me.choose(6)
	await wait(0.6)
	look_at(Vector3(0, 0.6, 20))
	await wait(0.1)
	Input.action_press("fire")
	await wait(0.1)
	Input.action_release("fire")
	var ran: float = await until(func() -> bool: return m.mode == Monster.FLEE, 6.0)
	check("throw a Fire Bomb and monsters run", ran >= 0.0 and v["pack"]["fire"] == 0, "%.1f s" % ran)
	clear_foes()
	# the cave is shut until it's blown open
	check("the cave's grown shut", game.world.cave.plug != null and not st["cave"])
	put(Vector3(-71.5, 0.05, -71.5))
	game.me.choose(5)
	look_at(Vector3(-74, 0.0, -74))
	await wait(0.5)
	Input.action_press("fire")
	await wait(0.1)
	Input.action_release("fire")
	await wait(0.2)
	check("a Blast Charge goes down at the mouth", game.traps.size() == 1)
	put(Vector3(-55, 0.05, -55))
	var boom: float = await until(func() -> bool: return st["cave"], 8.0)
	check("it blows the cave open", boom > 4.0, "%.1f s" % boom)
	await wait(0.5)
	var eggs := 0
	var ma: Node3D = null
	for uid: int in game.foes:
		eggs += 1 if game.foes[uid] is Egg else 0
		if game.foes[uid] is Mother:
			ma = game.foes[uid]
	check("eggs, guards and the Mother are inside", eggs == 12 and ma != null and game.cave_foes() == 5, "%d eggs, %d guards" % [eggs, game.cave_foes()])
	# walk in through the mouth with the real controls
	put(Vector3(-70.5, 0.05, -70.5))
	look_at(Vector3(-80, 1.6, -78.5))
	Input.action_press("forward")
	var inn: float = await until(func() -> bool: return Cave.inside(game.me.global_position) and game.me.global_position.x < -77.0, 5.0)
	Input.action_release("forward")
	check("you can walk in", inn > 0.0, game.me.global_position)
	for uid: int in game.foes.keys():
		if game.foes[uid] is Monster:
			game.remove_foe(game.foes[uid])
	# an egg hatches if you come close
	put(Vector3(-80, 0.05, -102))
	var hatched: float = await until(func() -> bool: return game.cave_foes() > 0, 6.0)
	check("come too close to an egg and it hatches", hatched > 0.0, "%.1f s" % hatched)
	for uid: int in game.foes.keys():
		if not game.foes[uid] is Mother:
			game.remove_foe(game.foes[uid])
	fresh()
	v["on"] = true
	# the Mother
	put(Vector3(-105.5, 0.05, -110.5))
	game.me.take_gun("rifle")
	var woke: float = await until(func() -> bool: return ma.mode != Mother.SLEEP, 3.0)
	check("the Mother wakes up", woke >= 0.0 and await until(func() -> bool: return st["boss"] > 0.0, 1.0) >= 0.0)
	var hit: float = await until(func() -> bool: return v["hp"] < 100.0, 14.0)
	check("stand still and she hits you", hit > 0.0, "%.1f s" % hit)
	var before: float = ma.hp
	fresh()
	await shoot_at(ma.global_position + Vector3(0, 3.4, 0), 0.5)
	check("bullets hurt her a little", ma.hp < before, "%d of %d" % [ma.hp, ma.max_hp])
	var opened: float = -1.0
	for i in 60 * 26:
		fresh()
		if ma.mode == Mother.OPEN and ma._open > 0.9:
			opened = i / 60.0
			break
		await get_tree().physics_frame
	check("she screams and her chest opens", opened >= 0.0, "%.1f s" % opened)
	before = ma.hp
	game.me.fill("rifle")
	await wait(0.1)
	await shoot_at(ma.get_node(ma.get_path_to(ma._heart)).global_position, 0.4)
	check("shoot the heart: it hurts a lot", before - ma.hp > 250.0, "%d damage" % (before - ma.hp))
	ma.hp = 100.0
	ma.take_hit(900.0, 0.0, Vector3.ZERO, 1)
	var gone: float = await until(func() -> bool: return not st["mother"], 8.0)
	check("she dies", gone > 0.0)
	check("but that isn't the end", not st["won"])
	await wait(0.3)
	check("the lab opens up behind her", game.world.cave.curtain == null)
	# the lab and the truth
	fresh()
	put(Vector3(-118.4, 0.05, -87.0))
	var told: float = await until(func() -> bool: return st["log"] and game.hud.telling.size() > 5, 3.0)
	check("the last recording plays", told >= 0.0)
	v["pack"]["charge"] = 0
	put(Cave.CRATE + Vector3(-1.1, -0.5, 0))
	game.do("charges")
	check("there are charges in the lab", v["pack"]["charge"] == 1)
	game.me.slot = 0
	game.me.choose(5)
	put(Vector3(-119.6, 0.05, -86.2))
	look_at(Cave.SOURCE)
	await wait(0.5)
	Input.action_press("fire")
	await wait(0.1)
	Input.action_release("fire")
	await wait(0.3)
	check("put one by the tank", game.traps.size() == 1)
	put(Vector3(-110, 0.05, -108))
	var won: float = await until(func() -> bool: return st["won"], 9.0)
	check("the source blows up and you win", won > 3.0, "%.1f s" % won)
	var end: float = await until(func() -> bool: return game.hud.panel_kind == "over", 34.0)
	check("the fog lifts and the ending plays to the end", end > 15.0 and game.world.clear >= 1.0, "%.0f s" % end)
