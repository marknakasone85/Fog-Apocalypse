extends Node3D
## The game itself. The host runs the world (time, fog, monsters, raiders, food, traps) and everybody gets copies:
##   st      the bunker and the time (6 times a second)        vit     everybody's health, food, pack (6 times a second)
##   moves   where people and foes are (15 times a second)     lists   traps, bags, emptied cupboards (when they change)
## Friends send the host where they are (_c_move) and what they'd like to do (_c_do); the host decides.

const GD := preload("res://scripts/data/game_data.gd")
const World := preload("res://scripts/game/world.gd")
const Bunker := preload("res://scripts/game/bunker.gd")
const Player := preload("res://scripts/game/player.gd")
const Foe := preload("res://scripts/game/foe.gd")
const Monster := preload("res://scripts/game/monster.gd")
const Raider := preload("res://scripts/game/raider.gd")
const Props := preload("res://scripts/game/props.gd")
const Cave := preload("res://scripts/game/cave.gd")
const Egg := preload("res://scripts/game/egg.gd")
const Mother := preload("res://scripts/game/mother.gd")
const Car := preload("res://scripts/game/car.gd")
const V := preload("res://scripts/data/vehicles.gd")
const Trader := preload("res://scripts/game/trader.gd")
const Gore := preload("res://scripts/game/gore.gd")
const Story := preload("res://scripts/data/story.gd")
const Finale := preload("res://scripts/game/finale.gd")
const Rebuild := preload("res://scripts/game/rebuild.gd")
const Death := preload("res://scripts/game/death.gd")
const Fx := preload("res://scripts/game/fx.gd")
const Hud := preload("res://scripts/game/hud.gd")

var world: World
var fx: Fx
var gore: Gore
var hud: Hud
var rebuild: Rebuild
var me: Player
var diff: Dictionary = GD.DIFFICULTY["normal"]
var host := true
var people_nodes := {}          # peer id -> Player
var vit := {}                   # peer id -> vitals (see _new_vitals)
var foes := {}                  # uid -> Foe
var traps := {}                 # id -> {id, kind, pos, yaw, hp, on, ammo, node, ...}
var bags := {}                  # id -> {id, pos, has, node}
var empty := {}                 # container index -> true
var st := {"day": 1, "hour": GD.START_HOUR, "door_open": false, "door_hp": GD.DOOR_HP, "door_t": 0.0, "broken": false, "shut": [false, false],
	"fog": 0.0, "food": 4, "water": 4, "scrap": 6, "masks": 1, "medikits": 2, "vision": 1, "raid": 0, "over": false,
	"intel": 0, "cave": false, "boss": -1.0, "mother": true, "log": false, "won": false, "kills": 0, "raiders": 0, "revives": 0,
	"mods": {}, "flamer": false, "plasma": false, "drop": Vector3.ZERO, "radio_day": 0, "no_trader": 0,
	"cars": {}, "seen": {}, "pump": 4, "papers": {}, "met": {},
	"after": false, "after_day": 0, "built": {}, "rebuilt": false,       # after the fog: the day it lifted, scrap put into each project
	"head": false}                  # this game was started after the fog, from the menu (GD.HEAD_START)
var density := 0.05
var paused_by_me := false
var _flares: Array = []         # [where, until (game time)]: light that stops a pale one
var _shared := false            # the hit being dealt right now is nobody's in particular (see reward())

var _ready_peers := {}          # friends whose game has loaded
var _next_uid := 1
var _send_t := 0.0
var _move_t := 0.0
var _spawn_t := 0.0
var _was_night := false
var _tidy_t := 5.0
var _raid_hour := -1.0
var _raid_dir := 1.0
var _raid_told := false
var _over_t := 0.0
var _hit_by := {}               # player -> {foe uid: [kind, when]}: who's been at them lately (for "killed by")
var _death_n := 0               # every death gets a number (vit.by.n), so each computer shows each one once
var _scene_t := 0.0             # a monster is still busy with somebody until then: "the fog wins" waits for it
var deaths := {}                # player -> Death: the scenes playing on this computer
var _lists_dirty := false
var _gun_cache := {}
var _fire_budget := {}          # peer id -> game time their gun is ready again
var _time := 0.0                # seconds played (stops when paused)
var _geiger := 0.0
var _howl_t := 20.0
var _heard_night := false
var _chorus := 0
var _chorus_t := 0.0
var _bang_t := 0.0
var _probe_t := 0.0
var _loaded_packs := {}
var _busy := false
var _acts: Array = []           # a friend: [number, kind, arg] the host hasn't confirmed yet
var _act_seq := 0
var _act_at := {}               # number -> when it was pressed (ms), for the connection log
var _acts_t := 0.0
var _acts_done := {}            # the host: friend -> the last number done
var _told := {}                # "s/0/hour", "c/3/fuel", "v/1/hp" -> what the friends were last told (host)
var _resend := {}              # the same -> how many more times it goes out
var _turn := 0
var _welcomed := {}             # friend -> when they were last sent everything
var _got_state := false         # a friend: the first news from the host is here
var _hello_t := 0.0
var _win_stats := {}
var _pids := {}                 # peer id -> who they are (Profile.player_id)
var _gone := {}                 # who -> what they had when they dropped out: they get it back if they rejoin
var cars := {}                  # id -> Car (what's in them is in st["cars"])
var _noise_t := 0.0
var fires := {}                 # id -> {pos, t}: burning ground
var _dangers: Array = []        # [time left, where, how wide, damage, kind]: the Mother's blows on their way
var _mother: Mother = null
var _scare_t := 30.0
var _cave_seen := false
var hush := false               # what's being done now makes no noise
var _trader_hour := -1.0
var _trader_fake := false
var _drop_bag := 0
var _filled := false
var _grow_t := 6.0
var _intel_tonight := 0


func _ready() -> void:
	name = "Game"
	host = multiplayer.is_server()
	diff = GD.DIFFICULTY[Net.cfg["difficulty"]]
	world = World.new()
	world.name = "World"
	add_child(world)
	fx = Fx.new()
	fx.name = "Fx"
	add_child(fx)
	gore = Gore.new()
	gore.name = "Gore"
	add_child(gore)
	world.build(int(Net.cfg["seed"]), host)
	rebuild = Rebuild.new()
	rebuild.name = "Rebuild"
	rebuild.game = self
	add_child(rebuild)
	hud = Hud.new()
	hud.name = "Hud"
	hud.game = self
	add_child(hud)
	Net.roster_changed.connect(_people_changed)
	Net.player_left.connect(_friend_left)
	if host:
		st["cars"] = V.fresh()
		for c: int in st["cars"]:
			st["cars"][c]["run"] = st["cars"][c]["hp"] >= V.DRIVES_AT
			st["cars"][c]["hp"] *= V.stat(st["cars"][c]["kind"], [])["hp"] / 100.0
		if Net.cfg["load"]:
			_load_save()
		elif Net.cfg.get("after", false):        # from the menu, straight to after the fog: as if she'd been killed on day 5
			var hs: Dictionary = GD.HEAD_START
			st.merge({"head": true, "won": true, "day": hs["day"], "cave": true, "mother": false, "log": true, "food": hs["food"], "water": hs["water"],
				"scrap": hs["scrap"], "medikits": hs["medikits"]}, true)
		_plan_day()
		if Settings.has_arg("hour"):
			st["hour"] = float(Settings.arg("hour"))
		if Settings.has_arg("day"):
			st["day"] = int(Settings.arg("day"))
		_was_night = is_night()
	_people_changed()
	if host:
		if st["won"]:                        # a game that was won (or one started after the fog) goes on from the next morning
			go_on(not st["head"])
		for i in int(GD.day_monsters(st["day"]) * share()):
			_spawn_monster(false)
		tell("msg", ["DAY %d. Find food and water before dark." % st["day"] if not st["after"] else "DAY %d. No fog. Rebuild the valley." % st["day"], "big"])
		if int(st["day"]) == 1 and not Net.cfg["load"]:
			tell("story", [Story.NOTICE])
	else:
		_c_ready.rpc_id(1)
	Sfx.music_play("battle")
	Sfx.music_intensity(0.0)
	if Settings.has_arg("restart-after") or Settings.has_arg("busy"):
		_built_check()
	if Settings.has_arg("test"):               # tests/<name>.gd plays the game and checks the rules
		var n: Node = (load("res://tests/%s.gd" % Settings.arg("test").validate_filename()) as GDScript).new()
		n.set("game", self)
		add_child(n)


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ================================================================= people
## For tools/check_build.sh, which plays the built app (where a mistake that the editor only logs is a crash).
## --restart-after=S (the host): S seconds after a friend is in, "Try again" from a click's place in the frame.
## --busy (a friend): sends something every frame, so there's always a message on its way when that happens.
func _built_check() -> void:
	if Settings.has_arg("busy"):
		_busy = true
		return
	if Settings.has_arg("restarted"):
		return
	while is_inside_tree() and _ready_peers.is_empty():
		await get_tree().physics_frame
	await get_tree().create_timer(float(Settings.arg("restart-after", "4"))).timeout
	if not is_inside_tree():
		return
	Settings.args["restarted"] = "1"
	await get_tree().physics_frame
	print("CHECK the host presses Try again")
	Net.restart({"difficulty": "normal", "seed": 11, "load": false})


func _friend_left(id: int) -> void:
	_ready_peers.erase(id)
	_acts_done.erase(id)
	_welcomed.erase(id)


func _new_vitals() -> Dictionary:
	return {"hp": GD.HP, "armor": 0.0, "food": 85.0, "water": 85.0, "has": false, "on": false, "dead": false, "xp": 0,
		"torn": 0, "pack": {"food": 0, "water": 0, "scrap": 0, "medikit": 0, "lure": 0, "turret": 0, "shock": 0, "charge": 0, "fire": 0, "mask": 0, "intel": 0,
			"mine": 0, "sensor": 0, "lamp": 0, "flare": 2, "filter": 0, "mil": 0, "fuel": 0}, "glass": 100.0, "filter": GD.FILTER_LIFE, "down": 0.0,
		"by": {}}               # what killed them last: {n, kind, uid, pack: {kind: how many more}, scene} (see _killers)


func _people_changed() -> void:
	if not is_inside_tree():
		return
	var ids: Array = Net.players.keys()
	var mine := multiplayer.get_unique_id()
	for id: int in ids:
		if people_nodes.has(id):
			continue
		var p := Player.new()
		people_nodes[id] = p
		p.start(self, id, id == mine, ids.find(id))
		add_child(p)
		p.global_position = Vector3(-1.4 + 1.1 * (ids.find(id) % 4), 0.1, 0.8)
		if id == mine:
			me = p
		_pids[id] = Net.player_pid(id)
		if host or not vit.has(id):
			vit[id] = _new_vitals()
		var back := false
		if host and _gone.has(_pids[id]):                 # their Wi-Fi dropped and they're back
			_merge_vitals(vit[id], _gone[_pids[id]])
			_gone.erase(_pids[id])
			back = true
			Net.note("%s is back: they get their things again." % Net.player_name(id))
		elif host and _loaded_packs.has(_pids[id]):
			_merge_vitals(vit[id], _loaded_packs[_pids[id]])
		elif host and _loaded_packs.has(Net.player_name(id)):      # (saves from before 0.4.1 went by name)
			_merge_vitals(vit[id], _loaded_packs[Net.player_name(id)])
		if host and st["head"]:              # (started after the fog: everybody has a few levels and a mask of their own)
			vit[id]["xp"] = maxi(int(vit[id]["xp"]), GD.level_xp(GD.HEAD_START["level"]))
			vit[id]["hp"] = maxf(vit[id]["hp"], max_hp(id))
			vit[id]["has"] = true
		if host and not back and people_nodes.size() > 1 and vit[id]["has"] == false:
			st["masks"] += 1                 # a mask on the hooks for everybody who turns up
		if host and id != mine:
			tell("msg", ["%s is back, with everything they had" % Net.player_name(id) if back else "%s is in the bunker" % Net.player_name(id), "good" if back else ""])
	for id: int in people_nodes.keys():
		if not ids.has(id):
			(people_nodes[id] as Node).queue_free()
			people_nodes.erase(id)
			if host and vit.has(id) and _pids.has(id):
				_gone[_pids[id]] = vit[id].duplicate(true)
			vit.erase(id)
			_pids.erase(id)


## Everybody who's alive.
func people() -> Array:
	var out: Array = []
	for id: int in people_nodes:
		if vit.has(id) and not vit[id]["dead"]:
			out.append(people_nodes[id])
	return out


func nearest_person(at: Vector3, within: float) -> Node3D:
	var best: Node3D = null
	for p: Node3D in people():
		var d := at.distance_to(p.global_position)
		if d < within:
			within = d
			best = p
	return best


func my() -> Dictionary:
	return vit.get(multiplayer.get_unique_id(), _new_vitals())


func is_night() -> bool:
	return st["hour"] >= GD.DUSK or st["hour"] < GD.DAWN


func way_in() -> bool:
	return world.bunker.door_is_open()


# ================================================================= every frame
func _process(delta: float) -> void:
	_time += delta
	if host and not st["over"] and not st["won"]:
		_host_tick(delta)
	for uid: int in foes:
		(foes[uid] as Foe).show_me(delta)
	if not host:
		for id: int in fires.keys():
			fires[id]["t"] -= delta
			if fires[id]["t"] <= 0.0:
				fires.erase(id)
	_show_cars(delta)
	_show_world(delta)
	_show_traps(delta)
	_net_send(delta)
	if Settings.has_arg("probe"):
		_probe(delta)


func _physics_process(delta: float) -> void:
	if host and world.nav_ready and not st["over"] and not st["won"]:
		for uid: int in foes.keys():
			if foes.has(uid):
				(foes[uid] as Foe).think(delta)


## The vehicles, and everybody sitting in them.
func _show_cars(delta: float) -> void:
	for id: int in st["cars"]:
		var i: Dictionary = st["cars"][id]
		if not cars.has(id):
			var c := Car.new()
			c.setup(self, id, i["kind"])
			cars[id] = c
			add_child(c)
			c.global_position = i["pos"] + Vector3(0, 0.05, 0)
			c.yaw = i["yaw"]
			c.rotation.y = c.yaw
		(cars[id] as Car).show_me(delta)
	for pid: int in people_nodes:
		var p: Player = people_nodes[pid]
		var in_car := 0
		var seat := 0
		for id: int in st["cars"]:
			var at: int = (st["cars"][id]["seats"] as Array).find(pid)
			if at >= 0:
				in_car = id
				seat = at
		p.ride(in_car, seat, delta)
	for id: int in cars:
		(cars[id] as Car).turned = 0.0


## How fast everybody in the seat of a vehicle is really going, and things under the wheels (host).
func _run_cars(delta: float) -> void:
	_noise_t -= delta
	var listen := _noise_t <= 0.0
	if listen:
		_noise_t = 0.7
		for p: Node3D in people():           # what's been found goes on the map
			for q: Dictionary in GD.PLACES:
				if not st["seen"].has(q["id"]) and Vector2(p.global_position.x, p.global_position.z).distance_to(q["pos"]) < 34.0:
					st["seen"][q["id"]] = true
			for id: int in st["cars"]:
				if p.global_position.distance_to(st["cars"][id]["pos"]) < 26.0:
					st["cars"][id]["seen"] = true
	for id: int in cars:
		var c: Car = cars[id]
		var i: Dictionary = st["cars"][id]
		for s in (i["seats"] as Array).size():              # somebody who left the game, or died, isn't in it any more
			var who: int = i["seats"][s]
			if who != 0 and (not people_nodes.has(who) or vit[who]["dead"]):
				i["seats"][s] = 0
		if c.driver() != multiplayer.get_unique_id() and c.driver() != 0:
			i["pos"] = c.global_position
			i["yaw"] = c.yaw
		var v := absf(c.speed)
		if c.driver() != 0:
			i["fuel"] = maxf(0.0, i["fuel"] - v * delta * float(c.d["thirst"]) * {"easy": 0.6, "normal": 1.0, "hard": 1.25}[Net.cfg["difficulty"]])
		if c.kind == "golf" and c.global_position.length() < 26.0 and v < 0.5:
			i["fuel"] = minf(100.0, i["fuel"] + delta * 1.2)
		if v > 2.5:
			_under_wheels(c, i, v)
		if listen and v > 2.0 and c.driver() != 0 and float(c.d["noise"]) > 0.0:
			for m: Foe in foes_near(c.global_position, c.d["noise"]):
				if m is Monster and m.mode == Monster.CALM and not m.leaving and not m.cave:
					m.goal = wander_point(c.global_position, 6.0)        # it heard an engine
					m.rest = 0.0


func _under_wheels(c: Car, i: Dictionary, v: float) -> void:
	var h: Vector2 = c.d["half"]
	for f: Foe in foes_near(c.global_position, h.y + 2.0):
		if f.collision_layer == 0 or f is Egg or f is Mother or _time - float(c.hit_at.get(f.uid, -9.0)) < 0.7:
			continue
		var l := c.global_transform.affine_inverse() * f.global_position
		if absf(l.x) > h.x + f.radius * 0.7 or absf(l.z) > h.y + f.radius + 0.25:
			continue
		c.hit_at[f.uid] = _time
		var dmg := 8.5 * v * float(c.d["ram"])
		var heavy: float = {"crawler": 0.35, "stalker": 0.6, "brute": 2.6}.get(f.kind, 0.5)
		var from := c.global_position - c.fwd() * signf(c.speed) * 3.0
		f.take_hit(dmg, 0.0, from, c.driver(), 2 if v > 8.0 else 1)
		if f is Monster and f.mode != Monster.MELT:
			f.stun(1.3)
			f.velocity = c.fwd() * c.speed * 0.8
		sound("thud", f.global_position + Vector3.UP, 2.0, 1.0)
		hurt_car(c.id, heavy * v * (0.35 if "ram" in i["ups"] else 1.0))
		var keep := clampf(1.0 - heavy * 0.32 / float(c.d["ram"]), 0.25, 0.97)
		tell("slow", [c.id, keep], c.driver())


