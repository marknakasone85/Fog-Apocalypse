extends "res://scripts/game/foe.gd"
## A monster. By day it leaves you alone unless you shoot at it or run at it. At night it hunts.

enum { CALM, WARN, HUNT, FLEE, LURED, STUN, MELT, FEED }      # (new ones at the END: the number is what's sent)
const Model := preload("res://scripts/game/monster_model.gd")
const MOODS := ["calm", "warn", "angry", "scared", "warn", "scared", "scared", "angry"]

var d: Dictionary
var fear := 0.0
var angry_t := 0.0              # by day: how much longer it stays angry
var warn_t := 0.0
var voice_t := 6.0               # until it makes a noise again
var heard := 0.0                 # a loud shot close by: it doesn't calm down for a moment
var rest := 0.0
var home := Vector3.ZERO
var goal := Vector3.ZERO
var role := 0                   # at the bunker: 0 = the door, 1 and 2 = the windows
var hit_t := 0.0
var swing := 0.0
var flee_t := 0.0
var stun_t := 0.0
var melt := 0.0
var end := 0                    # how it died: 0 melted away (plasma), 16 dropped where it stood, 32 torn to pieces
var _body_made := false
var leaving := false            # morning: off into the fog for good
var cave := false               # lives in the cave: hunts whoever comes in, day or night
var _seen_mode := -1
var _growl_t := 0.0
var _hit_landed := true
var _hit_what: Variant = null
var lit_t := 0.0                # a pale one: light was on it this recently, so it doesn't move
var pose_t := 0.0               # a howler: still howling for this long
var howl_t := 3.0               # ... and until it may howl again
var spit_t := 1.5               # a spitter: until it spits again
var _spit_at := Vector3.ZERO
var _met := false
var feed_on: Node3D             # it has killed somebody: who it's standing over
var feed_t := 0.0               # ... and for how much longer
var feed_dir := Vector3.BACK    # ... and on which side of them
var feed_s := 0.0               # how long it's been at it (everybody counts this for themselves)


func _init() -> void:
	set_physics_process(false)


func start(g: Node, id: int, k: String, at: Vector3, is_puppet: bool) -> void:
	d = GD.MONSTERS[k]
	radius = d["radius"]
	height = d["height"]
	max_hp = d["hp"]
	hp = max_hp
	setup(g, id, k, at, is_puppet)
	home = at
	goal = at
	role = randi() % 4 if k != "brute" else 0
	howl_t = randf_range(1.5, 4.0)
	if role == 3:
		role = 0
	yaw = randf() * TAU
	model = Model.build(k)
	add_child(model)
	_growl_t = randf_range(2.0, 14.0)


# ---------------------------------------------------------------- thinking (host)
func think(delta: float) -> void:
	t += delta
	hit_t -= delta
	fear = maxf(0.0, fear - delta * 3.0)
	if swing > 0.0:
		swing += delta / 0.55
		if swing >= 0.45 and not _hit_landed:
			_hit_landed = true
			_land_hit()
		if swing >= 1.0:
			swing = 0.0
	flags = (1 if swing > 0.0 else 0) | (2 if lit_t > 0.0 or pose_t > 0.0 else 0) | (8 if mode == STUN else 0) | end
	voice_t -= delta
	if voice_t <= 0.0:
		_voice()
	if kind == "shade" and mode in [CALM, WARN, HUNT, LURED]:          # light on it: it doesn't move a muscle
		lit_t -= delta
		if game.lit(global_position + Vector3(0, height * 0.6, 0)):
			if lit_t <= 0.0 and game.nearest_person(global_position, 30.0):
				game.sound("hiss", eye_pos(), -4.0, 0.55)
				_meet()
			lit_t = 0.4
		if lit_t > 0.0:
			step(Vector3.ZERO, delta)
			return
	match mode:
		CALM: _calm(delta)
		WARN: _warn(delta)
		HUNT: _hunt(delta)
		FLEE: _flee(delta)
		LURED: _lured(delta)
		FEED: _feed(delta)
		STUN:
			step(Vector3.ZERO, delta)
			stun_t -= delta
			if stun_t <= 0.0:
				run_away(global_position + Vector3(sin(yaw), 0, cos(yaw)), 11.0)
		MELT:
			step(Vector3.ZERO, delta)
			melt += delta / 1.5
			if melt >= 1.0:
				game.remove_foe(self)


