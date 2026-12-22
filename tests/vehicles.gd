extends "res://tests/base.gd"
## The vehicles: fix them, get in, drive, run monsters over, shoot the guns, fuel, the back, upgrades.

const V := preload("res://scripts/data/vehicles.gd")


func the(kind: String) -> int:
	for id: int in game.st["cars"]:
		if game.st["cars"][id]["kind"] == kind:
			return id
	return 0


func move(id: int, at: Vector3, yaw: float) -> void:
	var c: Node3D = game.cars[id]
	c.global_position = at
	c.yaw = yaw
	c.speed = 0.0
	c.vel = Vector3.ZERO
	game.st["cars"][id]["pos"] = at


func tap(action: String) -> void:
	Input.action_press(action)
	await wait(0.08)
	Input.action_release(action)
	await wait(0.12)


func get_in(id: int) -> void:
	put(game.cars[id].global_transform * Vector3(-game.cars[id].d["half"].x - 0.9, 0.1, 0))
	game.do("ride", id)
	await wait(0.2)


func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	var pack: Dictionary = v["pack"]
	var me: Node3D = game.me
	v["has"] = true
	v["on"] = true
	st["hour"] = 11.0
	clear_foes()
	check("five vehicles out there", st["cars"].size() == 5 and game.cars.size() == 5)
	var car := the("car")
	var i: Dictionary = st["cars"][car]
	# fix it with the real controls
	put(game.cars[car].global_transform * Vector3(-2.0, 0.1, 0))
	look_at(game.cars[car].global_position + Vector3(0, 0.9, 0))
	await wait(0.2)
	check("you're told it's broken down", me.target.get("kind", "") == "car" and "broken" in str(me.target.get("text", "")), me.target.get("text", me.target))
	check("  ... and how much scrap gets it going", "2 scrap gets it running" in str(me.target.get("long", "")), me.target)
	pack["scrap"] = 0
	game.do("carfix", car)
	check("no scrap, no fixing", not i["run"])
	pack["scrap"] = 8
	Input.action_press("use")
	var ran: float = await until(func() -> bool: return i["run"], 8.0)
	Input.action_release("use")
	check("hold E with scrap and it runs, in a second or two", ran > 0.3 and ran < 2.0 and pack["scrap"] >= 5, "%.1f s, %d scrap left" % [ran, pack["scrap"]])
	await wait(0.2)
	await tap("use")
	check("E again and you're driving", me.riding == car and me.seat == 0)
	# drive down the road
	move(car, Vector3(-84, 0.05, 19), PI * 0.5)
	await wait(0.2)
	var f0: float = i["fuel"]
	Input.action_press("forward")
	var top := 0.0
	for k in 60 * 5:
		top = maxf(top, game.cars[car].speed)
		await get_tree().physics_frame
	check("it drives, and gets up to speed", top > 15.0 and game.cars[car].global_position.x < -130.0, "%.1f m/s, at x=%.0f" % [top, game.cars[car].global_position.x])
	check("you go with it", me.global_position.distance_to(game.cars[car].global_position) < 2.0)
	check("it uses fuel", i["fuel"] < f0, "%.1f%% used" % (f0 - i["fuel"]))
	var y0: float = game.cars[car].yaw
	Input.action_press("left")
	await wait(0.8)
	Input.action_release("left")
	Input.action_release("forward")
	check("it steers", absf(wrapf(game.cars[car].yaw - y0, -PI, PI)) > 0.4, game.cars[car].yaw - y0)
	Input.action_press("back")
	await until(func() -> bool: return game.cars[car].speed <= 0.1, 5.0)
	Input.action_release("back")
	await wait(0.3)
	# into a wall
	move(car, Vector3(0, 0.05, 30), 0.0)
	var h0: float = i["hp"]
	Input.action_press("forward")
	await wait(3.4)
	Input.action_release("forward")
	check("it can't drive through the bunker, and a crash hurts it", game.cars[car].global_position.z > 5.5 and i["hp"] < h0, "z=%.1f, %d damage" % [game.cars[car].global_position.z, h0 - i["hp"]])
	await tap("use")
	await wait(0.2)
	check("E and you're out, next to it", me.riding == 0 and me.global_position.distance_to(game.cars[car].global_position) < 3.5 and me.global_position.y < 0.5)
	# over a monster
	i["hp"] = 420.0
	clear_foes()
	move(car, Vector3(-84, 0.05, 19), PI * 0.5)
	await get_in(car)
	var m: Node3D = game.spawn_foe("stalker", Vector3(-124, 0, 19))
	m.rest = 99.0
	Input.action_press("forward")
	var hit: float = await until(func() -> bool: return m.hp < m.max_hp or not is_instance_valid(m), 6.0)
	Input.action_release("forward")
	check("run a monster over", hit > 0.0 and m.hp < 60.0, "%d health left" % m.hp)
	check("it costs the car a bit", i["hp"] < 420.0, i["hp"])
	Input.action_press("back")
	await wait(1.5)
	Input.action_release("back")
	# cargo
	clear_foes()
	pack["food"] = 4
	pack["scrap"] = 9
	await tap("use")
	game.do("boot", car)
	check("put things in the back", pack["food"] == 0 and pack["scrap"] == 0 and game.boot_count(i) == 13, i["cargo"])
	game.do("boot", car)
	check("and take them out again", pack["food"] == 4)
	game.do("boot", car)
	move(car, Vector3(0, 0.05, 14), 0.0)
	put(Vector3(0, 0.1, 17.2))
	var food: int = st["food"]
	game.do("boot", car)
	check("park by the bunker and it all goes inside", st["food"] == food + 4 and game.boot_count(i) == 0)
	# fuel
	i["fuel"] = 10.0
	put(game.world.pumps + Vector3(0, -1.0, 1.6))
	game.do("pump")
	check("fuel from the Gas Station", pack["fuel"] == 1 and st["pump"] == 3)
	put(Vector3(0, 0.1, 17.2))
	game.do("carfuel", car)
	check("pour it in", i["fuel"] > 50.0 and pack["fuel"] == 0, i["fuel"])
	# upgrades
	st["scrap"] = 200
	put(Vector3(3.2, 0.05, -1.5))
	for u: String in V.ALL["car"]["fits"]:
		game.do("carup", [car, u])
	await wait(0.3)
	var d: Dictionary = game.cars[car].d
	check("fit everything to the car", (i["ups"] as Array).size() == 7 and d["speed"] > 23.0 and d["hp"] > 600.0 and d["ram"] == 2.0 and d["air"], i["ups"])
	game.do("carup", [the("truck"), "ram"])
	check("only if it's parked at home", st["cars"][the("truck")]["ups"].is_empty())
	# sealed: no mask needed
	v["on"] = false
	fresh()
	await get_in(car)
	await wait(2.0)
	check("a sealed cabin: breathe without a mask", v["hp"] > 99.0, v["hp"])
	# the gun on the roof
	await tap("knife")
	check("X swaps seats", me.seat == 1)
	game.do("seat", 2)
	await wait(0.2)
	check("there's a gunner's seat now", me.seat_kind() == "gun")
	move(car, Vector3(0, 0.05, 19), 0.0)
	m = game.spawn_foe("brute", Vector3(22, 0, 21))
	m.rest = 99.0
	await wait(0.4)
	var d3: Vector3 = m.global_position + Vector3(0, 1.4, 0) - me.cam.global_position
	me.yaw = atan2(-d3.x, -d3.z)
	me.pitch = atan2(d3.y, Vector2(d3.x, d3.z).length())
	await wait(0.4)
	Input.action_press("fire")
	await wait(0.6)
	Input.action_release("fire")
	check("the roof gun hits hard", m.max_hp - m.hp > 180.0, "%d damage" % (m.max_hp - m.hp))
	await tap("use")
	# the Ark: claws hit the metal, not you
	clear_foes()
	fresh()
	var ark := the("truck")
	st["cars"][ark]["run"] = true
	st["cars"][ark]["hp"] = 1900.0
	move(ark, Vector3(30, 0.05, 25), 0.0)
	await get_in(ark)
	m = game.spawn_foe("stalker", Vector3(33.5, 0, 25))
	m.mode = Monster.HUNT
	m.angry_t = 99.0
	var banged: float = await until(func() -> bool: return st["cars"][ark]["hp"] < 1899.0, 10.0)
	check("in the Ark they claw the metal, not you", banged >= 0.0 and v["hp"] > 99.0, "%.1f s" % banged)
	check("and you can breathe", not game.in_fog(me))
	st["cars"][ark]["hp"] = 0.0                      # wrecked: it keeps nothing out
	st["cars"][ark]["run"] = false
	var hurt: float = await until(func() -> bool: return v["hp"] < 99.0, 8.0)
	check("a WRECKED Ark doesn't protect you", hurt >= 0.0 and game.in_fog(me), "%.1f s" % hurt)
	st["cars"][ark]["hp"] = 1900.0
	st["cars"][ark]["run"] = true
	fresh()
	await tap("use")
	# a quad bike is no protection
	clear_foes()
	var atv := the("atv")
	v["on"] = true
	move(atv, Vector3(40, 0.05, 25), 0.0)
	await get_in(atv)
	m = game.spawn_foe("stalker", Vector3(42.5, 0, 25))
	m.mode = Monster.HUNT
	m.angry_t = 99.0
	var bit: float = await until(func() -> bool: return v["hp"] < 99.0, 10.0)
	check("on the quad bike they get you", bit >= 0.0, "%.1f s" % bit)
	# you can't walk through one, and nothing on wheels fits in the doorway
	clear_foes()
	game.do("leave")
	await wait(0.3)
	fresh()
	move(the("humvee"), Vector3(40, 0.05, 60), PI * 0.5)
	st["cars"][the("humvee")]["run"] = true
	st["cars"][the("humvee")]["hp"] = 800.0
	put(Vector3(40, 0.05, 64))
	me.yaw = 0.0
	Input.action_press("forward")
	await wait(2.5)
	Input.action_release("forward")
	check("you can't walk through a vehicle", me.global_position.z > 61.0, me.global_position.z)
	move(atv, Vector3(0, 0.05, 16), 0.0)
	await get_in(atv)
	Input.action_press("forward")
	await wait(2.5)
	Input.action_release("forward")
	check("nothing on wheels gets into the bunker's doorway", game.cars[atv].global_position.z > 9.0, game.cars[atv].global_position.z)
	# a car parked across the way to the door keeps nothing out (they climb over it)
	game.do("leave")
	await wait(0.4)
	clear_foes()
	st["hour"] = 22.0
	st["door_hp"] = 100.0
	var car_was: Vector3 = game.cars[car].global_position
	var yaw_was: float = game.cars[car].yaw
	move(car, Vector3(0, 0.05, 11.2), PI * 0.5)
	put(Vector3(0, 0.05, 1.0))
	for k in 4:
		var hm: Node3D = game.spawn_foe("stalker", Vector3(k * 1.5 - 2.2, 0, 16))
		hm.mode = Monster.HUNT
		hm.angry_t = 999.0
	var bashed: float = await until(func() -> bool: return st["door_hp"] < 99.0, 25.0)
	check("a car parked in front of the door keeps nothing out", bashed >= 0.0, "%.1f s, door %d" % [bashed, st["door_hp"]])
	clear_foes()
	move(car, car_was, yaw_was)
	st["hour"] = 12.0
	st["door_hp"] = 100.0
	fresh()
	await wait(0.3)
	# the golf cart is quiet; an engine isn't
	clear_foes()
	game.do("leave")
	await wait(0.3)
	check("the map fills in", st["seen"].size() >= 1, st["seen"].keys())
	game._save()
	var saved: Dictionary = Profile.read_save()["st"]["cars"][car]
	check("vehicles are saved where you left them", saved["ups"].size() == 7 and (saved["pos"] as Vector3).distance_to(Vector3(0, 0, 19)) < 2.0, saved["pos"])