func hurt_car(id: int, dmg: float) -> void:
	var i: Dictionary = st["cars"][id]
	if i["hp"] <= 0.0:
		return
	i["hp"] = maxf(0.0, i["hp"] - dmg)
	if i["hp"] <= 0.0:
		i["run"] = false
		sound("door_break", i["pos"] + Vector3.UP, 0.0, 1.1)
		tell("msg", ["The %s has broken down! Fix it with scrap." % V.ALL[i["kind"]]["name"], "bad"])


func car_of(pid: int) -> int:
	for id: int in st["cars"]:
		if pid in st["cars"][id]["seats"]:
			return id
	return 0


## Parked close enough to the bunker to unload it and work on it?
func car_home(id: int) -> bool:
	return (st["cars"][id]["pos"] as Vector3).length() < 30.0


func _show_world(delta: float) -> void:
	var b := world.bunker
	var cam := me.cam if me else null
	var vision: int = me.seeing() if me else 0
	var lv: Dictionary = GD.VISION[st["vision"]]
	var sees: float = lv["night"] if vision == 1 else lv["thermal"]
	if me and vision == 2 and me.vision != 2:
		sees = 90.0                      # the infrared sight on a gun
	var edge := 0.0
	if me:
		var mp := me.global_position
		edge = clampf((maxf(absf(mp.x), absf(mp.z)) - (GD.EDGE - 8.0)) / 14.0, 0.0, 1.0)
	if me and Cave.inside(me.global_position):
		edge = 0.0
	if st["cave"] and world.cave.plug:
		world.cave.open_up()
	if not st["mother"] and world.cave.curtain:
		world.cave.open_lab()
	if st["after"]:                      # the fog has gone for good: clear air, and days and nights again
		world.clear = 1.0
	world.cycle = st["after"]
	world.set_life(green(), mended())
	density = world.show_time(st["hour"], vision, sees, edge, delta, st["fog"] if me and me.inside() else 0.0)
	b.show_state({"door_open": st["door_open"], "door_hp": st["door_hp"], "broken": st["broken"], "shut": st["shut"], "fog": st["fog"], "food": st["food"],
		"water": st["water"], "masks": st["masks"], "medikits": st["medikits"], "intel": st["intel"] * 9 / maxi(1, intel_goal(3)), "flamer": st["flamer"], "plasma": st["plasma"], "night": 1.0 - World.daylight(st["hour"]),
		"density": density, "warn": st["door_t"] > 5.0}, delta)
	world.cave.show_state(density, delta)
	_show_bodies()
	# thermal: warm bodies glow, as far as the scope sees
	if cam:
		for uid: int in foes:
			var f: Foe = foes[uid]
			f.set_hot(vision == 2 and f.global_position.distance_to(cam.global_position) < sees)
		for id: int in people_nodes:
			var p: Player = people_nodes[id]
			if p != me and p.model:
				p.set_hot(vision == 2 and p.global_position.distance_to(cam.global_position) < sees)
		for id: int in cars:
			(cars[id] as Car).set_hot(vision == 2 and (cars[id] as Car).driver() != 0 and (cars[id] as Car).global_position.distance_to(cam.global_position) < sees)
		world.grow_grass(cam.global_position, 2)
		_ambience(delta)


## People who are down and torn up: their insides, until somebody puts them back together.
func _show_bodies() -> void:
	for id: int in vit:
		var v: Dictionary = vit[id]
		if not people_nodes.has(id):
			continue
		var p: Player = people_nodes[id]
		var by: Dictionary = v.get("by", {})
		if v["dead"] and int(by.get("n", 0)) != p.by_seen:        # a death this computer hasn't shown yet
			p.by_seen = int(by.get("n", 0))
			var f: Foe = foes.get(int(by.get("uid", 0)))
			if by.get("scene", false) and f is Monster and float(v.get("down", 0.0)) < 2.5 and f.global_position.distance_to(p.global_position) < 6.0:
				if is_instance_valid(deaths.get(id)):
					deaths[id].finish()
				var d := Death.new()
				d.name = "Death%d" % id
				add_child(d)
				d.start(self, p, id, f)
				deaths[id] = d
				p.death = d
		if is_instance_valid(p.death) and not p.death.ripped:     # it hasn't pulled them apart yet
			continue
		var want: int = int(v.get("torn", 0)) if v["dead"] and Settings.gore else 0
		if want != p.torn_shown:
			if p.torn_shown > 0:
				gore.clear_body("p%d" % id)
			p.torn_shown = want
			if want > 0:
				var lies: Vector3 = p.tear_at if p.tear_at != Vector3.INF else p.global_position
				p.tear_at = Vector3.INF
				gore.tear(lies, p.yaw, want, {"id": "assault", "camo": "woodland", "team": Net.players.keys().find(id) % 4}, "p%d" % id, p == me)
			if p.model:
				p.model.visible = want != 2


## The wind, the mask, the Geiger counter, the music, and howls from nowhere.
func _ambience(delta: float) -> void:
	var at := me.cam.global_position
	var v := my()
	var ins := me.inside()
	Sfx.loop3d("wind", "wind", at + Vector3(0, 2, 0), -14.0 if ins else 0.0)
	if ins:
		Sfx.loop3d("hum", "hum", Vector3(0, 2, 0))
	if v["on"] and not v["dead"]:
		Sfx.loop3d("breath", "breath", at, 0.0, 1.35 if me.moving.length() > GD.WALK + 0.5 else 1.0)
	var rad := 0.0 if ins and st["fog"] < 0.1 else 1.0
	var quiet: bool = st["after"] and share() <= 0.0        # nothing left out there
	if st["after"] and not ins and not is_night():
		Sfx.loop3d("birds", "birds", at + Vector3(0, 6, 0), -4.0)
	_geiger -= delta * (0.35 + 7.0 * rad)
	if _geiger <= 0.0 and st["after"]:
		_geiger = 5.0
	elif _geiger <= 0.0:
		_geiger = randf_range(0.2, 2.0)
		Sfx.play2d("geiger", -4.0 if rad > 0.5 else -10.0, randf_range(0.9, 1.1))
	var close := 0.0
	for uid: int in foes:
		var f: Foe = foes[uid]
		var d := f.global_position.distance_to(at)
		if f.kind == "raider" and f.mode != Raider.DOWN:
			close = maxf(close, clampf(1.2 - d / 45.0, 0.0, 1.0))
		elif f.kind != "raider" and f.mode == Monster.HUNT:
			close = maxf(close, clampf(1.1 - d / 32.0, 0.0, 0.9))
	Sfx.music_intensity(maxf(close, 0.22 if is_night() else 0.0))
	_howl_t -= delta
	if quiet:
		_howl_t = 20.0
		_chorus = 0
		_scare_t = 30.0
	if _howl_t <= 0.0:
		_howl_t = randf_range(14.0, 30.0) if is_night() else randf_range(35.0, 80.0)
		var a := randf() * TAU
		var what := "howl"
		if is_night() and randf() < 0.45:
			what = "shriek" if randf() < 0.5 else "wail"
		elif not is_night() and randf() < 0.3:
			what = "wail"
		Sfx.play3d(what, at + Vector3(cos(a), 0, sin(a)) * randf_range(60.0, 130.0), 0.0, randf_range(0.75, 1.15))
	# night falls: they all scream, one after another, from every side
	if is_night() != _heard_night:
		_heard_night = is_night()
		_chorus = 7 if _heard_night and _time > 3.0 else 0
		_chorus_t = 1.5
	_chorus_t -= delta
	if _chorus > 0 and _chorus_t <= 0.0:
		_chorus -= 1
		_chorus_t = randf_range(0.35, 1.1)
		var ca := randf() * TAU
		Sfx.play3d("shriek" if _chorus % 3 != 0 else "howl", at + Vector3(cos(ca), 0, sin(ca)) * randf_range(45.0, 110.0), 2.0, randf_range(0.7, 1.3))
	for id: int in fires:
		Sfx.loop3d("fire%d" % id, "fire", fires[id]["pos"])
	_scare_t -= delta
	if _scare_t <= 0.0 and not v["dead"]:
		_scare_t = randf_range(22.0, 50.0) if is_night() else randf_range(60.0, 120.0)
		_scare(at, ins)


## Things that go bump in the night. Nothing to do with the rules: each player gets their own.
func _scare(at: Vector3, ins: bool) -> void:
	var behind := at + me.cam.global_basis.z * 1.6
	if not ins or not is_night():
		Sfx.play3d("whisper", behind, 0.0, randf_range(0.8, 1.1))
		return
	match randi() % 6:
		4:
			# something at the window, listening
			var side := Vector3(-3.0 if randf() < 0.5 else 3.0, 1.5, 4.2)
			Sfx.play3d("chitter", side, 2.0, randf_range(0.8, 1.2))
			Sfx.play3d("claw", side, -4.0, randf_range(0.9, 1.3))
		5:
			# claws down the outside of the door, slowly
			Sfx.play3d("claw", Bunker.DOOR_POS, 0.0, randf_range(0.6, 0.8))
		0:
			world.bunker.blackout = randf_range(1.2, 2.6)
			Sfx.play3d("bang", at + Vector3(0, 3, 0), -6.0, 0.6)
		1:
			Sfx.play3d("scratch", Vector3(clampf(at.x, -4, 4), Bunker.H2 + 0.6, clampf(at.z, -3, 3)), 3.0, randf_range(0.8, 1.1))
		2:
			Sfx.play3d("whisper", behind, 2.0, randf_range(0.75, 1.0))
		3:
			for i in 4:
				Sfx.play3d("footstep", Vector3(clampf(at.x, -4, 4) + i * 0.7 - 1.0, Bunker.H2 + 0.5, at.z), 6.0, 0.5)


# ================================================================= the host's world
func _host_tick(delta: float) -> void:
	_clock(delta)
	_door_and_fog(delta)
	for id: int in vit:
		_vitals(id, delta)
	_population(delta)
	_raids()
	_visitors()
	_run_traps(delta)
	_run_cave(delta)
	_run_cars(delta)
	_check_over(delta)


func _clock(delta: float) -> void:
	var night := is_night()
	var rate := (24.0 - (GD.DUSK - GD.DAWN)) / GD.NIGHT_LEN if night else (GD.DUSK - GD.DAWN) / GD.DAY_LEN
	rate *= float(Settings.arg("speed", "1"))
	var before: float = st["hour"]
	st["hour"] = fmod(before + rate * delta, 24.0)
	if before < GD.DUSK - 1.5 and st["hour"] >= GD.DUSK - 1.5 and share() > 0.0:
		tell("msg", ["It's getting dark. Get back to the bunker!", "warn"])
	night = is_night()
	if night and not _was_night and st["after"]:
		_spawn_t = 4.0
		if share() > 0.0:
			tell("msg", ["NIGHT. The last of them still come out. Fewer every night.", "bad"])
			tell("sound2", ["alarm", 0.0])
		else:
			tell("msg", ["Night. Nothing out there but the wind.", ""])
	elif night and not _was_night:
		_spawn_t = 4.0
		tell("msg", ["NIGHT %d. They're hunting. Shut the door!" % st["day"], "bad"])
		tell("sound2", ["alarm", 0.0])
	elif _was_night and not night:
		_morning()
	_was_night = night


func _morning() -> void:
	var survived: int = st["day"]
	st["day"] += 1
	_intel_tonight = 0
	st["pump"] = 4
	if st["after"]:
		_after_morning()
	else:
		tell("morning", [survived])
		st["intel"] += 1
		tell("msg", ["New stashes out there: other survivors hide what they can't carry.", ""])
		tell("msg", ["You watched where they came from: +1 intel", ""])
	var keep := int(GD.day_monsters(st["day"]) * share())
	var n := 0
	for uid: int in foes:
		var f: Foe = foes[uid]
		if f is Monster and not f.cave:
			n += 1
			f.angry_t = 0.0
			if n > keep or f.global_position.length() < 30.0 or f.kind == "shade":          # (the pale ones never stay for daylight)
				f.go_home()
			elif f.mode != Monster.MELT:
				f.mode = Monster.CALM
				f.home = f.global_position
	for c: int in st["cars"]:                # full belts again, if it's parked at home
		if car_home(c) and (cars[c] as Car).d["gun"] != "":
			st["cars"][c]["ammo"] = V.GUNS[(cars[c] as Car).d["gun"]]["belt"]
	# some cupboards have something in them again
	var rng := RandomNumberGenerator.new()
	for i: int in empty.keys():
		if rng.randf() < GD.RESTOCK and nearest_person(world.containers[i]["pos"], 12.0) == null:
			empty.erase(i)
	# anybody still down gets back up in the bunker
	for id: int in vit:
		var v: Dictionary = vit[id]
		if v["dead"]:
			v["dead"] = false
			v["torn"] = 0
			v["hp"] = GD.REVIVE_HP
			v["food"] = maxf(v["food"], 30.0)
			v["water"] = maxf(v["water"], 30.0)
			tell("wake", [], id)
			tell("msg", ["%s made it to morning" % Net.player_name(id), "good"])
	_lists_dirty = true
	_plan_day()
	_save()


func _plan_day() -> void:
	_raid_hour = -1.0
	var day: int = st["day"]
	if st["after"]:                      # people are still people: a gang now and then, and traders once they can hear you
		if after_n() > 0 and randf() < 0.35 and not built("open_police"):
			_raid_hour = randf_range(9.0, 17.5)
		_trader_hour = -1.0
		if built("radio") or randf() < 0.5:
			_trader_hour = randf_range(8.5, 15.5)
			if absf(_trader_hour - _raid_hour) < 1.5:
				_trader_hour = _raid_hour - 2.0 if _raid_hour > 11.0 else _raid_hour + 2.0
			_trader_fake = not built("open_checkpoint") and randf() < GD.FAKE_TRADER
		return
	if day == 2 or (day == 1 and Net.cfg["difficulty"] == "hard"):
		_raid_hour = 13.0
	elif day > 2 and randf() < 0.75:
		_raid_hour = randf_range(9.0, 17.5)
	_trader_hour = -1.0
	if day >= int(st["no_trader"]) and (day == 2 or (day > 2 and randf() < 0.5)):
		_trader_hour = 9.5 if day == 2 else randf_range(8.5, 15.5)
		if absf(_trader_hour - _raid_hour) < 1.5:
			_trader_hour = _raid_hour - 2.0 if _raid_hour > 11.0 else _raid_hour + 2.0
		_trader_fake = day >= 4 and randf() < GD.FAKE_TRADER


func _door_and_fog(delta: float) -> void:
	_bang_t -= delta if st["after"] else 0.0
	if st["after"]:                      # no fog to keep out any more
		st["door_t"] = 0.0
		st["fog"] = 0.0
		return
	var open: bool = st["door_open"] or st["broken"]
	st["door_t"] = st["door_t"] + delta if open else 0.0
	if st["door_t"] > GD.DOOR_LIMIT:
		if st["fog"] <= 0.0:
			tell("msg", ["THE FOG IS GETTING IN! Shut the door!", "bad"])
			tell("sound2", ["alarm", 0.0])
		st["fog"] = minf(1.0, st["fog"] + delta / GD.FOG_FILL)
	elif not open:
		if st["fog"] > 0.0:
			st["fog"] = maxf(0.0, st["fog"] - delta / GD.FOG_CLEAR)
			if st["fog"] == 0.0:
				tell("msg", ["The air's clean again", "good"])
	_bang_t -= delta


func in_fog(p: Player) -> bool:
	if st["after"]:
		return false
	if p.riding != 0 and (cars[p.riding] as Car).air():
		return false
	return not p.inside() or st["fog"] > GD.FOG_HURTS


func _vitals(id: int, delta: float) -> void:
	var v: Dictionary = vit[id]
	if v["dead"]:
		v["down"] += delta
	if v["dead"] or not people_nodes.has(id):
		return
	var p: Player = people_nodes[id]
	var busy := 1.5 if p.moving.length() > GD.WALK + 0.8 else 1.0
	v["food"] = maxf(0.0, v["food"] - GD.FOOD_DRAIN * diff["drain"] * busy * delta)
	v["water"] = maxf(0.0, v["water"] - GD.WATER_DRAIN * diff["drain"] * busy * delta)
	var loss := 0.0
	if v["food"] <= 0.0:
		loss += GD.STARVE
	if v["water"] <= 0.0:
		loss += GD.STARVE
	var breathing := not in_fog(p)
	if not breathing and v["has"] and v["on"]:
		breathing = true
		if counts_filters():
			v["filter"] -= delta
			if v["filter"] <= 0.0:
				if v["pack"]["filter"] > 0:
					v["pack"]["filter"] -= 1
					v["filter"] = GD.FILTER_LIFE
					tell("got", ["New filter in"], id)
				else:
					v["filter"] = 0.0
					breathing = false
		if v["glass"] <= 0.0:                # smashed: it leaks
			loss += 1.2
	if not breathing:
		loss += GD.FOG_DAMAGE * (1.0 if not p.inside() else st["fog"])
		v["sick"] = true
	else:
		v["sick"] = false
	if maxf(absf(p.global_position.x), absf(p.global_position.z)) > GD.EDGE and not Cave.inside(p.global_position):
		loss += 7.0
	if loss > 0.0:
		v["hp"] -= loss * delta
		v["why"] = "the fog" if v["sick"] else ("the dead land beyond the valley" if st["after"] and v["food"] > 0.0 and v["water"] > 0.0 else "hunger and thirst")
	elif v["food"] > 35.0 and v["water"] > 35.0:
		v["hp"] = minf(max_hp(id), v["hp"] + 0.9 * delta)
	if v["hp"] <= 0.0:
		_die(id, v.get("why", "the fog"))


