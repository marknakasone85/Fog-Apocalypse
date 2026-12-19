extends "res://scripts/game/foe.gd"
## A raider: somebody else trying to stay alive, by taking your things. They come for the food and water upstairs.

enum { COME, FIGHT, STEAL, RUN, DOWN }
const People := preload("res://scripts/game/people.gd")

var exit := Vector3.ZERO
var loot := {"food": 0, "water": 0, "scrap": 0}
var aim_pitch := 0.0
var target: Node3D
var moving := Vector3.ZERO      # (the monsters ask this about everybody)
var camo := "black"
var _look_t := 0.0
var _burst := 0
var _shot_t := 1.5
var _kick_t := 0.0
var _take_t := 0.0
var _down_t := 0.0
var _lost_t := 0.0
var _strafe := 1.0
var _shoot_show := 0.0
var torn := 0                   # 1 torn open, 2 ripped apart
var _shown_torn := 0


func _init() -> void:
	set_physics_process(false)


func start(g: Node, id: int, at: Vector3, is_puppet: bool) -> void:
	radius = GD.RAIDER["radius"]
	height = GD.RAIDER["height"]
	max_hp = GD.RAIDER["hp"]
	hp = max_hp
	setup(g, id, "raider", at, is_puppet)
	exit = at
	camo = ["black", "goat", "jungle"][id % 3]
	model = People.build(["assault", "scout", "engineer"][id % 3], -1, camo)
	add_child(model)
	_strafe = 1.0 if id % 2 == 0 else -1.0


func carrying() -> bool:
	return loot["food"] + loot["water"] + loot["scrap"] > 0


func think(delta: float) -> void:
	t += delta
	_shoot_show -= delta
	flags = (2 if _shoot_show > 0.0 else 0) | (4 if carrying() else 0) | (16 if torn == 1 else 0) | (32 if torn == 2 else 0)
	moving = velocity
	if mode == DOWN:
		step(Vector3.ZERO, delta)
		_down_t += delta
		if _down_t > 60.0:
			game.remove_foe(self)
		return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.35
		target = _see()
	if target and not is_instance_valid(target):
		target = null
	_lost_t = 0.0 if target else _lost_t + delta
	if mode == RUN:
		if walk_to(exit, GD.RAIDER["run"], delta) < 5.0 or (global_position.length() > 62.0 and target == null):
			game.raider_left(self)
		return
	if target:
		_fight(delta)
		return
	var door_shut: bool = not game.way_in()
	if door_shut and not inside():
		var spot := Vector3(fmod(uid * 0.9, 1.8) - 0.9, 0, 5.3)
		if global_position.distance_to(spot) > 0.9 and absf(global_position.z - 4.25) > 1.4:
			walk_to(spot, GD.RAIDER["walk"] if global_position.length() > 30.0 else GD.RAIDER["run"], delta)
		else:
			step(Vector3.ZERO, delta)
			face(Vector3(0, 0, 4.25) - global_position, delta)
			_kick_t -= delta
			if _kick_t <= 0.0:
				_kick_t = 1.0
				game.hurt_door(GD.RAIDER["door"] * (1.0 if game.nearest_person(Vector3.ZERO, 80.0) else 0.4), false)       # (quietly, if nobody's home)
	elif door_shut:
		step(Vector3.ZERO, delta)
		_kick_t -= delta
		if _kick_t <= 0.0:
			_kick_t = 1.0
			if global_position.y < 1.5 and global_position.z > 2.4:
				game.hurt_door(GD.RAIDER["door"] * (1.0 if game.nearest_person(Vector3.ZERO, 80.0) else 0.4), false)       # (quietly, if nobody's home)
		if global_position.z < 2.6 or global_position.y > 1.0:
			walk_to(Vector3(0, 0, 3.2), GD.RAIDER["walk"], delta)
	else:
		mode = STEAL
		if walk_to(Bunker.PANTRY, GD.RAIDER["run"], delta) < 1.5:
			_take_t += delta
			if _take_t > 1.6:
				game.raider_takes(self)
				mode = RUN