func _calm(delta: float) -> void:
	if game.is_night() and not cave:
		mode = HUNT
		return
	if leaving:
		_flee(delta)
		return
	if cave and game.cave_prey(global_position, 24.0):
		provoke(global_position)
		angry_t = 60.0
		return
	var scary: Node3D = _runner()
	if scary:
		mode = WARN
		warn_t = 0.0
		game.sound("growl", eye_pos(), 4.0, _pitch())
		return
	if game.lure_for(self):
		mode = LURED
		return
	rest -= delta
	if rest > 0.0:
		step(Vector3.ZERO, delta)
		var p: Node3D = game.nearest_person(global_position, 16.0)      # it just watches you
		if p:
			face(p.global_position - global_position, delta, 2.5)
		return
	if walk_to(goal, d["walk"], delta) < 1.5:
		rest = randf_range(2.0, 9.0)
		goal = game.wander_point(home, 24.0)


## Somebody running at me?
func _runner() -> Node3D:
	for p: Node3D in game.people():
		var to: Vector3 = global_position - p.global_position
		to.y = 0.0
		var dist := to.length()
		if dist > GD.RUN_NOTICE or p.inside() or p.riding != 0:
			continue
		var v: Vector3 = p.moving
		v.y = 0.0
		if v.length() > GD.WALK + 1.0 and (dist < 3.0 or v.normalized().dot(to / maxf(dist, 0.01)) > 0.55):
			return p
	return null


func _warn(delta: float) -> void:
	if game.is_night():
		mode = HUNT
		return
	step(Vector3.ZERO, delta)
	var p: Node3D = game.nearest_person(global_position, 30.0)
	if p:
		face(p.global_position - global_position, delta)
	var running := _runner() != null
	heard -= delta
	if running:
		warn_t += delta
	elif heard <= 0.0:
		warn_t -= delta * 0.6
	if warn_t > GD.WARN_TIME or (p and running and global_position.distance_to(p.global_position) < 3.5):
		provoke(p.global_position if p else global_position)
	elif warn_t < -1.5:
		mode = CALM


## What it says, when there's somebody near enough to hear it.
func _voice() -> void:
	voice_t = randf_range(3.0, 6.0)
	if not mode in [CALM, HUNT] or not game.nearest_person(global_position, 46.0):
		return
	if kind == "shade":          # no voice: only something like breathing, when it's close
		voice_t = randf_range(6.0, 12.0)
		if mode == HUNT and game.nearest_person(global_position, 14.0):
			game.sound("whisper", eye_pos(), 0.0, 0.7)
		return
	if mode == CALM:
		# listening for you, or crying
		voice_t = randf_range(11.0, 26.0)
		game.sound("wail" if randf() < 0.3 and kind != "brute" else "chitter", eye_pos(), -3.0, _pitch())
	else:
		voice_t = randf_range(7.0, 16.0)
		game.sound("roar" if kind == "brute" else ("shriek" if randf() < 0.6 else "snarl"), eye_pos(), -2.0, _pitch() if kind != "brute" else randf_range(0.9, 1.05))


## Now it's angry: shot at, or run at.
func provoke(_from: Vector3) -> void:
	if mode in [MELT, STUN]:
		return
	angry_t = 28.0
	leaving = false
	if mode != HUNT and mode != FLEE:
		mode = HUNT
		voice_t = randf_range(5.0, 10.0)
		if kind != "shade":
			game.sound("roar" if kind == "brute" else "shriek", eye_pos(), 2.0, _pitch() if kind != "brute" else 1.0)


func _hunt(delta: float) -> void:
	var night: bool = game.is_night() and not cave
	if not night:
		angry_t -= delta
		if angry_t <= 0.0:
			mode = CALM
			goal = game.wander_point(home, 20.0)
			rest = 2.0
			return
	if game.lure_for(self):
		mode = LURED
		return
	var prey: Node3D = game.prey_for(self)
	if prey == null:
		walk_to(goal, d["walk"], delta)
		if global_position.distance_to(goal) < 2.0:
			goal = game.wander_point(Vector3.ZERO, 30.0)
		return
	var at: Vector3 = prey.global_position
	var shut: bool = not game.way_in()
	if prey.inside() and not inside() and shut:
		_siege(prey, delta)
		return
	if inside() and not prey.inside() and shut:        # shut in with nobody: break out
		_bash_door(Vector3(0, 0, 3.3), delta)
		return
	var flat := Vector2(at.x - global_position.x, at.z - global_position.z).length()
	var gap := absf(at.y - global_position.y)
	var body: float = prey.girth() if prey.has_method("girth") else 0.0        # (they're sitting in something)
	if flat < 30.0 and not prey.has_method("think"):
		_meet()
	if kind == "howler" and _howler(prey, at, flat, delta):
		return
	if kind == "spitter" and _spitter(prey, at, flat, delta):
		return
	if flat < float(d["reach"]) * 0.85 + body and gap < 2.4:
		step(Vector3.ZERO, delta)
		face(at - global_position, delta, 10.0)
		_swing_at(prey)
	else:
		walk_to(at, d["run"] * (0.35 if swing > 0.0 else 1.0), delta)