## rip: what it does to them if it kills them (1 torn open, 2 ripped apart)
func hurt_person(who: Node3D, dmg: float, from: Vector3, by: String, rip := 0, foe := 0) -> void:
	if who is Foe:
		(who as Foe).take_hit(dmg * 1.6, 0.0, from, 0, rip)
		return
	var id: int = who.id
	if not vit.has(id) or vit[id]["dead"]:
		return
	var v: Dictionary = vit[id]
	if foes.has(foe):
		if not _hit_by.has(id):
			_hit_by[id] = {}
		_hit_by[id][foe] = [(foes[foe] as Foe).kind, _time]
	if who.riding != 0 and cars.has(who.riding):
		var c: Car = cars[who.riding]
		var bullet := by == "a raider"
		if not c.seat_open(who.seat):            # it hits the metal
			hurt_car(c.id, dmg * (5.0 if by == "the Mother" else (0.5 if bullet else 1.5)))
			sound("impact_metal" if bullet else "bang", c.global_position + Vector3.UP, 0.0, 1.3)
			return
		if c.kind in ["car", "humvee", "truck"] and not c.wrecked() and randf() < 0.6:
			hurt_car(c.id, dmg)
			sound("bang", c.global_position + Vector3.UP, -3.0, 1.4)
			return
	dmg *= diff["hurt"]
	var taken := minf(v["armor"], dmg * GD.ARMOR_TAKES)
	v["armor"] -= taken
	v["hp"] -= dmg - taken
	if v["on"] and v["glass"] > 0.0:
		var was: float = v["glass"]
		v["glass"] = maxf(0.0, was - dmg * 0.7)
		if int(was / 20.0) != int(v["glass"] / 20.0):
			tell("sound2", ["glass", 0.0], id)
		if v["glass"] <= 0.0:
			tell("no", ["Your mask is smashed and leaking! Get new glass at the bunker."], id)
	tell("hurt", [dmg, from], id)
	tell("blood", [who.global_position + Vector3(0, 1.2, 0), (who.global_position - from).normalized(), clampf(dmg / 25.0, 0.3, 1.5), false])
	sound("bite" if rip > 0 else "squelch", who.global_position + Vector3.UP, 0.0, 1.0)
	if v["hp"] <= 0.0:
		v["torn"] = rip
		_die(id, by, foe)


func _die(id: int, why: String, foe := 0) -> void:
	var v: Dictionary = vit[id]
	var by := _killers(id, why, foe)
	v["hp"] = 0.0
	v["dead"] = true
	v["down"] = 0.0
	var c := car_of(id)                  # they fall out of whatever they were riding in
	if c != 0:
		var seats: Array = st["cars"][c]["seats"]
		seats[seats.find(id)] = 0
	elif by.has("kind"):
		by["scene"] = _feast(id, by)
	(by["with"] as Array).clear()
	by.erase("with")
	v["by"] = by
	_hit_by.erase(id)
	tell("msg", ["%s is down! (%s)" % [Net.player_name(id), GD.killers(by) if by.has("kind") else why], "bad"])
	sound("scream" if int(v["torn"]) > 0 else "hurt", people_nodes[id].global_position + Vector3.UP, 3.0, randf_range(0.85, 1.1))


## What killed them: {n: this death's number, kind, uid, pack: {kind: how many more of them had a hand in it}}.
## "with" is the others themselves (not kept). No kind when it wasn't a living thing (the fog, a fire, a blast).
func _killers(id: int, why: String, foe: int) -> Dictionary:
	_death_n += 1
	var out := {"n": _death_n, "with": []}
	var kind := ""
	if foes.has(foe):
		kind = (foes[foe] as Foe).kind
	elif why == "the Mother":
		kind = "mother"
	elif why == "a raider":
		kind = "raider"
	else:
		for k: String in GD.MONSTERS:
			if why == "a " + str(GD.MONSTERS[k]["name"]):
				kind = k
	if kind == "":
		return out
	out["kind"] = kind
	out["uid"] = foe if foes.has(foe) else 0
	var at: Vector3 = people_nodes[id].global_position
	var pack := {}
	var seen := {foe: true}
	for uid: int in _hit_by.get(id, {}):                 # the ones that hurt them in the last few seconds
		var e: Array = _hit_by[id][uid]
		if not seen.has(uid) and foes.has(uid) and _time - float(e[1]) < float(GD.DEATH["recent"]):
			seen[uid] = true
			pack[e[0]] = int(pack.get(e[0], 0)) + 1
			out["with"].append(foes[uid])
	for uid: int in foes:                                # and the ones right there, about to
		var f: Foe = foes[uid]
		if f is Monster and not seen.has(uid) and f.mode == Monster.HUNT and f.global_position.distance_to(at) < float(GD.DEATH["near"]):
			seen[uid] = true
			pack[f.kind] = int(pack.get(f.kind, 0)) + 1
			out["with"].append(f)
	out["pack"] = pack
	return out


## The one that killed them stays on the body, and the nearest of the others join in. True if it does (then every
## computer plays the death scene: death.gd).
func _feast(id: int, by: Dictionary) -> bool:
	var body: Node3D = people_nodes[id]
	var lead: Foe = foes.get(int(by["uid"]))
	var span: float = GD.DEATH["len"]
	if not (lead is Monster) or lead.global_position.distance_to(body.global_position) > 5.0 or not (lead as Monster).feed(body, span):
		return false
	_scene_t = _time + span + 0.8
	var near: Array = (by["with"] as Array).filter(func(f: Foe) -> bool: return f is Monster and f.global_position.distance_to(body.global_position) < float(GD.DEATH["near"]))
	near.sort_custom(func(a: Foe, b: Foe) -> bool: return a.global_position.distance_squared_to(body.global_position) < b.global_position.distance_squared_to(body.global_position))
	for i in mini(near.size(), int(GD.DEATH["most"])):
		(near[i] as Monster).feed(body, span)
	return true


## The death scene with this monster in it, if one's playing here.
func death_of(uid: int) -> Node:
	for id: int in deaths:
		var d: Node = deaths[id]
		if is_instance_valid(d) and d.foe != null and is_instance_valid(d.foe) and d.foe.uid == uid:
			return d
	return null


func _check_over(delta: float) -> void:
	if people_nodes.is_empty() or not people().is_empty():
		_over_t = 0.0
		return
	# on your own you can use your own medikit
	if vit.size() == 1 and (vit.values()[0] as Dictionary)["pack"]["medikit"] > 0:
		return
	if _time < _scene_t:                 # (it hasn't finished with the last of them yet)
		return
	_over_t += delta
	if _over_t > 4.0:
		st["over"] = true
		tell("over", [st["day"] - 1])


# ================================================================= monsters
func _population(delta: float) -> void:
	_spawn_t -= delta
	_tidy_t -= delta
	if _tidy_t <= 0.0:                       # nobody's anywhere near these any more
		_tidy_t = 3.0
		for uid: int in foes.keys():
			var f: Foe = foes[uid]
			if f is Monster and not f.cave and nearest_person(f.global_position, 150.0) == null and (f.mode == Monster.CALM or f.global_position.length() > 90.0):
				remove_foe(f)
	if _spawn_t > 0.0 or not world.nav_ready or Settings.has_arg("no-foes"):
		return
	var n := 0
	for uid: int in foes:
		if foes[uid] is Monster and not foes[uid].cave and not foes[uid].leaving and foes[uid].mode != Monster.MELT:
			n += 1
	if is_night():
		_spawn_t = randf_range(3.0, 7.0)
		if n < ceili(GD.night_monsters(st["day"], vit.size(), diff["many"]) * share()):
			_spawn_monster(true)
	else:
		_spawn_t = randf_range(6.0, 12.0)
		if n < int(GD.day_monsters(st["day"]) * share()):
			_spawn_monster(false)


func _spawn_monster(night: bool) -> void:
	if Settings.has_arg("no-foes"):
		return
	var at := Vector3.ZERO
	for i in 20:
		var a := randf() * TAU
		var ppl := people()
		var mid: Vector3 = (ppl[randi() % ppl.size()] as Node3D).global_position if ppl.size() > 0 else Vector3.ZERO
		at = Vector3(mid.x, 0, mid.z) + Vector3(cos(a), 0, sin(a)) * (randf_range(46.0, 66.0) if night else randf_range(34.0, 100.0))
		at = wander_point(at, 5.0)
		if nearest_person(at, 26.0) == null and not Bunker.inside(at):
			break
	spawn_foe(pick_kind(night), at)


## What turns up. The pale ones only come at night; the newer kinds from the second day, a few more each day.
func pick_kind(night := false) -> String:
	var day: int = st["day"]
	var r := randf()
	if day >= 3 and r < minf(0.05 + 0.025 * day, 0.2):
		return "brute"
	if day >= 2:
		var odd := minf(0.05 + 0.015 * day, 0.12)          # each of the three, so at most about a third of them
		var q := randf()
		if night and q < odd:
			return "shade"
		if q < odd * 2.0:
			return "spitter"
		if q < odd * 3.0:
			return "howler"
	return "crawler" if r > 0.62 else "stalker"


## Is there light on this spot: somebody's torch, headlights, a lamp, a flare, a fire? (What stops a pale one.)
func lit(at: Vector3) -> bool:
	for p: Player in people():
		if not p.torch_on():
			continue
		var eye := p.global_position + Vector3(0, 1.5, 0)
		var to := at - eye
		var dist := to.length()
		if dist < GD.TORCH_REACH and (dist < 1.5 or to.dot(p.aim_dir()) / dist > GD.TORCH_CONE) and clear_line(eye, at):
			return true
	for id: int in traps:
		if traps[id]["kind"] == "lamp" and (traps[id]["pos"] as Vector3).distance_to(at) < GD.LAMP_REACH:
			return true
	for i in range(_flares.size() - 1, -1, -1):
		if _flares[i][1] < _time:
			_flares.remove_at(i)
		elif (_flares[i][0] as Vector3).distance_to(at) < GD.LAMP_REACH:
			return true
	for id: int in fires:
		if (fires[id]["pos"] as Vector3).distance_to(at) < GD.LAMP_REACH:
			return true
	for c: int in st["cars"]:
		var i: Dictionary = st["cars"][c]
		if i["lights"] and (cars[c] as Car).driver() != 0:
			var to: Vector3 = at - i["pos"]
			var dist := to.length()
			if dist < GD.TORCH_REACH + 8.0 and dist > 0.1 and to.dot(Vector3(-sin(i["yaw"]), 0, -cos(i["yaw"]))) / dist > 0.8:
				return true
	return false


## A howler has called: everything near comes running, and at night a couple more come out of the fog.
func howled(m: Monster) -> void:
	var n := 0
	for o: Foe in foes_near(m.global_position, GD.HOWL_HEARD):
		if o is Monster and o != m and not o.cave == not m.cave:
			n += 1
			if o.mode in [Monster.CALM, Monster.WARN]:
				o.provoke(m.global_position)
				o.angry_t = 45.0
	if is_night() and not m.cave and not Settings.has_arg("no-foes"):
		var all := 0
		for uid: int in foes:
			if foes[uid] is Monster and not foes[uid].cave:
				all += 1
		for i in 2:
			if all + i < GD.night_monsters(st["day"], vit.size(), GD.DIFFICULTY[Net.cfg["difficulty"]]["many"]) + 3:
				var a := randf() * TAU
				spawn_foe("crawler", wander_point(m.global_position + Vector3(cos(a), 0, sin(a)) * 14.0, 5.0))


## The first time anybody meets one of the newer kinds: what it is and what to do about it.
func meet(kind: String) -> void:
	if GD.MET.has(kind) and not st["met"].has(kind):
		st["met"][kind] = true
		tell("msg", [GD.MET[kind][0] + "  " + GD.MET[kind][1], "warn"])


func spawn_foe(kind: String, at: Vector3) -> Foe:          # (tests use this too)
	var uid := _next_uid
	_next_uid += 1
	return _make_foe(uid, kind, at, false)


func _make_foe(uid: int, kind: String, at: Vector3, puppet: bool) -> Foe:
	var f: Foe
	if kind == "raider":
		f = Raider.new()
		(f as Raider).start(self, uid, at, puppet)
	elif kind == "trader":
		f = Trader.new()
		(f as Trader).start(self, uid, at, puppet)
	elif kind == "egg":
		f = Egg.new()
		(f as Egg).start(self, uid, at, puppet)
	elif kind == "mother":
		f = Mother.new()
		(f as Mother).start(self, uid, at, puppet)
		_mother = f as Mother
	else:
		f = Monster.new()
		(f as Monster).start(self, uid, kind, at, puppet)
	foes[uid] = f
	add_child(f)
	return f


func remove_foe(f: Foe) -> void:
	foes.erase(f.uid)
	f.queue_free()


func foes_near(at: Vector3, r: float) -> Array:
	var out: Array = []
	for uid: int in foes:
		if (foes[uid] as Node3D).global_position.distance_squared_to(at) < r * r:
			out.append(foes[uid])
	return out


## Who this monster goes for: the nearest person, or a raider; people behind a shut door count as further away.
func prey_for(m: Foe) -> Node3D:
	var best: Node3D = null
	var near := INF if is_night() else 55.0
	for p: Node3D in people():
		var d := m.global_position.distance_to(p.global_position)
		if p.inside() and not m.inside() and not way_in():
			d += 25.0
			if not is_night():
				m.angry_t -= 0.05          # it soon loses interest by day
		if d < near:
			near = d
			best = p
	for uid: int in foes:
		var f: Foe = foes[uid]
		if f is Raider and f.mode != Raider.DOWN:
			var d := m.global_position.distance_to(f.global_position)
			if d < minf(near, 30.0):
				near = d
				best = f
	return best


func find_path(a: Vector3, b: Vector3) -> PackedVector3Array:
	if not world.nav_ready:
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(get_world_3d().navigation_map, a, b, true)


func wander_point(around: Vector3, r: float) -> Vector3:
	var p := around + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
	p.x = clampf(p.x, -GD.EDGE + 6.0, GD.EDGE - 6.0)
	p.z = clampf(p.z, -GD.EDGE + 6.0, GD.EDGE - 6.0)
	p.y = 0.0
	if Cave.near(Vector2(p.x, p.z), 3.0):
		p += Vector3(1, 0, 1) * (maxf(Cave.HI - p.x, Cave.HI - p.z) + 6.0)
	if absf(p.x) < 8.0 and absf(p.z) < 8.0:
		p += (p.normalized() if p.length() > 0.1 else Vector3.RIGHT) * 10.0
	if world.nav_ready and NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) > 0:
		p = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, p)
	return p