## The nearest person I can see through the fog.
func _see() -> Node3D:
	var best: Node3D = null
	var near: float = GD.RAIDER_GUN["range"]
	for p: Node3D in game.people():
		var at: Vector3 = p.global_position + Vector3(0, 1.4, 0)
		var dist := eye_pos().distance_to(at)
		if dist < near and game.clear_line(eye_pos(), at):
			near = dist
			best = p
	# and a monster that's after us, close by
	for f: Node3D in game.foes_near(global_position, 15.0):
		if f.kind in ["stalker", "crawler", "brute"] and f.mode == 2 and f.global_position.distance_to(global_position) < near * 0.7 and game.clear_line(eye_pos(), f.eye_pos()):
			near = f.global_position.distance_to(global_position)
			best = f
	return best


func _fight(delta: float) -> void:
	var at: Vector3 = target.global_position + Vector3(0, 1.3, 0)
	var to := at - eye_pos()
	var dist := to.length()
	aim_pitch = atan2(to.y, Vector2(to.x, to.z).length())
	# keep coming, but sideways a bit, and stop close in
	var fwd := Vector3(to.x, 0, to.z).normalized()
	var side := fwd.cross(Vector3.UP) * _strafe * sin(t * 0.9 + uid)
	var v := side * 1.6 + fwd * (1.2 if dist > 13.0 else (-0.8 if dist < 5.0 else 0.0))
	step(v, delta)
	face(fwd, delta, 9.0)
	_shot_t -= delta
	if _shot_t > 0.0:
		return
	if _burst <= 0:
		_burst = randi_range(2, 4)
		_shot_t = randf_range(1.1, 2.1)
		return
	_burst -= 1
	_shot_t = 0.15
	_shoot_show = 0.2
	var chance: float = 0.5 * game.diff["aim"] * clampf(1.15 - dist / 36.0, 0.12, 1.0)
	var beast: bool = target.kind != "raider" if "kind" in target else false
	if not beast and target.moving.length() > GD.WALK + 0.8:
		chance *= 0.55
	var hit := randf() < chance
	var end := at if hit else at + Vector3(randf_range(-1.2, 1.2), randf_range(-0.5, 1.0), randf_range(-1.2, 1.2)) + to.normalized() * 6.0
	game.foe_shot(self, end)
	if hit and beast:
		target.take_hit(GD.RAIDER_GUN["dmg"] * 2.0, 0.0, global_position, 0)
	elif hit:
		game.hurt_person(target, GD.RAIDER_GUN["dmg"], global_position, "a raider")


func take_hit(dmg: float, _scare: float, from: Vector3, by: int, rip := 0) -> void:
	if mode == DOWN:
		return
	hp -= dmg
	game.tell("blood", [global_position + Vector3(0, 1.25, 0), (global_position - from).normalized(), clampf(dmg / 35.0, 0.3, 1.8), false])
	if hp > 0.0:
		game.sound("hurt", eye_pos(), 0.0, 0.85 + fmod(uid * 0.13, 0.3))
		return
	mode = DOWN
	collision_layer = 0
	# claws, a blast or a shotgun up close: they come apart
	torn = rip if rip > 0 else (2 if hp < -75.0 else (1 if hp < -35.0 else 0))
	game.sound("scream" if torn > 0 else "hurt", eye_pos(), 2.0, 0.85 + fmod(uid * 0.13, 0.3))
	game.raider_down(self, by)


func is_down() -> bool:
	return mode == DOWN


func prey_gone() -> bool:
	return mode == DOWN


func show_me(delta: float) -> void:
	if puppet:
		t += delta
		glide(delta)
		moving = Vector3.ZERO
	if flags & 48 and _shown_torn == 0 and Settings.gore:
		_shown_torn = 2 if flags & 32 else 1
		game.gore.tear(global_position, yaw, _shown_torn, {"id": ["assault", "scout", "engineer"][uid % 3], "camo": camo, "team": -1}, "foe%d" % uid)
		model.visible = _shown_torn == 1
	model.rotation.y = yaw
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var v := velocity if not puppet else fwd * speed_now
	var mv := Vector2(v.dot(fwd.cross(Vector3.UP)), v.dot(fwd))
	People.animate(model, {"speed": speed_now, "move": mv, "aim_pitch": aim_pitch if mode != DOWN else 0.0, "sprint": mode == RUN,
		"firing": flags & 2 != 0, "dead": mode == DOWN, "weapon": "smg" if uid % 3 == 1 else "rifle"}, delta)