func _meet() -> void:
	if not _met:
		_met = true
		game.meet(kind)


## The howler: stops, throws its head back and calls the others; then keeps out of reach until it can call again.
func _howler(prey: Node3D, at: Vector3, flat: float, delta: float) -> bool:
	howl_t -= delta
	if pose_t > 0.0:
		pose_t -= delta
		step(Vector3.ZERO, delta)
		face(at - global_position, delta)
		if pose_t <= 0.0:
			game.howled(self)
		return true
	if prey.has_method("think"):          # (after a raider: just bite it)
		return false
	if howl_t <= 0.0 and flat < 45.0:
		howl_t = GD.HOWL_EVERY * randf_range(0.85, 1.2)
		pose_t = 2.6
		game.sound("howl", eye_pos(), 6.0, 1.25)
		return true
	if flat < 8.0 and flat > float(d["reach"]) + 0.6:          # too close for its liking: back off
		var away := global_position - at
		away.y = 0.0
		walk_to(global_position + away.normalized() * 8.0, d["run"], delta)
		return true
	if flat < 16.0 and flat >= 8.0:
		step(Vector3.ZERO, delta)
		face(at - global_position, delta)
		return true
	return false


## The spitter: stands where it can see you and spits acid at where you're going to be.
func _spitter(prey: Node3D, at: Vector3, flat: float, delta: float) -> bool:
	spit_t -= delta
	if swing > 0.0 and typeof(_hit_what) == TYPE_STRING and _hit_what == "spit":
		step(Vector3.ZERO, delta)
		face(at - global_position, delta, 9.0)
		return true
	if flat < float(GD.SPIT["near"]) or flat > float(GD.SPIT["far"]) or not game.clear_line(eye_pos(), at + Vector3(0, 1.2, 0)):
		return false
	step(Vector3.ZERO, delta)
	face(at - global_position, delta, 9.0)
	if spit_t <= 0.0 and swing <= 0.0:
		spit_t = float(GD.SPIT["every"]) * randf_range(0.85, 1.2)
		var lead: Vector3 = prey.get("moving") if prey.get("moving") != null else Vector3.ZERO
		_spit_at = at + Vector3(lead.x, 0, lead.z) * 0.45
		hit_t = d["every"]
		swing = 0.01
		_hit_landed = false
		_hit_what = "spit"
		game.sound("hiss", eye_pos(), 3.0, 0.7)
	return true


## Everybody's inside and the door is shut: go for the door, or claw at a window.
func _siege(prey: Node3D, delta: float) -> void:
	if role == 0:
		_bash_door(Vector3(fmod(uid * 0.77, 2.2) - 1.1, 0, 5.35 + 0.3 * (uid % 3)), delta)
		return
	var win: Vector3 = [Vector3(-3.0, 0, 5.2), Vector3(6.2, 0, 1.1)][role - 1]
	var spot := win + Vector3(fmod(uid * 0.61, 1.2) - 0.6, 0, 0) if role == 1 else win + Vector3(0, 0, fmod(uid * 0.61, 1.2) - 0.6)
	if global_position.distance_to(spot) > 0.9:
		walk_to(spot, d["run"] * 0.8, delta)
		return
	step(Vector3.ZERO, delta)
	face((Vector3(-3.0, 0, 3.0) if role == 1 else Vector3(3.5, 0, 1.1)) - global_position, delta)
	# reach in through an open window
	if not game.st["shut"][role - 1]:
		for p: Node3D in game.people():
			var wp := Vector3(-3.0, p.global_position.y, 4.0) if role == 1 else Vector3(5.0, p.global_position.y, 1.1)
			if p.inside() and p.global_position.y < 2.0 and p.global_position.distance_to(wp) < 1.25:
				_swing_at(p)
				return
	if hit_t < -4.0 and prey:
		_swing_at("wall")