func clear_line(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func hurt_door(dmg: float, big: bool) -> void:
	if st["broken"]:
		return
	var worse := clampf(0.22 + 0.18 * st["day"], 0.4, 1.3)         # the first nights are gentle
	st["door_hp"] = maxf(0.0, st["door_hp"] - dmg * diff["door"] * worse)
	if _bang_t <= 0.0:
		_bang_t = 0.25
		sound("bang", Bunker.DOOR_POS, 2.0 if big else -3.0, 0.8 if big else randf_range(0.95, 1.2))
	if st["door_hp"] <= 0.0:
		st["broken"] = true
		st["door_open"] = true
		st["door_t"] = maxf(st["door_t"], 4.0)
		sound("door_break", Bunker.DOOR_POS, 3.0, 1.0)
		tell("msg", ["THE DOOR IS DOWN! Hold E to fix it!", "bad"])


# ================================================================= raiders
func _raids() -> void:
	if _raid_hour < 0.0 or st["hour"] < _raid_hour or is_night() or Settings.has_arg("no-foes"):
		return
	_raid_hour = -1.0
	start_raid(GD.raid_size(st["day"], vit.size(), diff["raid"]) if not st["after"] else mini(3, GD.raid_size(3, vit.size(), diff["raid"])))


func start_raid(n: int) -> void:
	_raid_dir = 1.0 if randf() < 0.5 else -1.0
	st["raid"] = n
	_raid_told = false
	for i in n:
		spawn_foe("raider", Vector3(_raid_dir * (70.0 + 2.5 * i), 0.1, World.ROAD_Z + (i % 2) * 2.0 - 1.0))
	tell("msg", ["RAIDERS on the road! Cutter's gang wants your food and water.", "bad"])
	tell("sound2", ["alarm", 0.0])


## He's got to the shelves: he takes what he can carry.
func raider_takes(r: Raider) -> void:
	var got := {"food": mini(3, st["food"]), "water": mini(3, st["water"]), "scrap": 0}
	if got["food"] + got["water"] == 0:
		got["scrap"] = mini(5, st["scrap"])
	for k: String in got:
		st[k] -= got[k]
	r.loot = got
	if r.carrying():
		tell("msg", ["A raider has your %s! Stop them!" % list_items(got), "bad"])


func raider_left(r: Raider) -> void:
	if r.carrying():
		tell("msg", ["A raider got away with %s" % list_items(r.loot), "bad"])
	remove_foe(r)
	_raid_count(r)


func raider_down(r: Raider, by := 0) -> void:
	if by > 0:
		st["raiders"] += 1
		reward("raider", "Raider", by)
	var has := {"food": r.loot["food"], "water": r.loot["water"], "scrap": r.loot["scrap"] + randi_range(2, 4)}
	has["mil"] = randi_range(3, 9)
	if counts_filters() and randf() < 0.5:
		has["filter"] = 1
	if randf() < 0.3:
		has["fuel"] = 1
	if randf() < 0.4:
		has["medikit"] = 1
	if randf() < 0.35:
		has["food"] += 1
	if randf() < 0.35:
		has["water"] += 1
	if randf() < 0.2:
		has["mask"] = 1
	if randf() < 0.6 or not _raid_told:          # at least one of them has a map or a notebook on them
		_raid_told = true
		has["intel"] = 1
	drop_bag(r.global_position + Vector3(sin(r.yaw), 0, cos(r.yaw)) * 0.9, has)      # (beside them, not in them)
	_raid_count(r)


# ================================================================= the trader, the radio and supply drops
func counts_filters() -> bool:
	return Net.cfg["difficulty"] == "hard"


func _visitors() -> void:
	if _trader_hour < 0.0 or st["hour"] < _trader_hour or is_night() or Settings.has_arg("no-foes"):
		return
	_trader_hour = -1.0
	send_trader(_trader_fake)


func send_trader(fake: bool) -> Trader:
	var t := spawn_foe("trader", Vector3(-66.0, 0.1, World.ROAD_Z)) as Trader
	t.fake = fake
	t.flags = 64 if fake else 0          # (before anybody draws them: a fake never has a lantern)
	return t


## It was never a trader.
func trader_turns(t: Trader) -> void:
	var at := t.global_position
	remove_foe(t)
	tell("msg", ["THAT'S NO TRADER!", "bad"])
	tell("sound2", ["alarm", 0.0])
	st["raid"] = 3
	_raid_told = false
	var r := spawn_foe("raider", at) as Raider
	r._shot_t = 0.4
	for i in 2:
		spawn_foe("raider", Vector3(-24.0 - 3.0 * i, 0.1, World.ROAD_Z + i))


## Only the one without a lantern can be killed (a real trader can't be hurt: trader.take_hit).
func trader_killed(t: Trader, by: int) -> void:
	drop_bag(t.global_position, {"mil": randi_range(3, 9), "scrap": 3, "intel": 1})
	tell("msg", ["That was no trader. Good shot.", "good"])
	reward("fake", "Raider at the window", by)


func trader_here(p: Player) -> bool:
	for uid: int in foes:
		var f: Foe = foes[uid]
		if f is Trader and f.mode == Trader.WAIT and not f.fake and f.global_position.distance_to(p.global_position) < 4.6:
			return true
	return false


static func clock(h: float) -> String:
	return "%d o'clock" % int(roundf(h))


## The radio: once a day it tells you what's coming, and every third day somebody drops supplies.
func _listen(id: int) -> void:
	if int(st["radio_day"]) == int(st["day"]):
		tell("sound2", ["static", 0.0], id)
		tell("no", ["Nothing but static. Try again tomorrow."], id)
		return
	st["radio_day"] = st["day"]
	tell("sound2", ["static", 0.0])
	var says: Array = []
	if _raid_hour > 0.0:
		says.append("...men with guns, moving on the valley road. They'll be with you around %s..." % clock(_raid_hour))
	if _trader_hour > 0.0:
		says.append("...a trader's walking your way today. Look for the lantern. No lantern, don't open up...")
	if int(st["day"]) % 3 == 0:
		var at := Vector3.ZERO
		for i in 30:
			var a := randf() * TAU
			at = wander_point(Vector3(cos(a), 0, sin(a)) * randf_range(38.0, 78.0), 4.0)
			if world._free(Vector2(at.x, at.z), 2.0):
				break
		drop_bag(at, {"food": 2, "water": 2, "medikit": 1, "scrap": 8, "mil": 15, "flare": 2})
		_drop_bag = _next_uid - 1
		st["drop"] = at
		says.append("...dropping supplies near you. It's marked. Get there before somebody else does...")
	if says.is_empty():
		says.append(["...anyone still out there... stay indoors tonight...", "...they come from the north-west. All of them. Don't go up there...", "...if you can hear this, you're not the last...", "...the fog was thicker today. It's growing...", "...the army left a Humvee at their checkpoint, east then north. It only needs scrap...",
			"...they had a big armoured truck at the depot in the far north-east. They called it the Ark...", "...the golf club's carts still run. Quiet as anything. Those things don't even look up..."][randi() % 7])
	says.append("...this is Maggie at the Radio Mast. Stay alive, valley...")
	tell("story", [says])


func _raid_count(gone: Raider) -> void:
	var left := 0
	for uid: int in foes:
		if foes[uid] is Raider and foes[uid] != gone and foes[uid].mode != Raider.DOWN:
			left += 1
	if st["raid"] > 0 and left == 0:
		tell("msg", ["The raiders are gone", "good"])
		st["raid"] = 0
	elif left == 1 and st["raid"] >= 3:
		for uid: int in foes:            # the last one loses their nerve
			if foes[uid] is Raider and foes[uid].mode != Raider.DOWN:
				foes[uid].mode = Raider.RUN
	if left > 0:
		st["raid"] = maxi(st["raid"], 1)


func foe_shot(f: Foe, end: Vector3) -> void:
	tell("fshot", [f.uid, end])


func drop_bag(at: Vector3, has: Dictionary) -> void:
	var id := _next_uid
	_next_uid += 1
	bags[id] = {"id": id, "pos": Vector3(at.x, maxf(at.y, 0.0), at.z), "has": has, "node": null}
	for old: int in bags.keys():             # only the newest 30 are kept
		if bags.size() <= 30:
			break
		if old != _drop_bag:
			if bags[old]["node"]:
				bags[old]["node"].queue_free()
			bags.erase(old)
	_lists_dirty = true
	_show_lists()


static func list_items(d: Dictionary) -> String:
	var names := {"food": "food", "water": "water", "scrap": "scrap", "medikit": "medikit", "mask": "gas mask", "intel": "INTEL", "mil": "army rounds", "flare": "flares", "filter": "filter", "fire": "Fire Bomb", "fuel": "can of fuel",
		"mine": "Land Mine", "sensor": "Motion Sensor",
		"lure": "Noise Maker", "turret": "Scare Gun", "shock": "Shock Plate", "charge": "Blast Charge", "lamp": "Lamp"}
	var parts: PackedStringArray = []
	for k: String in names:
		if int(d.get(k, 0)) > 0:
			parts.append("%d %s" % [d[k], names[k]])
	return ", ".join(parts) if parts.size() > 0 else "nothing"


# ================================================================= traps
func lure_for(m: Foe) -> Variant:
	var best: Variant = null
	var near := GD.LURE_RANGE
	for id: int in traps:
		var tr: Dictionary = traps[id]
		if tr["kind"] == "lure" and tr["on"] > 0.0:
			var d := m.global_position.distance_to(tr["pos"])
			if d < near:
				near = d
				best = tr
	return best


func hurt_lure_near(at: Vector3, dmg: float) -> void:
	for id: int in traps.keys():
		var tr: Dictionary = traps[id]
		if tr["kind"] == "lure" and tr["pos"].distance_to(at) < 4.0:
			tr["hp"] -= dmg
			sound("bang", tr["pos"] + Vector3.UP, -8.0, 1.7)
			if tr["hp"] <= 0.0:
				_break_trap(id)
			return


func _break_trap(id: int) -> void:
	var tr: Dictionary = traps[id]
	sound("debris", tr["pos"], 0.0, 1.0)
	tell("msg", ["They smashed your %s" % GD.TRAPS[tr["kind"]]["name"], "warn"])
	if tr["node"]:
		tr["node"].queue_free()
	traps.erase(id)
	_lists_dirty = true


func _run_traps(delta: float) -> void:
	for id: int in traps.keys():
		if not traps.has(id):
			continue
		var tr: Dictionary = traps[id]
		match tr["kind"]:
			"lure":
				if tr["on"] > 0.0:
					tr["on"] = maxf(0.0, tr["on"] - delta)
					if tr["on"] == 0.0:
						_lists_dirty = true
			"turret":
				tr["wait"] = float(tr.get("wait", 0.0)) - delta
				if tr["wait"] <= 0.0:
					tr["wait"] = 0.16
					_turret(tr)
			"shock":
				tr["on"] = maxf(0.0, tr["on"] - delta)
				if tr["on"] <= 0.0:
					_shock(tr)
			"charge":
				tr["on"] -= delta
				if tr["on"] <= 0.0:
					_explode(id)
			"mine":
				for f: Foe in foes_near(tr["pos"], 1.5):
					if (f is Monster and f.mode in [Monster.HUNT, Monster.LURED, Monster.FLEE]) or (f is Raider and f.mode != Raider.DOWN):
						_explode(id, GD.MINE_DMG, GD.MINE_R)
						break


func _turret(tr: Dictionary) -> void:
	if tr["ammo"] <= 0:
		return
	var from: Vector3 = tr["pos"] + Vector3(0, 0.85, 0)
	var best: Foe = null
	var near := GD.TURRET_RANGE
	for f: Foe in foes_near(from, GD.TURRET_RANGE):
		var foe := (f is Raider and f.mode != Raider.DOWN) or (f is Monster and f.mode in [Monster.HUNT, Monster.LURED])
		if not foe:
			continue
		var d := from.distance_to(f.global_position)
		if d < near and clear_line(from, f.global_position + Vector3(0, f.height * 0.6, 0)):
			near = d
			best = f
	if best == null:
		return
	tr["ammo"] -= 1
	if tr["ammo"] == 0:
		tell("msg", ["A Scare Gun is out of ammo", "warn"])
		_lists_dirty = true
	var at := best.global_position + Vector3(0, best.height * 0.6, 0)
	tell("tshot", [tr["id"], at + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.2, 0.2))])
	best.take_hit(GD.TURRET_DMG, GD.TURRET_DMG, from, 0)


func _shock(tr: Dictionary) -> void:
	for f: Foe in foes_near(tr["pos"], 1.15):
		if (f is Monster and not f.mode in [Monster.CALM, Monster.MELT]) or (f is Raider and f.mode != Raider.DOWN):
			tr["on"] = GD.SHOCK_REST
			tell("zap", [tr["pos"]])
			f.take_hit(GD.SHOCK_DMG, 0.0, tr["pos"], 0)
			if f is Monster:
				f.stun(2.2)
			return


func _show_traps(delta: float) -> void:
	for id: int in traps:
		var tr: Dictionary = traps[id]
		var n: Node3D = tr["node"]
		if n == null:
			continue
		var lamp := n.find_child("Light", true, false) as OmniLight3D
		match tr["kind"]:
			"lure":
				if not host:
					tr["on"] = maxf(0.0, tr["on"] - delta)
				if tr["on"] > 0.0:
					Sfx.loop3d("lure%d" % id, "screamer", n.global_position + Vector3.UP)
					n.rotation.z = 0.05 * sin(Time.get_ticks_msec() * 0.06)
				else:
					n.rotation.z = 0.0
				lamp.light_energy = (2.0 + 2.0 * sin(Time.get_ticks_msec() * 0.02)) if tr["on"] > 0.0 else 0.2
			"turret":
				tr["aim_t"] = float(tr.get("aim_t", 0.0)) - delta
				var head := n.get_node("Head") as Node3D
				if tr["aim_t"] > 0.0:
					var to: Vector3 = (tr["aim"] as Vector3) - head.global_position
					head.rotation.y = lerp_angle(head.rotation.y, atan2(-to.x, -to.z) - n.rotation.y, clampf(delta * 14.0, 0.0, 1.0))
				else:
					head.rotation.y += delta * 0.7 * sin(Time.get_ticks_msec() * 0.0006)
				lamp.light_energy = 0.5 if tr["ammo"] > 0 else 0.0
			"charge":
				tr["tick"] = float(tr.get("tick", 0.0)) - delta
				if not host:
					tr["on"] = maxf(0.0, tr["on"] - delta)
				if tr["tick"] <= 0.0:
					tr["tick"] = clampf(tr["on"] * 0.16, 0.08, 0.8)
					lamp.light_energy = 6.0
					Sfx.play3d("fuse", n.global_position + Vector3.UP, 0.0, 1.0 + 0.4 * (1.0 - tr["on"] / GD.CHARGE_FUSE))
				lamp.light_energy = move_toward(lamp.light_energy, 0.2, delta * 30.0)


# ================================================================= intel, the cave and the Mother
func intel_goal(step: int) -> int:
	return GD.intel_needed(step - 1, Net.cfg["difficulty"])


## How much the board has told you: 0..3 (fire, the cave, the heart).
func intel_step() -> int:
	var n := 0
	for s in GD.INTEL.size():
		if int(st["intel"]) >= intel_goal(s + 1):
			n = s + 1
	return n


## A monster's dead. At night, what's left of it can tell you something.
## Somebody's level (1 to GD.LEVEL_MAX), from their experience. Works on every computer.
func level_of(id: int) -> int:
	return GD.level(int(vit[id].get("xp", 0))) if vit.has(id) else 1


func max_hp(id: int) -> float:
	return GD.HP + GD.LEVEL_HP * (level_of(id) - 1)


## How much harder their guns and knife hit.
func level_dmg(id: int) -> float:
	return 1.0 + GD.LEVEL_DMG * (level_of(id) - 1)


## Experience for a kill (host). by: who did it; 0, or anything while `_shared` is set (fire, a blast), is nobody
## in particular: then everybody alive gets `rest` of it. The killer also gets the bounty in army rounds.
func reward(what: String, name_: String, by: int, rest := 0.5) -> void:
	var xp: int = GD.XP.get(what, 0)
	if xp <= 0:
		return
	var killer := by if by > 0 and not _shared and vit.has(by) else 0
	for id: int in vit:
		var v: Dictionary = vit[id]
		if v["dead"] and id != killer:
			continue
		var was := level_of(id)
		var n := xp if id == killer or rest >= 1.0 else int(round(xp * rest))
		v["xp"] = int(v.get("xp", 0)) + n
		if id == killer:
			var pay: int = mini(GD.BOUNTY.get(what, 0), GD.PACK["mil"] - int(v["pack"]["mil"]))
			v["pack"]["mil"] += maxi(pay, 0)
			tell("got", ["%s: +%d XP" % [name_, n] + (", bounty %d army round%s" % [pay, "" if pay == 1 else "s"] if pay > 0 else "")], id)
		var now := level_of(id)
		if now > was:
			v["hp"] = max_hp(id)          # a new level patches you up
			tell("msg", ["LEVEL %d!  Guns and knife +%d%%, health %d" % [now, int(round((level_dmg(id) - 1.0) * 100.0)), int(max_hp(id))], "good"], id)
			tell("sound2", ["levelup", 0.0], id)
			for other: int in vit:
				if other != id:
					tell("msg", ["%s is now level %d" % [Net.player_name(id), now], ""], other)


func monster_down(m: Foe, by: int) -> void:
	if by > 0:
		st["kills"] += 1
	reward(m.kind, GD.MONSTERS[m.kind]["name"], by)
	if not m.cave and is_night() and randf() < (0.45 if m.kind == "brute" else 0.16) and _intel_tonight < 2:
		_intel_tonight += 1
		drop_bag(m.global_position, {"intel": 1})


func cave_foes() -> int:
	var n := 0
	for uid: int in foes:
		if foes[uid] is Monster and foes[uid].cave:
			n += 1
	return n


func cave_prey(at: Vector3, r: float) -> bool:
	for p: Node3D in people():
		if Cave.inside(p.global_position) and p.global_position.distance_to(at) < r:
			return true
	return false


## The way in is open: everything that lives in there.
func _fill_cave() -> void:
	for at: Vector3 in Cave.EGGS:
		spawn_foe("egg", at)
	for i in Cave.GUARDS.size():
		var m := spawn_foe(["stalker", "shade", "crawler", "stalker", "brute"][i], Cave.GUARDS[i]) as Monster
		m.cave = true
		m.home = Cave.GUARDS[i]
		m.rest = 999.0
	if st["mother"]:
		spawn_foe("mother", Cave.THRONE)


