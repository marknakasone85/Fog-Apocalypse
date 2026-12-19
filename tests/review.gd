extends "res://tests/base.gd"
## Pokes at suspected holes in the rules and prints what really happens (FACT lines). Not a pass/fail test.

const V := preload("res://scripts/data/vehicles.gd")
const Trader := preload("res://scripts/game/trader.gd")


func fact(what: String, value: Variant) -> void:
	print("FACT %s: %s" % [what, str(value)])


func the(kind: String) -> int:
	for id: int in game.st["cars"]:
		if game.st["cars"][id]["kind"] == kind:
			return id
	return 0


func park(kind: String, at: Vector3, yaw: float, hp: float) -> int:
	var id := the(kind)
	var i: Dictionary = game.st["cars"][id]
	i["run"] = hp > 0.0
	i["hp"] = hp
	i["fuel"] = 60.0
	i["pos"] = at
	(i["seats"] as Array).fill(0)
	game.cars[id].global_position = at
	game.cars[id].yaw = yaw
	game.cars[id].rotation.y = yaw
	game.cars[id].speed = 0.0
	game.cars[id].vel = Vector3.ZERO
	return id


func hunters(n: int, around: Vector3) -> void:
	for k in n:
		var m: Node3D = game.spawn_foe("stalker", around + Vector3(k * 1.3 - n * 0.65, 0, 3.0 + (k % 3)))
		m.mode = Monster.HUNT
		m.angry_t = 999.0
		m.role = 0


func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	v["has"] = true
	v["on"] = true
	clear_foes()
	# --- food and water: what's out there, and what people need
	var kinds := {}
	for c: Dictionary in game.world.containers:
		kinds[c["kind"]] = int(kinds.get(c["kind"], 0)) + 1
	var gives := {"food": 0.0, "water": 0.0, "scrap": 0.0, "medikit": 0.0}
	for k: String in kinds:
		for e: Array in GD.LOOT[k]:
			if gives.has(e[0]):
				gives[e[0]] += float(e[1]) * (e[2] + e[3]) * 0.5 * kinds[k]
	var day: float = GD.DAY_LEN + GD.NIGHT_LEN
	fact("places to search", "%d cupboards in %d places" % [game.world.containers.size(), GD.PLACES.size()])
	fact("searching EVERYTHING once gives about", "%d food, %d water, %d scrap, %d medikits" % [gives["food"], gives["water"], gives["scrap"], gives["medikit"]])
	fact("each morning comes back about", "%d food, %d water (if everything was empty)" % [gives["food"] * GD.RESTOCK, gives["water"] * GD.RESTOCK])
	fact("one player needs per day", "%.1f food and %.1f water (more when running)" % [day * GD.FOOD_DRAIN / GD.FOOD_GIVES, day * GD.WATER_DRAIN / GD.WATER_GIVES])
	fact("masks on the hooks at the start", st["masks"])
	# --- the trader
	st["hour"] = 10.0
	await get_tree().process_frame
	var t: Node3D = game.send_trader(true)
	await wait(1.0)
	fact("a FAKE trader shows a lantern", t.has_node("Lantern"))
	var before: int = st["no_trader"]
	t.take_hit(500.0, 0.0, Vector3.ZERO, 1)
	fact("shooting a FAKE trader dead in one shot is punished as killing a real one", st["no_trader"] != before)
	clear_foes()
	# --- the door: one person fixing against a big night
	st["day"] = 7
	st["hour"] = 21.5
	st["door_hp"] = 100.0
	put(Vector3(0, 0.05, 2.6))
	hunters(12, Vector3(0, 0, 6))
	var low := 100.0
	for k in 120:
		await wait(0.25)
		game.do("fix")
		low = minf(low, st["door_hp"])
	fact("night 7, 12 monsters on the door, ONE player holding E for 30 s: lowest the door got", "%d%%" % low)
	st["door_hp"] = 100.0
	var broke: float = await until(func() -> bool: return st["broken"], 60.0)
	fact("the same door with nobody fixing it breaks after", "%.0f s" % broke)
	clear_foes()
	st["broken"] = false
	st["door_open"] = false
	st["door_hp"] = 100.0
	await wait(1.0)
	# --- a car parked across the door
	park("car", Vector3(0, 0.05, 5.75), PI * 0.5, 420.0)
	await wait(0.5)
	fact("a car put across the door ends up at z", "%.1f (the door is at 4.3)" % game.cars[the("car")].global_position.z)
	hunters(8, Vector3(0, 0, 9))
	await wait(30.0)
	fact("night 7, 8 monsters, a car parked across the door, nobody fixing, 30 s: door", "%d%%, car %d of 420" % [st["door_hp"], st["cars"][the("car")]["hp"]])
	clear_foes()
	# --- walking through a vehicle
	st["hour"] = 12.0
	park("humvee", Vector3(40, 0.05, 60), PI * 0.5, 800.0)
	put(Vector3(40, 0.05, 64))
	game.me.yaw = 0.0
	game.me.pitch = 0.0
	Input.action_press("forward")
	await wait(2.5)
	Input.action_release("forward")
	fact("walking straight at a parked Humvee from z=64, you end up at z", "%.1f (the Humvee is at 60)" % game.me.global_position.z)
	clear_foes()
	st["hour"] = 12.0
	await wait(0.5)
	# --- a wrecked Ark
	var ark := park("truck", Vector3(30, 0.05, 40), 0.0, 0.0)
	put(Vector3(33, 0.1, 40))
	game.do("ride", ark)
	await wait(0.3)
	v["on"] = false
	fresh()
	hunters(4, Vector3(30, 0, 40))
	await wait(12.0)
	fact("12 s in a WRECKED Ark, 4 monsters attacking, no mask: health", "%d of 100, in the driver's seat=%s" % [v["hp"], game.me.riding == ark])
	game.do("leave")
	clear_foes()
	await wait(0.3)
	v["dead"] = false
	v["torn"] = 0
	fresh()
	v["on"] = true