func _bash_door(spot: Vector3, delta: float) -> void:
	if global_position.distance_to(spot) > 0.9 and absf(global_position.z - 4.25) > 1.35:
		walk_to(spot, d["run"], delta)
	else:
		step(Vector3.ZERO, delta)
		face(Vector3(0, 0, 4.25) - global_position, delta)
		_swing_at("door")


func _swing_at(what: Variant) -> void:
	if hit_t > 0.0 or swing > 0.0:
		return
	hit_t = d["every"]
	swing = 0.01
	_hit_landed = false
	_hit_what = what
	game.sound("swipe", eye_pos(), 0.0, _pitch())
	if randf() < 0.4:
		game.sound("snarl", eye_pos(), -2.0, _pitch())


func _land_hit() -> void:
	if typeof(_hit_what) == TYPE_STRING:
		if _hit_what == "door":
			game.hurt_door(d["door"], kind == "brute")
			if kind != "brute" and randf() < 0.5:
				game.sound("claw", Bunker.DOOR_POS, 0.0, _pitch())
		elif _hit_what == "spit":
			game.danger(_spit_at, GD.SPIT["wide"], GD.SPIT["time"], GD.SPIT["dmg"], "acid", "a Spitter", global_position, uid)
			game.tell("spit", [eye_pos(), _spit_at, GD.SPIT["time"]])
			game.sound("squelch", eye_pos(), 0.0, 1.4)
		elif _hit_what == "lure":
			game.hurt_lure_near(global_position, 9.0 if kind != "brute" else 30.0)
		else:
			game.sound("claw" if kind != "brute" and randf() < 0.6 else "bang", eye_pos(), -5.0, 1.3 if kind == "brute" else _pitch())
		return
	if not is_instance_valid(_hit_what):
		return
	var p: Node3D = _hit_what
	if global_position.distance_to(p.global_position) < float(d["reach"]) + 0.5 + (p.girth() if p.has_method("girth") else 0.0) and (mode == HUNT):
		game.hurt_person(p, d["hit"], global_position, "a " + str(d["name"]), 2 if kind == "brute" or randf() < 0.4 else 1, uid)


## It has just killed somebody, or was right beside the one that did: it stays on the body for a while, which gives
## their friends a clear shot. False if it's in no state to.
func feed(who: Node3D, time: float) -> bool:
	if not mode in [CALM, WARN, HUNT, LURED]:
		return false
	mode = FEED
	feed_on = who
	feed_t = time
	swing = 0.0
	feed_dir = global_position - who.global_position
	feed_dir.y = 0.0
	feed_dir = feed_dir.normalized() if feed_dir.length() > 0.1 else Vector3(sin(yaw), 0, cos(yaw))
	return true


func _feed(delta: float) -> void:
	feed_t -= delta
	if feed_t <= 0.0 or not is_instance_valid(feed_on) or not game.vit.has(feed_on.id) or not game.vit[feed_on.id]["dead"]:
		mode = HUNT                          # done with them (or they're up again): who's next?
		angry_t = maxf(angry_t, 14.0)
		feed_on = null
		return
	var body: Vector3 = feed_on.global_position
	var to := body + feed_dir * float(GD.FEED_AT[GD.FRAME[kind]]) - global_position
	to.y = 0.0
	step(to.normalized() * minf(d["run"], to.length() * 6.0) if to.length() > 0.12 else Vector3.ZERO, delta)
	face(body - global_position, delta, 10.0)


func _flee(delta: float) -> void:
	flee_t -= delta
	walk_to(goal, d["run"] * (1.15 if not leaving else 0.6), delta)
	if leaving:
		if global_position.distance_to(goal) < 4.0 or flee_t < -40.0 or game.nearest_person(global_position, 42.0) == null:
			game.remove_foe(self)
		return
	if flee_t <= 0.0 or global_position.distance_to(goal) < 3.0:
		mode = HUNT if game.is_night() else CALM


## Scared: off into the fog, away from `from`, for `time` seconds.
func run_away(from: Vector3, time: float) -> void:
	if mode == MELT:
		return
	if mode != FLEE:
		game.sound("yelp", eye_pos(), 0.0, _pitch())
	mode = FLEE
	flee_t = time
	fear = 0.0
	var away := global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	goal = game.wander_point(global_position + away * 42.0, 8.0)


func stun(time: float) -> void:
	if mode != MELT:
		mode = STUN
		stun_t = time