func _run_cave(delta: float) -> void:
	if st["cave"] and not _filled and world.nav_ready and not st["after"]:
		_filled = true
		_fill_cave()
	# the source won't go quietly: it keeps growing more of them until it's gone
	if not st["mother"] and not st["after"]:
		_grow_t -= delta
		if _grow_t <= 0.0:
			_grow_t = 9.0
			if cave_prey(Cave.LAB, 30.0) and cave_foes() < 2 + vit.size():
				var m := spawn_foe("crawler", Cave.DEN) as Monster
				m.cave = true
				m.provoke(Cave.LAB)
				m.angry_t = 120.0
		if not st["log"]:
			for p: Node3D in people():
				if p.global_position.distance_to(Cave.LAB) < 6.0:
					st["log"] = true
					tell("log")
	st["boss"] = clampf(_mother.hp / _mother.max_hp, 0.0, 1.0) if _mother and is_instance_valid(_mother) and _mother.mode != Mother.SLEEP else -1.0
	if not _cave_seen and st["cave"]:
		for p: Node3D in people():
			if Cave.inside(p.global_position):
				_cave_seen = true
				tell("msg", ["Something in here is breathing.", "bad"])
	for i in range(_dangers.size() - 1, -1, -1):
		var d: Array = _dangers[i]
		d[0] -= delta
		if d[0] <= 0.0:
			_dangers.remove_at(i)
			for p: Node3D in people():
				if Vector2(p.global_position.x - d[1].x, p.global_position.z - d[1].z).length() < float(d[2]) + 0.2 and absf(p.global_position.y - d[1].y) < 2.5:
					hurt_person(p, d[3], d[6], d[5], 2 if d[4] == "slam" else 1, d[7])
			sound("squelch" if d[4] in ["spit", "acid"] else "monster_slam", d[1], 0.0, 1.0)
	for id: int in fires.keys():
		var f: Dictionary = fires[id]
		f["t"] -= delta
		if f["t"] <= 0.0:
			fires.erase(id)
			continue
		for m: Foe in foes_near(f["pos"], GD.FIRE_R + (2.0 if _mother else 0.0)):
			if m.global_position.distance_to(f["pos"]) > GD.FIRE_R + m.radius:
				continue
			_shared = true          # (fire and blasts are nobody's kill in particular)
			m.take_hit(GD.FIRE_DPS * delta * (4.0 if m is Egg else 1.0), 0.0, f["pos"], 1)
			_shared = false
			if m is Monster and m.mode != Monster.FLEE and m.mode != Monster.MELT:
				m.run_away(f["pos"], 7.0)
		for p: Node3D in people():
			if p.global_position.distance_to(f["pos"]) < GD.FIRE_R - 0.4:
				vit[p.id]["hp"] -= 9.0 * delta


## The Mother is about to hit this spot: everybody sees the red ring.
func danger(at: Vector3, r: float, time: float, dmg: float, kind: String, by := "the Mother", from := Cave.THRONE, foe := 0) -> void:
	_dangers.append([time, Vector3(at.x, at.y, at.z), r, dmg, kind, by, from, foe])
	tell("danger", [Vector3(at.x, at.y + 0.05, at.z), r, time, kind])


## She screams: more of them come, and her chest opens.
func mother_calls(n: int) -> void:
	tell("msg", ["HER CHEST IS OPEN! SHOOT THE HEART!" if intel_step() >= 3 else "SHE'S CALLING THEM!", "bad"])
	for i in n:
		if cave_foes() < 7 + 2 * vit.size():
			var a := randf() * TAU
			var m := spawn_foe("crawler" if i > 0 or randf() < 0.6 else "stalker", Cave.DEN + Vector3(cos(a), 0, sin(a)) * 10.0) as Monster
			m.cave = true
			m.provoke(m.global_position)
			m.angry_t = 120.0
	for uid: int in foes:
		if foes[uid] is Egg and randf() < 0.3 and cave_prey(foes[uid].global_position, 16.0):
			(foes[uid] as Egg).hatch()


func mother_dead(m: Mother) -> void:
	for i in 5:
		tell("blood", [m.global_position + Vector3(randf_range(-2, 2), 2.5, randf_range(-2, 2)), Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1)), 3.0, i % 2 == 0])
	tell("boom", [m.global_position + Vector3(0, 2, 0)])
	remove_foe(m)
	_mother = null
	st["mother"] = false
	st["boss"] = -1.0
	for uid: int in foes.keys():                 # the others in here drop with her
		if foes[uid] is Monster and foes[uid].cave:
			foes[uid].take_hit(9999.0, 0.0, Cave.DEN, 0)
	sound("rip", Vector3(-117.9, 2, -95.6), 4.0, 0.6)
	reward("mother", "The Mother", 0, 1.0)
	tell("msg", ["SHE'S DEAD... but the fog's still coming.", "bad"])
	tell("msg", ["Something has torn open behind her.", "warn"])


func win() -> void:
	for c: int in st["cars"]:
		(st["cars"][c]["seats"] as Array).fill(0)
	for uid: int in foes.keys():
		remove_foe(foes[uid])
	st["won"] = true
	st["boss"] = -1.0
	for id: int in vit:
		vit[id]["dead"] = false
		vit[id]["torn"] = 0
		vit[id]["hp"] = max_hp(id)
	_save()                              # (kept: Continue on the main menu goes on after the fog)
	_win_stats = {"nights": st["day"] - 1, "day": st["day"], "kills": st["kills"], "raiders": st["raiders"], "revives": st["revives"]}
	tell("win", [{"nights": st["day"] - 1, "day": st["day"], "kills": st["kills"], "raiders": st["raiders"], "revives": st["revives"]}])


# ================================================================= after the fog
## The host, on the end screen: the game goes on. It's the next morning, the air is clean, and there's a valley to rebuild.
func go_on(keep := true) -> void:
	if not host or not st["won"] or st["after"]:
		return
	st["won"] = false
	st["after"] = true
	st["day"] += 1
	st["hour"] = 8.0
	st["after_day"] = st["day"]
	st["built"] = {}
	st["rebuilt"] = false
	st["fog"] = 0.0
	st["door_t"] = 0.0
	st["raid"] = 0
	_was_night = false
	_spawn_t = 20.0
	for id: int in vit:
		vit[id]["on"] = false
		vit[id]["sick"] = false
		vit[id]["food"] = maxf(vit[id]["food"], 60.0)
		vit[id]["water"] = maxf(vit[id]["water"], 60.0)
	_plan_day()
	tell("after")
	if keep:                             # (a game started after the fog is saved at its first morning, like any new game)
		_save()


## Days since the fog lifted (0 = the first day).
func after_n() -> int:
	return int(st["day"]) - int(st["after_day"])


## How many of the usual monsters there still are: 1 while the fog lasts, then fewer every night, then none.
func share() -> float:
	return GD.after_share(after_n()) if st["after"] else 1.0


func built(pid: String) -> bool:
	var pr := GD.project(pid)
	return not pr.is_empty() and int(st["built"].get(pid, 0)) >= int(pr["cost"])


func homes() -> int:
	var n := 0
	for pr: Dictionary in GD.projects():
		if str(pr["id"]).begins_with("home_") and built(pr["id"]):
			n += 1
	return n


## How far the grass and the trees have come back (0..1): it takes about three days after the fog has gone.
func green() -> float:
	if not st["after"]:
		return 0.0
	return clampf((after_n() + clampf((st["hour"] - 6.0) / 14.0, 0.0, 1.0)) / 3.0, 0.04, 1.0)


## How much of the valley has been rebuilt (0..1).
func mended() -> float:
	if not st["after"]:
		return 0.0
	var n := 0
	for pr: Dictionary in GD.projects():
		n += 1 if built(pr["id"]) else 0
	return float(n) / GD.projects().size()


## Why this can't be built yet ("" = it can).
func cant_build(pid: String) -> String:
	var pr := GD.project(pid)
	if pr.is_empty() or not st["after"]:
		return "Not yet"
	if pr.has("needs") and not built(pr["needs"]):
		return "Switch the %s on first: nobody knows you're here" % GD.project(pr["needs"])["name"]
	if pid == "wall":
		for c: int in st["cars"]:
			var at: Vector3 = st["cars"][c]["pos"]
			var r := GD.YARD
			var edge := minf(minf(absf(at.x - r.position.x), absf(at.x - r.end.x)), minf(absf(at.z - r.position.y), absf(at.z - r.end.y)))
			if r.grow(3.0).has_point(Vector2(at.x, at.z)) and edge < 3.0 and not (absf(at.x) < GD.GATE_W * 0.5 - 1.0 and at.z > 0.0):
				return "The %s is in the way of the wall: move it" % V.ALL[st["cars"][c]["kind"]]["name"]
	return ""


## One piece of scrap goes into a project (E held next to its sign). From your pack, or from the bench in the bunker.
func _build(id: int, v: Dictionary, p: Player, pid: String) -> void:
	var pr := GD.project(pid)
	if pr.is_empty() or built(pid) or not st["after"]:
		return
	var at: Vector3 = GD.site(pr)[0]
	if p.global_position.distance_to(at) > 6.0:
		return
	var why := cant_build(pid)
	if why != "":
		tell("no", [why], id)
		return
	if v["pack"]["scrap"] > 0:
		v["pack"]["scrap"] -= 1
	elif st["scrap"] > 0:
		st["scrap"] -= 1
	else:
		tell("no", ["You need scrap: crates, toolboxes and car boots have it"], id)
		return
	st["built"][pid] = int(st["built"].get(pid, 0)) + 1
	sound("fix", at + Vector3.UP, -2.0, randf_range(0.85, 1.1))
	if not built(pid):
		return
	tell("msg", ["BUILT: the %s. %s." % [pr["name"], str(pr["gives"]).left(1).to_upper() + str(pr["gives"]).substr(1)], "good"])
	tell("sound2", ["victory", -8.0])
	reward("build", pr["name"], id, 1.0)
	for q: Dictionary in GD.projects():
		if not built(q["id"]):
			_save()
			return
	st["rebuilt"] = true
	tell("rebuilt", [{"days": after_n() + 1, "day": st["day"], "kills": st["kills"], "raiders": st["raiders"]}])
	_save()


## Every morning after the fog: what the garden, the well and the settlers have for you, and how the monsters are doing.
func _after_morning() -> void:
	var n := after_n()
	tell("msg", ["MORNING. Day %d since the fog lifted." % (n + 1), "good"])
	tell("sound2", ["victory", -8.0])
	var sum := {"food": 2 if built("garden") else 0, "water": 2 if built("well") else 0, "scrap": 2 * homes(), "medikits": 0}
	for pr: Dictionary in GD.projects():                 # and from every place that's open again
		if built(pr["id"]):
			for k: String in pr.get("morning", {}):
				sum[k] += int(pr["morning"][k])
	var got: PackedStringArray = []
	for k: String in sum:
		if sum[k] > 0:
			st[k] += sum[k]
			got.append("%d %s" % [sum[k], "medikit" + ("s" if sum[k] > 1 else "") if k == "medikits" else k])
	if built("open_gas"):
		st["pump"] = 12
	if not got.is_empty():
		tell("msg", ["From the valley this morning, in the bunker: " + ", ".join(got), ""])
	if GD.after_share(n) <= 0.0 and GD.after_share(n - 1) > 0.0:
		tell("msg", ["Nothing came out last night. Without the fog they couldn't live: they're gone.", "good"])
	elif GD.after_share(n) > 0.0:
		tell("msg", ["Fewer of them every night. Without the fog they're dying.", ""])


## A Fire Bomb in the air: the host works out where it lands, everybody watches it fly.
func _throw(from: Vector3, dir: Vector3, what := "fire") -> void:
	var v := dir.normalized() * 13.0 + Vector3(0, 2.6, 0)
	var at := from
	var time := 0.0
	var space := get_world_3d().direct_space_state
	while time < 4.0:
		var next := at + v * 0.04
		v.y -= 12.0 * 0.04
		time += 0.04
		var q := PhysicsRayQueryParameters3D.create(at, next, 1 | 4)
		var r := space.intersect_ray(q)
		if not r.is_empty():
			at = r["position"]
			break
		at = next
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), at + Vector3(0, -8.0, 0), 1))
	if not down.is_empty():
		at = down["position"]
	tell("bottle", [from, dir, time, what])
	var id := _next_uid
	_next_uid += 1
	get_tree().create_timer(time, false).timeout.connect(_land.bind(id, at, what))


func _land(id: int, at: Vector3, what: String) -> void:
	if what == "flare":
		tell("lit", [at])
		_flares.append([at, _time + GD.FLARE_TIME])
		return
	fires[id] = {"pos": at, "t": GD.FIRE_TIME}
	tell("burn", [at, id])


func _explode(id: int, power := GD.CHARGE_DMG, wide := GD.CHARGE_R) -> void:
	var at: Vector3 = traps[id]["pos"]
	if traps[id]["node"]:
		traps[id]["node"].queue_free()
	traps.erase(id)
	_lists_dirty = true
	tell("boom", [at + Vector3(0, 0.6, 0)])
	for f: Foe in foes_near(at, wide + 2.5):
		var d := maxf(0.0, f.global_position.distance_to(at) - f.radius)
		if d < wide:
			_shared = true
			f.take_hit(power * (1.0 - 0.6 * d / wide) * (2.0 if f is Mother else 1.0), 100.0, at, 1, 2)
			_shared = false
	for p: Node3D in people():
		var d: float = p.global_position.distance_to(at)
		if d < wide and clear_line(at + Vector3(0, 0.8, 0), p.global_position + Vector3(0, 1.2, 0)):
			hurt_person(p, (150.0 if wide > 5.0 else 70.0) * (1.0 - d / wide), at, "the blast", 2)
	if wide < 5.0:
		return
	if not st["mother"] and at.distance_to(Cave.SOURCE) < GD.CHARGE_R + 1.0:
		win()
		return
	if not st["cave"] and at.distance_to(Vector3(Cave.MOUTH.x, 0, Cave.MOUTH.y)) < 8.0:
		st["cave"] = true
		tell("msg", ["THE CAVE IS OPEN", "bad"])
		sound("mother", Cave.DEN, 6.0, 0.8)


# ================================================================= people doing things
## Ask to do something. kind: what; arg: which. The host decides.
func do(kind: String, arg: Variant = null) -> void:
	if host:
		_act(multiplayer.get_unique_id(), kind, arg)
	else:
		_act_seq += 1
		_acts.append([_act_seq, kind, arg])
		_act_at[_act_seq] = Time.get_ticks_msec()
		if _acts.size() > 40:
			_acts.pop_front()
		_send_acts()


## A friend's button presses go to the host numbered, again and again (10 times a second) until the host says it has
## them. Nothing waits for a lost message to be noticed and sent again: on bad Wi-Fi that could take seconds.
func _send_acts() -> void:
	if not _acts.is_empty():
		_c_acts.rpc_id(1, int(Net.cfg.get("run", 0)), _acts.slice(0, 10))


@rpc("any_peer", "call_remote", "unreliable", 6)
func _c_acts(run: int, list: Array) -> void:
	if not is_inside_tree() or not host or run != int(Net.cfg.get("run", 0)) or list.size() > 10:
		return
	var id := multiplayer.get_remote_sender_id()
	if not vit.has(id):
		return
	var done: int = _acts_done.get(id, 0)
	for e: Variant in list:
		if typeof(e) != TYPE_ARRAY or e.size() != 3 or typeof(e[0]) != TYPE_INT or typeof(e[1]) != TYPE_STRING:
			return
		if e[0] > done and e[0] <= done + 64 and (e[1] as String).length() < 24:        # each one once, in order
			done = e[0]
			_acts_done[id] = done
			_act(id, e[1], e[2])
			_send_t = minf(_send_t, 0.0)         # tell everybody what it did now, not at the next round
	_s_acts.rpc_id(id, done)


@rpc("authority", "call_remote", "unreliable", 6)
func _s_acts(done: int) -> void:
	if is_inside_tree():
		while not _acts.is_empty() and _acts[0][0] <= done:
			var took := (Time.get_ticks_msec() - int(_act_at.get(_acts[0][0], Time.get_ticks_msec()))) / 1000.0
			if took > 1.0 and _acts[0][1] != "busy":
				Net.note("A button press (%s) took %.1f s to reach the host." % [_acts[0][1], took])
			_act_at.erase(_acts[0][0])
			_acts.pop_front()


@rpc("any_peer", "call_remote", "reliable")
func _c_do(kind: String, arg: Variant) -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	if host and kind.length() < 24:
		_act(multiplayer.get_remote_sender_id(), kind, arg)
		_send_t = minf(_send_t, 0.0)         # tell everybody what it did now, not at the next round


func _near(p: Player, at: Vector3, r := 4.2) -> bool:
	return p.global_position.distance_to(at) < r