## Morning: the extra ones go home.
func go_home() -> void:
	leaving = true
	mode = CALM
	var away := global_position.normalized() if global_position.length() > 1.0 else Vector3.RIGHT
	goal = game.wander_point(away * 105.0, 12.0)
	flee_t = 0.0


func _lured(delta: float) -> void:
	var l: Variant = game.lure_for(self)
	if l == null:
		mode = HUNT if game.is_night() or angry_t > 0.0 else CALM
		return
	var at: Vector3 = l["pos"]
	if global_position.distance_to(at) > 1.9 + fmod(uid * 0.37, 1.0):
		walk_to(at, d["run"], delta)
	else:
		step(Vector3.ZERO, delta)
		face(at - global_position, delta)
		_swing_at("lure")


func take_hit(dmg: float, scare: float, from: Vector3, by: int, rip := 0) -> void:
	if mode == MELT:
		return
	hp -= dmg
	fear += scare
	if dmg > 10.0:
		var dir := (global_position - from).normalized()
		game.tell("blood", [global_position + Vector3(0, height * 0.6, 0), dir, clampf(dmg / 60.0, 0.15, 1.2), true])
	if hp <= 0.0:
		mode = MELT
		melt = 0.0
		collision_layer = 0
		# rip 3 = plasma: nothing left. A big gun, a blast or a bumper tears it apart. Anything else drops it.
		end = 0 if rip == 3 else (32 if rip == 2 or hp < -maxf(30.0, max_hp * 0.2) else 16)
		flags |= end
		game.tell("blood", [global_position + Vector3(0, height * 0.5, 0), Vector3.UP, 2.6, true])
		game.monster_down(self, by)
		if has_node("Hit"):
			(get_node("Hit") as Area3D).collision_layer = 0
		game.sound("melt", global_position + Vector3.UP, 0.0, _pitch())
		game.sound("deathcry", eye_pos(), 0.0, _pitch())
		return
	if fear >= float(d["brave"]):
		run_away(from, 10.0)
	elif mode != STUN:
		provoke(from)
		if game.hush:                # a silenced shot or a knife: the others didn't notice
			return
		for o: Node3D in game.foes_near(global_position, 11.0):      # and its friends don't like it either
			if o.has_method("provoke") and o != self and o.mode in [CALM, WARN]:
				o.provoke(from)


func is_down() -> bool:
	return mode == MELT


func _pitch() -> float:
	return {"stalker": 1.0, "crawler": 1.45, "brute": 0.62, "shade": 0.8, "howler": 1.2, "spitter": 0.8}[kind] * (0.94 + fmod(uid * 0.037, 0.12))


## The pale ones are cold: thermal doesn't see them.
func set_hot(on: bool) -> void:
	super(on and kind != "shade")


# ---------------------------------------------------------------- showing it (everybody)
func show_me(delta: float) -> void:
	if puppet:
		t += delta
		glide(delta)
		if flags & 1:
			swing = fmod(swing + delta / 0.55, 1.0)
		else:
			swing = 0.0
		if mode == MELT:
			melt = minf(1.0, melt + delta / 1.5)
	feed_s = feed_s + delta if mode == FEED else 0.0
	var scene: Node = game.death_of(uid)          # it's the one in somebody's death scene: that keeps the time
	var kill := -1.0
	if scene != null and mode != MELT:
		kill = scene.t
	elif mode == FEED:
		kill = feed_s
	if mode != _seen_mode:
		_seen_mode = mode
	model.rotation.y = yaw
	if mode == MELT:
		if flags & 48 and Settings.gore:
			if not _body_made:                   # a body, or what's left of one, where it fell (gore.gd keeps it)
				_body_made = true
				model.visible = false
				game.gore.beast(kind, global_position, yaw, 2 if flags & 32 else 1)
		else:
			Model.set_melt(model, melt)
	Model.animate(model, {"speed": speed_now, "mood": MOODS[mode], "attack": swing, "stun": flags & 8 != 0, "melt": melt, "pose": flags & 2 != 0,
		"kill": kill, "lead": scene != null and not scene.tame}, delta)
	_growl_t -= delta
	if _growl_t <= 0.0 and mode != MELT and kind != "shade":
		_growl_t = randf_range(5.0, 18.0) if mode == CALM else randf_range(2.5, 7.0)
		Sfx.play3d("growl" if mode != HUNT or randf() < 0.6 else "snarl", eye_pos(), -7.0 if mode == CALM else -1.0, _pitch())