func _act(id: int, kind: String, arg: Variant) -> void:
	if not vit.has(id) or not people_nodes.has(id) or st["over"]:
		return
	var v: Dictionary = vit[id]
	var p: Player = people_nodes[id]
	var pack: Dictionary = v["pack"]
	if kind == "crawl":
		# down, with friends in the game but nobody coming: back to the bunker, and your pack stays where you fell
		if v["dead"] and vit.size() > 1 and v["down"] >= GD.CRAWL:
			var left := {}
			for k: String in pack:
				if pack[k] > 0 and k != "mask":
					left[k] = pack[k]
					pack[k] = 0
			if not left.is_empty():
				drop_bag(p.global_position, left)
			v["dead"] = false
			v["torn"] = 0
			v["hp"] = 30.0
			v["food"] = maxf(v["food"], 25.0)
			v["water"] = maxf(v["water"], 25.0)
			tell("wake", [], id)
			tell("msg", ["%s crawled back to the bunker (their pack is where they fell)" % Net.player_name(id), "warn"])
		return
	if kind == "selfrevive":
		if v["dead"] and vit.size() == 1 and pack["medikit"] > 0:
			pack["medikit"] -= 1
			_raise(id)
		return
	if v["dead"]:
		return
	var b := world.bunker
	match kind:
		"shot":
			_shot(id, p, arg)
		"door":
			if _near(p, Bunker.DOOR_POS) and not st["broken"]:
				st["door_open"] = not st["door_open"]
				sound("door_move", Bunker.DOOR_POS)
		"build":
			if typeof(arg) == TYPE_STRING:
				_build(id, v, p, arg)
		"fix":
			if _near(p, Bunker.DOOR_POS) and st["door_hp"] < GD.DOOR_HP:
				st["door_hp"] = minf(GD.DOOR_HP, st["door_hp"] + GD.DOOR_FIX * 0.25)
				sound("fix", Bunker.DOOR_POS, -2.0, randf_range(0.9, 1.1))
				if st["broken"] and st["door_hp"] >= 40.0:
					st["broken"] = false
					st["door_open"] = false
					tell("msg", ["The door's back up!", "good"])
		"shutter":
			if typeof(arg) == TYPE_INT and arg in [0, 1] and p.inside():
				st["shut"][arg] = not st["shut"][arg]
				sound("shutter", Vector3(-3.0, 1.5, 4.0) if arg == 0 else Vector3(5.0, 1.5, 1.1))
		"armor":
			if p.inside():
				v["armor"] = GD.ARMOR
				tell("got", ["Armour on"], id)
		"medikits":
			if p.inside():
				if pack["medikit"] >= GD.PACK["medikit"]:
					tell("no", ["You can carry %d medikits" % GD.PACK["medikit"]], id)
				elif st["medikits"] > 0:
					st["medikits"] -= 1
					pack["medikit"] += 1
					tell("got", ["+1 medikit"], id)
				else:
					tell("no", ["No medikits left. Try the Clinic."], id)
		"masks":
			if p.inside():
				if pack["mask"] > 0:
					st["masks"] += pack["mask"]
					pack["mask"] = 0
					tell("got", ["Spare mask on the hook"], id)
				elif v["has"] and (v["glass"] < 99.0 or (counts_filters() and (v["filter"] < GD.FILTER_LIFE - 5.0 or pack["filter"] < 1))):
					v["glass"] = 100.0
					if counts_filters():
						v["filter"] = GD.FILTER_LIFE
						pack["filter"] = maxi(pack["filter"], 1)
					tell("got", ["New glass in your mask" if not counts_filters() else "New glass, a fresh filter and one spare"], id)
				elif v["has"]:
					tell("no", ["You've got yours. Press G to wear it."], id)
				elif st["masks"] > 0:
					st["masks"] -= 1
					v["has"] = true
					tell("got", ["Gas mask! Press G to put it on before you go out."], id)
				else:
					tell("no", ["None left. There are two in the Old House."], id)
		"mask":
			if v["has"]:
				v["on"] = not v["on"]
				tell("sound2", ["mask_on", 0.0], id)
			else:
				tell("no", ["You haven't got a gas mask yet"], id)
		"food", "water":
			if p.inside():
				if pack[kind] > 0:
					st[kind] += pack[kind]
					tell("got", ["%d %s on the shelf" % [pack[kind], kind]], id)
					pack[kind] = 0
				else:
					_consume(id, v, kind, st, kind)
		"table":
			if p.inside():
				var did := false
				for k: String in ["food", "water"]:
					if v[k] < 92.0 and st[k] > 0:
						did = _consume(id, v, k, st, k) or did
				if not did:
					tell("no", ["You're full" if v["food"] >= 92.0 and v["water"] >= 92.0 else "The shelves are empty. Search the buildings!"], id)
		"eat":
			var k: String = "water" if (v["water"] < v["food"] and pack["water"] > 0) or pack["food"] == 0 else "food"
			if pack[k] > 0:
				_consume(id, v, k, pack, k)
			else:
				tell("no", ["Nothing to eat or drink in your pack"], id)
		"heal":
			if pack["medikit"] <= 0:
				tell("no", ["No medikit in your pack"], id)
			elif v["hp"] >= max_hp(id) - 1.0:
				tell("no", ["You're fine"], id)
			else:
				pack["medikit"] -= 1
				v["hp"] = minf(max_hp(id), v["hp"] + GD.MEDIKIT_HEAL)
				sound("heal", p.global_position + Vector3.UP)
				tell("got", ["Patched up"], id)
		"revive":
			if typeof(arg) == TYPE_INT and vit.has(arg) and vit[arg]["dead"] and _near(p, people_nodes[arg].global_position):
				if pack["medikit"] > 0:
					pack["medikit"] -= 1
					_raise(arg)
				else:
					tell("no", ["You need a medikit to revive them"], id)
		"search":
			if typeof(arg) == TYPE_INT and arg >= 0 and arg < world.containers.size() and _near(p, world.containers[arg]["pos"]):
				_search(id, v, arg)
		"bag":
			if typeof(arg) == TYPE_INT and bags.has(arg) and _near(p, bags[arg]["pos"]):
				_give(id, v, bags[arg]["has"])
				if int(bags[arg]["has"].values().reduce(func(a: int, c: int) -> int: return a + c, 0)) <= 0:
					if bags[arg]["node"]:
						bags[arg]["node"].queue_free()
					bags.erase(arg)
					if arg == _drop_bag:
						st["drop"] = Vector3.ZERO
				_lists_dirty = true
		"ride":
			if typeof(arg) == TYPE_INT and st["cars"].has(arg) and p.riding == 0 and p.global_position.distance_to(st["cars"][arg]["pos"]) < 7.0:
				var at: int = (st["cars"][arg]["seats"] as Array).find(0)
				if at < 0:
					tell("no", ["No seats left"], id)
				else:
					st["cars"][arg]["seats"][at] = id
					st["cars"][arg]["used"] = true
					if car_home(arg) and (cars[arg] as Car).d["gun"] != "":
						st["cars"][arg]["ammo"] = V.GUNS[(cars[arg] as Car).d["gun"]]["belt"]      # there's plenty in the bunker
					sound("shutter", st["cars"][arg]["pos"] + Vector3.UP, 0.0, 0.9)
		"seat":
			var c := car_of(id)
			if c != 0 and typeof(arg) == TYPE_INT and arg >= 0 and arg < (st["cars"][c]["seats"] as Array).size():
				var seats: Array = st["cars"][c]["seats"]
				if seats[arg] == 0:
					seats[seats.find(id)] = 0
					seats[arg] = id
				elif seats[arg] != id:
					tell("no", ["%s is sitting there" % Net.player_name(seats[arg])], id)
		"leave":
			var c := car_of(id)
			if c != 0:
				if absf((cars[c] as Car).speed) > 9.0:
					tell("no", ["Slow down first!"], id)
				else:
					var seats: Array = st["cars"][c]["seats"]
					seats[seats.find(id)] = 0
					sound("shutter", st["cars"][c]["pos"] + Vector3.UP, 0.0, 0.8)
		"carlights":
			var c := car_of(id)
			if c != 0 and st["cars"][c]["seats"][0] == id:
				st["cars"][c]["lights"] = not st["cars"][c]["lights"]
		"horn":
			var c := car_of(id)
			if c != 0:
				sound("horn", st["cars"][c]["pos"] + Vector3.UP)
				for m: Foe in foes_near(st["cars"][c]["pos"], 45.0):
					if m is Monster and m.mode == Monster.CALM and not m.cave:
						m.goal = wander_point(st["cars"][c]["pos"], 4.0)
						m.rest = 0.0
		"bump":
			if typeof(arg) == TYPE_ARRAY and arg.size() == 2 and car_of(id) == arg[0] and typeof(arg[1]) == TYPE_FLOAT:
				var hit := clampf(arg[1], 0.0, 40.0)
				hurt_car(arg[0], (hit - 4.0) * 5.0 * (0.5 if "ram" in st["cars"][arg[0]]["ups"] else 1.0))
				sound("crash", p.global_position + Vector3.UP, clampf(hit * 0.4 - 6.0, -6.0, 3.0), 1.0)
		"carfix":
			if typeof(arg) == TYPE_INT and st["cars"].has(arg) and p.global_position.distance_to(st["cars"][arg]["pos"]) < 8.0:
				_fix_car(id, v, arg)
		"carfuel":
			if typeof(arg) == TYPE_INT and st["cars"].has(arg) and pack["fuel"] > 0 and p.global_position.distance_to(st["cars"][arg]["pos"]) < 8.0:
				var i: Dictionary = st["cars"][arg]
				var gives: float = V.ALL[i["kind"]]["tank"]
				if gives > 0.0 and i["fuel"] < 97.0:
					pack["fuel"] -= 1
					i["fuel"] = minf(100.0, i["fuel"] + gives)
					sound("drink", i["pos"] + Vector3.UP, 4.0, 0.6)
					tell("got", ["%s: %d%% fuel" % [V.ALL[i["kind"]]["name"], int(i["fuel"])]], id)
		"pump":
			if _near(p, world.pumps, 5.0):
				if st["pump"] <= 0:
					tell("no", ["It's dry. A bit more seeps through by tomorrow."], id)
				elif pack["fuel"] >= GD.PACK["fuel"]:
					tell("no", ["You can carry %d cans" % GD.PACK["fuel"]], id)
				else:
					st["pump"] -= 1
					pack["fuel"] += 1
					sound("drink", world.pumps, 4.0, 0.5)
					tell("got", ["+1 can of fuel"], id)
		"boot":
			if typeof(arg) == TYPE_INT and st["cars"].has(arg) and p.global_position.distance_to(st["cars"][arg]["pos"]) < 9.0:
				_boot(id, v, arg)
		"carup":
			if p.inside() and typeof(arg) == TYPE_ARRAY and arg.size() == 2 and st["cars"].has(arg[0]):
				_upgrade(id, arg[0], str(arg[1]))
		"vshot":
			_vehicle_shot(id, p, arg)
		"intel":
			if p.inside() and pack["intel"] > 0:
				var before := intel_step()
				st["intel"] += pack["intel"]
				tell("got", ["%d intel on the board" % pack["intel"]], id)
				pack["intel"] = 0
				tell("intel", [], id)
				for s in range(before, intel_step()):
					tell("msg", [GD.INTEL_SAYS[s][0], "big"])
					tell("msg", [GD.INTEL_SAYS[s][1], "good"])
		"hail":
			# E at somebody waiting by the window. A real trader trades. A fake one was waiting for exactly this.
			if typeof(arg) == TYPE_INT and foes.has(arg) and foes[arg] is Trader and (foes[arg] as Trader).fake and (foes[arg] as Trader).mode == Trader.WAIT:
				tell("msg", ["IT'S A TRAP!", "bad"])
				hurt_person(p, 30.0, (foes[arg] as Foe).global_position, "a raider")
				trader_turns(foes[arg])
		"radio":
			if p.inside():
				_listen(id)
		"ping":
			if typeof(arg) == TYPE_VECTOR3 and (arg as Vector3).is_finite() and p.global_position.distance_to(arg) < 140.0:
				tell("ping", [id, arg])
		"say":
			if typeof(arg) == TYPE_INT and arg >= 0 and arg < Hud.SAYINGS.size():
				tell("say", [id, arg])
		"stab":
			if typeof(arg) == TYPE_INT and foes.has(arg):
				var f: Foe = foes[arg]
				if f.global_position.distance_to(p.global_position) < GD.KNIFE["reach"] + f.radius + 0.6:
					var calm := (f is Monster and f.mode in [Monster.CALM, Monster.WARN]) or (f is Raider and f.target == null)
					hush = true
					f.take_hit((GD.KNIFE["sneak"] if calm else GD.KNIFE["dmg"]) * level_dmg(id), 6.0, p.global_position, id)
					hush = false
					sound("stab", f.global_position + Vector3.UP)
		"flare":
			if typeof(arg) == TYPE_ARRAY and arg.size() == 2 and typeof(arg[0]) == TYPE_VECTOR3 and typeof(arg[1]) == TYPE_VECTOR3:
				if pack["flare"] <= 0:
					tell("no", ["No flares. Make some at the workbench."], id)
				elif (arg[0] as Vector3).is_finite() and (arg[1] as Vector3).is_finite() and _near(p, arg[0]):
					pack["flare"] -= 1
					_throw(arg[0], (arg[1] as Vector3).limit_length(1.0), "flare")
		"mod":
			if p.inside() and typeof(arg) == TYPE_ARRAY and arg.size() == 2:
				_fit(id, str(arg[0]), str(arg[1]))
		"buy", "sell":
			if typeof(arg) == TYPE_INT and trader_here(p):
				_trade(id, v, kind == "buy", arg)
		"log":
			if not st["mother"] and _near(p, Cave.LOG):
				tell("log")
		"charges":
			if not st["mother"] and _near(p, Cave.CRATE):
				if pack["charge"] >= GD.PACK["charge"]:
					tell("no", ["You've got enough. Put one by the tank (6, then click)."], id)
				else:
					pack["charge"] += 1
					tell("got", ["A Blast Charge. Press 6, put it by the tank, and RUN."], id)
		"throw":
			if typeof(arg) == TYPE_ARRAY and arg.size() == 2 and typeof(arg[0]) == TYPE_VECTOR3 and typeof(arg[1]) == TYPE_VECTOR3 and pack["fire"] > 0:
				if (arg[0] as Vector3).is_finite() and (arg[1] as Vector3).is_finite() and _near(p, arg[0]):
					pack["fire"] -= 1
					_throw(arg[0], (arg[1] as Vector3).limit_length(1.0))
		"bench":
			if p.inside() and pack["scrap"] > 0:
				st["scrap"] += pack["scrap"]
				tell("got", ["%d scrap on the bench" % pack["scrap"]], id)
				pack["scrap"] = 0
		"make":
			if p.inside() and typeof(arg) == TYPE_STRING:
				_make(id, v, arg)
		"place":
			if typeof(arg) == TYPE_ARRAY and arg.size() == 3 and typeof(arg[0]) == TYPE_STRING and typeof(arg[1]) == TYPE_VECTOR3 and typeof(arg[2]) == TYPE_FLOAT:
				if GD.TRAPS.has(arg[0]) and arg[0] != "fire" and pack[arg[0]] > 0 and _near(p, arg[1]) and (arg[1] as Vector3).is_finite():
					pack[arg[0]] -= 1
					add_trap(arg[0], arg[1], arg[2])
					sound("fix", arg[1], 0.0, 0.8)
		"trap":
			if typeof(arg) == TYPE_INT and traps.has(arg) and _near(p, traps[arg]["pos"]):
				var tr: Dictionary = traps[arg]
				if tr["kind"] == "lure":
					tr["on"] = 0.0 if tr["on"] > 0.0 else GD.LURE_TIME
				elif tr["kind"] == "turret":
					tr["ammo"] = GD.TURRET_AMMO
					tell("got", ["Scare Gun reloaded"], id)
					sound("reload", tr["pos"])
				_lists_dirty = true
		"untrap":
			if typeof(arg) == TYPE_INT and traps.has(arg) and _near(p, traps[arg]["pos"]):
				var tr: Dictionary = traps[arg]
				if tr["kind"] == "charge":
					tell("no", ["It's lit. RUN!"], id)
				elif pack[tr["kind"]] >= GD.PACK[tr["kind"]]:
					tell("no", ["Your pack's full of those"], id)
				else:
					pack[tr["kind"]] += 1
					tr["node"].queue_free()
					traps.erase(arg)
					_lists_dirty = true
					tell("got", ["%s picked up" % GD.TRAPS[tr["kind"]]["name"]], id)


func _consume(id: int, v: Dictionary, what: String, from: Dictionary, key: String) -> bool:
	if from[key] <= 0:
		tell("no", ["No %s left. Search the buildings!" % what], id)
		return false
	if v[what] >= 96.0:
		tell("no", ["You're not %s" % ("hungry" if what == "food" else "thirsty")], id)
		return false
	from[key] -= 1
	v[what] = minf(100.0, v[what] + (GD.FOOD_GIVES if what == "food" else GD.WATER_GIVES))
	tell("sound2", ["eat" if what == "food" else "drink", 0.0], id)
	return true


func _raise(id: int) -> void:
	var v: Dictionary = vit[id]
	v["dead"] = false
	v["torn"] = 0
	st["revives"] += 1
	v["hp"] = GD.REVIVE_HP
	v["food"] = maxf(v["food"], 25.0)
	v["water"] = maxf(v["water"], 25.0)
	sound("heal", people_nodes[id].global_position + Vector3.UP)
	tell("msg", ["%s is back on their feet" % Net.player_name(id), "good"])


## What's in a cupboard: rolled when it's opened.
func _search(id: int, v: Dictionary, i: int) -> void:
	if empty.has(i):
		tell("no", ["Empty"], id)
		return
	var c: Dictionary = world.containers[i]
	var got := {}
	if not (c["fixed"] as Dictionary).is_empty():
		got = (c["fixed"] as Dictionary).duplicate()
	else:
		for again in (2 if c["far"] else 1):
			for e: Array in GD.LOOT[c["kind"]]:
				if randf() < float(e[1]):
					got[e[0]] = int(got.get(e[0], 0)) + randi_range(e[2], e[3])
	if c["paper"] and not st["papers"].has(i):       # somebody's notes, left where they hid
		st["papers"][i] = true
		got["intel"] = 1
	sound("rummage", c["pos"])
	empty[i] = true
	_lists_dirty = true
	if got.is_empty():
		tell("no", ["Nothing in here"], id)
		return
	_give(id, v, got)
	if int(got.values().reduce(func(a: int, b: int) -> int: return a + b, 0)) > 0:
		drop_bag(people_nodes[id].global_position + Vector3(0.4, 0, 0.4), got)        # what didn't fit


## Put things in somebody's pack; what doesn't fit stays in `has`.
func _give(id: int, v: Dictionary, has: Dictionary) -> void:
	var got := {}
	for k: String in has.keys():
		var n: int = has[k]
		if k == "mask" and not v["has"] and n > 0:
			v["has"] = true
			v["on"] = true
			has[k] -= 1
			n -= 1
			got["mask"] = 1
		var room: int = (GD.PACK[k] if GD.PACK.has(k) else 3) - v["pack"][k]
		var take := clampi(n, 0, maxi(room, 0))
		if take > 0:
			v["pack"][k] += take
			has[k] -= take
			got[k] = int(got.get(k, 0)) + take
	if got.is_empty():
		tell("no", ["Your pack's full. Take it to the bunker."], id)
	else:
		tell("got", ["+ " + list_items(got)], id)


func _make(id: int, v: Dictionary, what: String) -> void:
	var cost := 0
	if GD.TRAPS.has(what):
		cost = GD.TRAPS[what]["cost"]
		if int(GD.TRAPS[what].get("needs", 0)) > intel_step():
			tell("no", ["You need more intel first"], id)
			return
		if v["pack"][what] >= GD.PACK[what]:
			tell("no", ["You can carry %d of those" % GD.PACK[what]], id)
			return
	elif what == "mask":
		cost = GD.MASK_COST
	elif what == "flare" or what == "filter":
		cost = 1 if what == "flare" else 2
		if v["pack"][what] >= GD.PACK[what]:
			tell("no", ["You can't carry any more"], id)
			return
	elif what == "plasma" and not st["plasma"]:
		cost = GD.PLASMA_COST
		if intel_step() < 2:
			tell("no", ["You need more intel first"], id)
			return
	elif what == "flamer" and not st["flamer"]:
		cost = GD.FLAMER_COST
		if intel_step() < 1:
			tell("no", ["You need more intel first"], id)
			return
	elif what == "vision" and st["vision"] < GD.VISION.size() - 1:
		cost = GD.VISION[st["vision"] + 1]["cost"]
	else:
		return
	if st["scrap"] < cost:
		tell("no", ["You need %d scrap" % cost], id)
		return
	st["scrap"] -= cost
	sound("fix", Vector3(4.4, 1.1, -1.5))
	if what == "vision":
		st["vision"] += 1
		tell("msg", [GD.VISION[st["vision"]]["name"] + " fitted", "good"])
	elif what == "plasma":
		st["plasma"] = true
		tell("msg", ["The Plasma Rifle's on the gun wall", "good"])
	elif what == "flamer":
		st["flamer"] = true
		tell("msg", ["The Flamethrower's on the gun wall", "good"])
	elif what == "flare" or what == "filter":
		v["pack"][what] = mini(GD.PACK[what], v["pack"][what] + (2 if what == "flare" else 1))
		tell("got", ["+2 flares. Press N to throw one." if what == "flare" else "+1 filter"], id)
	elif what == "mask":
		st["masks"] += 1
		tell("got", ["A gas mask, on the hook by the door"], id)
	else:
		v["pack"][what] += 1
		tell("got", ["%s made. Press %d to hold it, click to use it." % [GD.TRAPS[what]["name"], (3 + GD.TRAP_ORDER.find(what)) % 10]], id)


# ================================================================= looking after the vehicles
## One piece of scrap's worth of mending. Scrap comes from your pack, or from the bench if it's parked at home.
func _fix_car(id: int, v: Dictionary, cid: int) -> void:
	var i: Dictionary = st["cars"][cid]
	var full: float = V.stat(i["kind"], i["ups"])["hp"]
	if i["hp"] >= full - 0.5:
		return
	if v["pack"]["scrap"] > 0:
		v["pack"]["scrap"] -= 1
	elif car_home(cid) and st["scrap"] > 0:
		st["scrap"] -= 1
	else:
		tell("no", ["You need scrap to fix it"], id)
		return
	i["hp"] = minf(full, i["hp"] + full * float(V.ALL[i["kind"]]["fix"]) / 100.0)
	sound("fix", i["pos"] + Vector3.UP, -2.0, randf_range(0.85, 1.1))
	if not i["run"] and i["hp"] >= full * V.DRIVES_AT / 100.0:
		i["run"] = true
		tell("msg", ["The %s runs!" % V.ALL[i["kind"]]["name"], "good"])


const BOOT := ["food", "water", "scrap", "medikit", "fuel"]

static func boot_count(i: Dictionary) -> int:
	var n := 0
	for k: String in i["cargo"]:
		n += int(i["cargo"][k])
	return n


## The back of a vehicle: at home everything goes straight into the bunker; otherwise put your things in, or take some out.
func _boot(id: int, v: Dictionary, cid: int) -> void:
	var i: Dictionary = st["cars"][cid]
	var cargo: Dictionary = i["cargo"]
	var pack: Dictionary = v["pack"]
	if car_home(cid) and boot_count(i) > int(cargo.get("fuel", 0)):
		var out := {}
		for k: String in ["food", "water", "scrap", "medikit"]:
			if int(cargo.get(k, 0)) > 0:
				out[k] = cargo[k]
				st["medikits" if k == "medikit" else k] += cargo[k]
				cargo.erase(k)
		sound("rummage", i["pos"] + Vector3.UP)
		tell("msg", ["Unloaded into the bunker: %s" % list_items(out), "good"])
		return
	var room: int = int(V.ALL[i["kind"]]["hold"]) - boot_count(i)
	var put := {}
	for k: String in BOOT:
		var n: int = mini(pack[k] - (1 if k == "medikit" else 0), room)
		if n > 0:
			pack[k] -= n
			cargo[k] = int(cargo.get(k, 0)) + n
			room -= n
			put[k] = n
	if not put.is_empty():
		sound("rummage", i["pos"] + Vector3.UP)
		tell("got", ["In the back: %s" % list_items(put)], id)
	elif boot_count(i) > 0 and room > 0:
		_give(id, v, cargo)
	else:
		tell("no", ["The back's full" if room <= 0 else "Nothing to put in"], id)


func _upgrade(id: int, cid: int, up: String) -> void:
	var i: Dictionary = st["cars"][cid]
	if not up in V.ALL[i["kind"]]["fits"] or up in i["ups"]:
		return
	if not car_home(cid):
		tell("no", ["Park it by the bunker first"], id)
		return
	var cost: int = V.UPGRADES[up]["cost"]
	if st["scrap"] < cost:
		tell("no", ["You need %d scrap" % cost], id)
		return
	st["scrap"] -= cost
	var was: float = V.stat(i["kind"], i["ups"])["hp"]
	i["ups"] = i["ups"] + [up]
	var now := V.stat(i["kind"], i["ups"])
	i["hp"] *= float(now["hp"]) / was
	if up in ["mount", "nade"]:
		i["ammo"] = V.GUNS[now["gun"]]["belt"]
	sound("fix", Vector3(4.4, 1.1, -1.5))
	tell("msg", ["%s fitted to the %s" % [V.UPGRADES[up]["name"], V.ALL[i["kind"]]["name"]], "good"])


## The gun on a vehicle. arg = [from, direction, [uid, ...], where it landed]
func _vehicle_shot(id: int, p: Player, arg: Variant) -> void:
	var c := car_of(id)
	if c == 0 or typeof(arg) != TYPE_ARRAY or arg.size() != 4 or typeof(arg[0]) != TYPE_VECTOR3 or typeof(arg[1]) != TYPE_VECTOR3 or typeof(arg[2]) != TYPE_ARRAY \
			or typeof(arg[3]) != TYPE_VECTOR3 or not (arg[3] as Vector3).is_finite() or (arg[2] as Array).size() > 1:
		return
	var car: Car = cars[c]
	var i: Dictionary = st["cars"][c]
	if car.gun_seat() != p.seat or i["ammo"] <= 0:
		return
	var g: Dictionary = V.GUNS[car.d["gun"]]
	var ok: float = _fire_budget.get(id, 0.0)
	if _time < ok - 0.35:
		return
	_fire_budget[id] = maxf(ok, _time) + 60.0 / float(g["rpm"])
	i["ammo"] -= 1
	if g.has("wide"):
		tell("boom", [arg[3]])
		for f: Foe in foes_near(arg[3], float(g["wide"]) + 2.0):
			var dist := maxf(0.0, f.global_position.distance_to(arg[3]) - f.radius)
			if dist < float(g["wide"]):
				f.take_hit(float(g["dmg"]) * (1.0 - 0.6 * dist / float(g["wide"])), 20.0, arg[3], id, 2)
	else:
		for u: Variant in arg[2]:
			if typeof(u) == TYPE_INT and foes.has(u):
				(foes[u] as Foe).take_hit(g["dmg"], 8.0, p.global_position, id, 2 if randf() < 0.4 else 0)
	_loud(p.global_position)
	for peer: int in _ready_peers:
		if peer != id:
			_fx.rpc_id(peer, "vshot", [c, arg[3]])
	if id != multiplayer.get_unique_id():
		_ev("vshot", [c, arg[3]])


## A loud shot. Calm monsters a way off come over for a look; close by, their eyes go orange, and the third shot
## in a row makes them attack. (Silencers, the crossbow, the knife and the Flamethrower don't do this.)
func _loud(from: Vector3) -> void:
	for uid: int in foes:
		var m: Foe = foes[uid]
		if not (m is Monster) or m.cave or m.leaving or not m.mode in [Monster.CALM, Monster.WARN]:
			continue
		var dist := m.global_position.distance_to(from)
		if dist < GD.ANNOY:
			if m.mode == Monster.CALM:
				m.mode = Monster.WARN
				m.warn_t = 0.0
				sound("growl", m.eye_pos(), 4.0, 1.0)
			m.warn_t += 0.6
			m.heard = 3.0
		elif dist < GD.LOUD and m.mode == Monster.CALM:
			m.goal = wander_point(from, 5.0)
			m.rest = 0.0


## The gun as it is now, with what's been fitted.
func gun_stats(g: String) -> Dictionary:
	var fitted: Array = st["mods"].get(g, [])
	var key := "%s%d" % [g, fitted.size()]
	if not _gun_cache.has(key):
		_gun_cache[key] = GD.gun_with(g, fitted)
	return _gun_cache[key]


func _fit(id: int, g: String, m: String) -> void:
	if not GD.GUNS.has(g) or not GD.MODS.has(m) or not g in GD.MODS[m]["fits"]:
		return
	var fitted: Array = st["mods"].get(g, [])
	if m in fitted:
		return
	if st["scrap"] < int(GD.MODS[m]["cost"]):
		tell("no", ["You need %d scrap" % GD.MODS[m]["cost"]], id)
		return
	st["scrap"] -= int(GD.MODS[m]["cost"])
	st["mods"][g] = fitted + [m]
	sound("fix", Vector3(4.4, 1.1, -1.5))
	tell("msg", ["%s fitted to the %s" % [GD.MODS[m]["name"], GD.GUNS[g]["name"]], "good"])


func _trade(id: int, v: Dictionary, buying: bool, i: int) -> void:
	var list: Array = GD.BUY if buying else GD.SELL
	if i < 0 or i >= list.size():
		return
	var what: String = list[i][0]
	var n: int = list[i][1]
	var price: int = list[i][2]
	var pack: Dictionary = v["pack"]
	if buying:
		if pack["mil"] < price:
			tell("no", ["You need %d army rounds" % price], id)
		elif pack[what] + n > GD.PACK[what]:
			tell("no", ["Your pack's full of those"], id)
		else:
			pack["mil"] -= price
			pack[what] += n
			tell("got", ["+ " + list_items({what: n})], id)
	elif pack[what] < n:
		tell("no", ["You haven't got that"], id)
	else:
		pack[what] -= n
		pack["mil"] = mini(GD.PACK["mil"], pack["mil"] + price)
		tell("got", ["+%d army rounds" % price], id)


func add_trap(kind: String, pos: Vector3, yaw: float, hp := -1.0, ammo := GD.TURRET_AMMO) -> void:
	var id := _next_uid
	_next_uid += 1
	traps[id] = {"id": id, "kind": kind, "pos": pos, "yaw": yaw, "hp": hp if hp > 0.0 else GD.TRAPS[kind]["hp"], "on": GD.LURE_TIME if kind == "lure" else (GD.CHARGE_FUSE if kind == "charge" else 0.0),
		"ammo": ammo, "node": null}
	_lists_dirty = true
	_show_lists()


## Somebody fired. arg = [gun, from, direction, [[uid, head], ...], army round?] (one entry per bullet or pellet that hit)
func _shot(id: int, p: Player, arg: Variant) -> void:
	if typeof(arg) != TYPE_ARRAY or arg.size() != 5 or typeof(arg[0]) != TYPE_STRING or not GD.GUNS.has(arg[0]) or typeof(arg[1]) != TYPE_VECTOR3 \
			or typeof(arg[2]) != TYPE_VECTOR3 or typeof(arg[3]) != TYPE_ARRAY:
		return
	var g: Dictionary = gun_stats(arg[0])
	if GD.BUILT.has(arg[0]) and not st[arg[0]]:
		return
	var from: Vector3 = arg[1]
	var dir: Vector3 = arg[2]
	if not from.is_finite() or not dir.is_finite() or from.distance_to(p.global_position) > 5.0 or (arg[3] as Array).size() > int(g["pellets"]):
		return
	# nobody fires faster than the gun does
	var now := _time
	var ok: float = _fire_budget.get(id, 0.0)
	if now < ok - 0.35:
		return
	_fire_budget[id] = maxf(ok, now) + 60.0 / float(g["rpm"])
	dir = dir.normalized()
	hush = g.get("quiet", false)
	var strong := 1.0
	if arg[4] == true and vit[id]["pack"]["mil"] > 0 and not arg[0] in ["crossbow", "flamer", "plasma"]:
		vit[id]["pack"]["mil"] -= 1
		strong = GD.MIL_DMG
	for h: Variant in arg[3]:
		if typeof(h) != TYPE_ARRAY or h.size() != 2 or not foes.has(h[0]):
			continue
		var f: Foe = foes[h[0]]
		var dist := from.distance_to(f.global_position)
		if dist > float(g["range"]) + 4.0:
			continue
		var dmg: float = g["dmg"] * clampf(1.25 - dist / float(g["range"]) * 0.75, 0.4, 1.0) * (1.8 if h[1] == true else 1.0) * strong * level_dmg(id)
		if f is Mother and h[1] == true:
			(f as Mother).hit_heart(dmg / 1.8)
		elif arg[0] == "flamer":
			f.take_hit(dmg * (5.0 if f is Egg else 1.0), dmg * 1.3, from, id)
		else:
			f.take_hit(dmg, dmg * 0.1, from, id, 3 if arg[0] == "plasma" else 0)         # (plasma leaves nothing)
	# a bullet going past a calm monster makes it angry too
	for uid: int in foes:
		var m: Foe = foes[uid]
		if m is Monster and m.mode in [Monster.CALM, Monster.WARN]:
			var c := m.eye_pos() - from
			var along := clampf(c.dot(dir), 0.0, minf(float(g["range"]), 70.0))
			if (c - dir * along).length() < GD.SHOT_NOTICE and along > 1.0:
				m.provoke(from)
	if not hush:
		_loud(from)
	hush = false
	for peer: int in _ready_peers:
		if peer != id:
			_fx.rpc_id(peer, "shot", [id, from + dir * 30.0, arg[0]])
	if id != multiplayer.get_unique_id():
		_ev("shot", [id, from + dir * 30.0, arg[0]])


# ================================================================= telling everybody
## An event for everybody (or just one person): shown the same way on the host and on every friend's screen.
const SOFT := ["snd", "blood", "shot", "fshot", "tshot", "vshot", "zap"]

func tell(what: String, args: Array = [], who := 0) -> void:
	if who == 0 or who == multiplayer.get_unique_id():
		_ev(what, args)
	for id: int in _ready_peers:
		if who == 0 or who == id:
			if what in SOFT:
				_fx.rpc_id(id, what, args)
			else:
				_ev.rpc_id(id, what, args)


func sound(n: String, at: Vector3, db := 0.0, pitch := 1.0) -> void:
	tell("snd", [n, at, db, pitch])


@rpc("authority", "call_remote", "reliable")
func _ev(what: String, a: Array) -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	match what:
		"snd": Sfx.play3d(a[0], a[1], a[2], a[3])
		"sound2": Sfx.play2d(a[0], a[1])
		"msg": hud.message(a[0], a[1])
		"got":
			hud.note(a[0], true)
			Sfx.play2d("pickup")
		"no":
			hud.note(a[0], false)
			Sfx.play2d("dry")
		"hurt":
			me.on_hurt(a[0], a[1])
		"shot":
			if people_nodes.has(a[0]):
				(people_nodes[a[0]] as Player).show_shot(a[1], a[2])
		"fshot":
			if foes.has(a[0]):
				var f: Foe = foes[a[0]]
				var mz := f.global_position + Vector3(0, 1.4, 0) + Vector3(-sin(f.yaw), 0, -cos(f.yaw)) * 0.7
				fx.shot(mz, a[1], Color(1.0, 0.7, 0.35))
				Sfx.play3d("rifle", mz)
				if me and me.cam.global_position.distance_to(Geometry3D.get_closest_point_to_segment(me.cam.global_position, mz, a[1])) < 2.2:
					Sfx.play3d("crack", me.cam.global_position + Vector3(randf_range(-1, 1), 0.2, randf_range(-1, 1)))
		"tshot":
			if traps.has(a[0]) and traps[a[0]]["node"]:
				var tr: Dictionary = traps[a[0]]
				tr["aim"] = a[1]
				tr["aim_t"] = 1.0
				var mz := (tr["node"].get_node("Head/Muzzle") as Node3D).global_position
				fx.shot(mz, a[1], Color(1.0, 0.85, 0.4))
				Sfx.play3d("smg", mz, -4.0, 0.8)
		"zap":
			fx.zap(a[0])
			Sfx.play3d("zap", a[0])
		"blood": gore.blood(a[0], a[1], a[2], Gore.BLACK if a[3] else Gore.RED)
		"slow":
			if cars.has(a[0]):
				(cars[a[0]] as Car).slow(a[1])
				me.shake(0.7)
		"vshot":
			if cars.has(a[0]):
				(cars[a[0]] as Car).fired(a[1])
		"danger": fx.danger(a[0], a[1], a[2], a[3])
		"spit": fx.spit(a[0], a[1], a[2])
		"bottle": fx.bottle(a[0], a[1], a[2], a[3])
		"lit": fx.flare(a[0], GD.FLARE_TIME)
		"ping": hud.ping(a[0], a[1])
		"say": hud.say(a[0], a[1])
		"story": hud.story(a[0])
		"burn":
			fx.burn(a[0], GD.FIRE_TIME)
			Sfx.play3d("smash", a[0])
			if not host:
				fires[a[1]] = {"pos": a[0], "t": GD.FIRE_TIME}
		"boom":
			fx.boom(a[0])
			Sfx.play3d("explosion", a[0], 2.0)
			me.shake(clampf(2.4 - me.global_position.distance_to(a[0]) / 14.0, 0.0, 2.0))
		"intel": hud.open_intel()
		"log":
			hud.story(Story.LAST_LOG)
			Sfx.play2d("whisper")
		"win":
			st["won"] = true
			_end_film()
			var f := Finale.new()
			f.name = "Finale"
			f.start(self, a[0])
			add_child(f)
		"after":                             # the host chose to go on: out of the pictures, and out of the door
			st["won"] = false
			st["after"] = true
			_end_film()
			hud.close_panel()
			Sfx.music_play("battle")
			Sfx.music_intensity(0.0)
			me.global_position = Vector3((Net.players.keys().find(multiplayer.get_unique_id()) - 1.5) * 1.4, 0.1, 9.0)
			me.yaw = PI
			hud.message("THE MORNING AFTER. No fog. No masks.", "big")
			hud.message("Rebuild the valley: follow the yellow marker.", "good")
		"rebuilt":
			st["rebuilt"] = true
			_end_film()
			var f := Finale.new()
			f.name = "Finale"
			f.start(self, a[0], true)
			add_child(f)
		"morning":
			hud.message("MORNING. You survived night %d" % a[0], "good")
			Sfx.play2d("victory", -6.0)
			Profile.nights(a[0])
		"wake":
			me.global_position = Vector3(0, Bunker.F2 + 0.1, 3.0)
		"over":
			st["over"] = true
			Profile.nights(a[0])
			Sfx.play2d("defeat")
			hud.telling = []
			hud.game_over(a[0])


## Any pictures still playing (the ending, the rebuilt valley) stop, and you get your own eyes back.
func _end_film() -> void:
	var f := get_node_or_null("Finale")
	if f:
		f.finish()
		f.name = "FinaleOver"
		f.queue_free()


# ================================================================= the network
func _net_send(delta: float) -> void:
	if not Net.is_online():
		if _lists_dirty:
			_lists_dirty = false
			_show_lists()
		return
	_move_t -= delta
	_send_t -= delta
	if not host:
		_hello_t -= delta
		if not _got_state and _hello_t <= 0.0:
			_hello_t = 0.5
			_c_hello.rpc_id(1)
		if _busy and me:
			_c_move.rpc_id(1, me.to_net())
			_c_do.rpc_id(1, "busy", null)
			do("busy")
		_acts_t -= delta
		if _acts_t <= 0.0:
			_acts_t = 0.1
			_send_acts()
		if _move_t <= 0.0 and me:
			_move_t = maxf(_move_t + 0.05, 0.0)          # (set to 0.05 it went every 4th frame: 15 a second, not 20)
			_c_move.rpc_id(1, me.to_net())
			if me.riding != 0 and me.seat == 0:
				var c := PackedFloat32Array()
				(cars[me.riding] as Car).to_net(c)
				_c_drive.rpc_id(1, c)
		return
	if _move_t <= 0.0:
		_move_t = maxf(_move_t + 0.0667, 0.0)
		var a := PackedFloat32Array()
		for id: int in people_nodes:
			a.append(float(id))
			a.append_array((people_nodes[id] as Player).to_net())
		var f := PackedFloat32Array()
		for uid: int in foes:
			(foes[uid] as Foe).to_net(f)
		var c := PackedFloat32Array()
		for id: int in cars:
			(cars[id] as Car).to_net(c)
		for id: int in _ready_peers:
			_s_moves.rpc_id(id, a, f, c)
	if _send_t <= 0.0:
		_send_t = 0.16
		if not _ready_peers.is_empty():
			var d := _changes()
			for id: int in _ready_peers:
				_s_delta.rpc_id(id, d)
	if _lists_dirty:
		_lists_dirty = false
		_show_lists()
		for id: int in _ready_peers:
			_s_lists.rpc_id(id, _lists())


@rpc("any_peer", "call_remote", "reliable")
func _c_ready() -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	if not host:
		return
	if not _ready_peers.has(multiplayer.get_remote_sender_id()):
		_welcome(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _c_move(a: PackedFloat32Array) -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	var id := multiplayer.get_remote_sender_id()
	if host and people_nodes.has(id) and a.size() == Player.NET_SIZE:
		for v in a:
			if not is_finite(v):
				return
		Net.heard(id)
		(people_nodes[id] as Player).apply_net(a, 0)


@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _c_drive(a: PackedFloat32Array) -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	if not host or a.size() != 7:
		return
	for v in a:
		if not is_finite(v):
			return
	var id := int(a[0])
	if cars.has(id) and (cars[id] as Car).driver() == multiplayer.get_remote_sender_id():
		(cars[id] as Car).apply_net(Vector3(a[1], a[2], a[3]), a[4], a[5], a[6])


@rpc("authority", "call_remote", "unreliable_ordered")
func _s_moves(a: PackedFloat32Array, f: PackedFloat32Array, c: PackedFloat32Array) -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	Net.heard(1)
	for i in range(0, c.size() - 6, 7):
		var id := int(c[i])
		if cars.has(id) and not (cars[id] as Car).mine():
			(cars[id] as Car).apply_net(Vector3(c[i + 1], c[i + 2], c[i + 3]), c[i + 4], c[i + 5], c[i + 6])
	var n := Player.NET_SIZE + 1
	for i in range(0, a.size() - n + 1, n):
		var id := int(a[i])
		if people_nodes.has(id) and id != multiplayer.get_unique_id():
			(people_nodes[id] as Player).apply_net(a, i + 1)
	var seen := {}
	for i in range(0, f.size() - 8, 9):
		var uid := int(f[i])
		seen[uid] = true
		var p := Vector3(f[i + 2], f[i + 3], f[i + 4])
		if not foes.has(uid):
			_make_foe(uid, Foe.KINDS[clampi(int(f[i + 1]), 0, Foe.KINDS.size() - 1)], p, true)
		(foes[uid] as Foe).apply_net(p, f[i + 5], int(f[i + 6]), int(f[i + 7]), f[i + 8])
	for uid: int in foes.keys():
		if not seen.has(uid):
			remove_foe(foes[uid])


## Everything, once: when a friend arrives (and again if they say they never got it).
@rpc("authority", "call_remote", "reliable", 3)
func _s_state(s: Dictionary, v: Dictionary) -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	st = s
	for id: int in v:
		vit[id] = v[id]
	if not _got_state:
		Net.note("In the game: the host's world has arrived (day %d)." % int(st.get("day", 0)))
	_got_state = true


## After that, what changed, 6 times a second. Sent the quick way (nothing waits for a lost message to be sent again:
## on bad Wi-Fi that froze the clock for up to 3 seconds), so every change goes out three times, and everything else
## takes its turn a bit at a time: a friend who missed something is right again within a couple of seconds.
## {"s": {key: value}, "c": {car: {key: value}}, "v": {player: {key: value}}}
@rpc("authority", "call_remote", "unreliable_ordered", 3)
func _s_delta(d: Dictionary) -> void:
	if not is_inside_tree() or not _got_state:
		return
	var s: Dictionary = d.get("s", {})
	for k: String in s:
		st[k] = s[k]
	var c: Dictionary = d.get("c", {})
	for id: int in c:
		if not st["cars"].has(id):
			st["cars"][id] = {}
		(st["cars"][id] as Dictionary).merge(c[id], true)
	var v: Dictionary = d.get("v", {})
	for id: int in v:
		if people_nodes.has(id):
			if not vit.has(id):
				vit[id] = _new_vitals()
			(vit[id] as Dictionary).merge(v[id], true)


static func _same(x: Variant, y: Variant) -> bool:
	return typeof(x) == typeof(y) and x == y


static func _copy(x: Variant) -> Variant:
	return x.duplicate(true) if x is Dictionary or x is Array else x


const DELTA_BYTES := 1000          # a message stays in one packet (bigger ones get lost more often)
const DELTA_TURN := 320            # of which this much is for things taking their turn

## This round's message for the friends.
func _changes() -> Dictionary:
	var all: Array = []               # [part, id, key, value] for everything there is (people first: that's what you feel)
	for id: int in vit:
		for k: String in vit[id]:
			all.append(["v", id, k, vit[id][k]])
	for k: String in st:
		if k != "cars":
			all.append(["s", 0, k, st[k]])
	for id: int in st["cars"]:
		for k: String in st["cars"][id]:
			all.append(["c", id, k, st["cars"][id][k]])
	var first := _told.is_empty()     # (the first friend has just been sent everything: nothing to catch up on)
	var d := {}
	var room := DELTA_BYTES
	var sent := {}
	for e: Array in all:
		var path := "%s/%d/%s" % [e[0], e[1], e[2]]
		if not (_told.has(path) and _same(_told[path], e[3])):
			_told[path] = _copy(e[3])
			_resend[path] = 0 if first else 3
		if int(_resend.get(path, 0)) > 0 and (room > 0 or d.is_empty()):
			_resend[path] -= 1
			room -= _put(d, e)
			sent[path] = true
	var turn := mini(room, DELTA_TURN)
	for i in all.size():
		if turn <= 0:
			break
		_turn = (_turn + 1) % all.size()
		var e: Array = all[_turn]
		if not sent.has("%s/%d/%s" % [e[0], e[1], e[2]]):
			turn -= _put(d, e)
	return d


## Adds one value to the message; returns about how many bytes that was.
static func _put(d: Dictionary, e: Array) -> int:
	if e[0] == "s":
		if not d.has("s"):
			d["s"] = {}
		d["s"][e[2]] = e[3]
	else:
		if not d.has(e[0]):
			d[e[0]] = {}
		if not d[e[0]].has(e[1]):
			d[e[0]][e[1]] = {}
		d[e[0]][e[1]][e[2]] = e[3]
	return 16 + (e[2] as String).length() + (var_to_bytes(e[3]).size() if e[3] is Dictionary or e[3] is Array or e[3] is String else 12)


## Things that only make a noise or a flash: sent the quick way, and it doesn't matter if one goes missing.
@rpc("authority", "call_remote", "unreliable", 4)
func _fx(what: String, a: Array) -> void:
	if is_inside_tree():
		_ev(what, a)


## "I'm here and I've heard nothing yet", every half second until the first news arrives (a single "ready" that got
## lost on the way used to leave a friend looking at a frozen world for seconds).
@rpc("any_peer", "call_remote", "unreliable", 5)
func _c_hello() -> void:
	if not is_inside_tree() or not host:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _ready_peers.has(id) or _time - float(_welcomed.get(id, 0.0)) > 2.5:
		_welcome(id)


func _welcome(id: int) -> void:
	if not people_nodes.has(id):
		return
	var first := not _ready_peers.has(id)
	if first:
		Net.note("%s is in the game: the world has been sent to them." % Net.player_name(id))
	_ready_peers[id] = true
	_welcomed[id] = _time
	_s_lists.rpc_id(id, _lists())
	_s_state.rpc_id(id, st, vit)
	if not first:
		return
	tell("msg", ["DAY %d" % st["day"] if not is_night() else "NIGHT %d" % st["day"], "big"], id)
	if st["over"]:                       # they've arrived after the end
		tell("over", [st["day"] - 1], id)
	elif st["won"]:
		tell("win", [_win_stats], id)
	elif int(st["day"]) == 1 and not Net.cfg["load"]:
		tell("story", [Story.NOTICE], id)


func _lists() -> Dictionary:
	var t: Array = []
	for id: int in traps:
		var tr: Dictionary = traps[id]
		t.append([id, tr["kind"], tr["pos"], tr["yaw"], tr["on"], tr["ammo"]])
	var b: Array = []
	for id: int in bags:
		b.append([id, bags[id]["pos"], bags[id]["has"]])
	return {"traps": t, "bags": b, "empty": empty.keys()}


@rpc("authority", "call_remote", "reliable")
func _s_lists(d: Dictionary) -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	var have := {}
	for e: Array in d["traps"]:
		have[e[0]] = true
		if not traps.has(e[0]):
			traps[e[0]] = {"id": e[0], "kind": e[1], "pos": e[2], "yaw": e[3], "node": null, "hp": 1.0}
		traps[e[0]]["on"] = e[4]
		traps[e[0]]["ammo"] = e[5]
	for id: int in traps.keys():
		if not have.has(id):
			if traps[id]["node"]:
				traps[id]["node"].queue_free()
			traps.erase(id)
	have.clear()
	for e: Array in d["bags"]:
		have[e[0]] = true
		if not bags.has(e[0]):
			bags[e[0]] = {"id": e[0], "pos": e[1], "node": null}
		bags[e[0]]["has"] = e[2]
	for id: int in bags.keys():
		if not have.has(id):
			if bags[id]["node"]:
				bags[id]["node"].queue_free()
			bags.erase(id)
	empty.clear()
	for i: int in d["empty"]:
		empty[i] = true
	_show_lists()


## Make models for traps and bags that haven't got one yet.
func _show_lists() -> void:
	for id: int in traps:
		var tr: Dictionary = traps[id]
		if tr["node"] == null:
			var n := Props.make_trap(tr["kind"])
			n.position = tr["pos"]
			n.rotation.y = tr["yaw"]
			add_child(n)
			tr["node"] = n
	for id: int in bags:
		if bags[id]["node"] == null:
			var n := Props.bag()
			n.position = bags[id]["pos"]
			add_child(n)
			bags[id]["node"] = n


# ================================================================= saving (the host, every morning)
func _save() -> void:
	var packs := {}
	for id: int in vit:
		packs[_pids.get(id, Net.player_name(id))] = vit[id].duplicate(true)
	for who: String in _gone:                # somebody who dropped out still has their things next time
		if not packs.has(who):
			packs[who] = _gone[who].duplicate(true)
	var t: Array = []
	for id: int in traps:
		t.append([traps[id]["kind"], traps[id]["pos"], traps[id]["yaw"], traps[id]["hp"], traps[id]["ammo"]])
	Profile.write_save({"v": 1, "st": st.duplicate(true), "packs": packs, "empty": empty.keys(), "traps": t, "seed": Net.cfg["seed"], "difficulty": Net.cfg["difficulty"]})
	tell("msg", ["Game saved", ""])


func _load_save() -> void:
	var d := Profile.read_save()
	if d.get("v", 0) != 1:
		return
	for k: String in st:
		if d["st"].has(k) and typeof(d["st"][k]) == typeof(st[k]):
			st[k] = d["st"][k]
	st["over"] = false
	st["raid"] = 0
	st["fog"] = 0.0
	st["door_t"] = 0.0
	st["won"] = st["won"] and not st["after"]         # (won, and left at the end screen: it goes on from the next morning)
	st["boss"] = -1.0
	for c: int in st["cars"]:
		(st["cars"][c]["seats"] as Array).fill(0)
	_loaded_packs = d["packs"]
	for i: int in d["empty"]:
		empty[i] = true
	for e: Array in d["traps"]:
		add_trap(e[0], e[1], e[2], e[3], e[4])
	for id: int in traps:
		traps[id]["on"] = 0.0


func _merge_vitals(v: Dictionary, from: Dictionary) -> void:
	for k: String in v:
		if from.has(k) and typeof(from[k]) == typeof(v[k]) and k != "pack":
			v[k] = from[k]
	for k: String in v["pack"]:
		v["pack"][k] = int(from.get("pack", {}).get(k, 0))
	v["dead"] = false
	v["hp"] = maxf(v["hp"], 40.0)


# ================================================================= tests
func _probe(delta: float) -> void:
	_probe_t -= delta
	if _probe_t > 0.0:
		return
	_probe_t = 4.0
	var kinds := {}
	for uid: int in foes:
		var k := "%s:%d" % [foes[uid].kind, foes[uid].mode]
		kinds[k] = int(kinds.get(k, 0)) + 1
	print("GAME peer=%d day=%d hour=%.1f door=%s/%d fog=%.2f food=%d water=%d people=%d foes=%s hp=%d fps=%d" % [multiplayer.get_unique_id(), st["day"], st["hour"],
		str(st["door_open"]), st["door_hp"], st["fog"], st["food"], st["water"], people_nodes.size(), str(kinds), my()["hp"], Engine.get_frames_per_second()])
