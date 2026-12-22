extends "res://scripts/game/foe.gd"
## Somebody walks up to the bunker by day and knocks. A trader has a lantern and a big pack, and waits by the front
## window, so you can trade without opening the door. Somebody without a lantern... isn't a trader.

enum { COME, WAIT, LEAVE, DOWN }
const People := preload("res://scripts/game/people.gd")
const Props := preload("res://scripts/game/props.gd")
const SPOT := Vector3(-3.0, 0, 5.45)

var fake := false
var exit := Vector3.ZERO
var moving := Vector3.ZERO
var wait_t := 0.0
var _knock := 0.0
var _down_t := 0.0
var torn := 0
var _shown := 0
var _told := -99.0              # when we last said "don't shoot" (game time)


func _init() -> void:
	set_physics_process(false)


func start(g: Node, id: int, at: Vector3, is_puppet: bool) -> void:
	radius = 0.35
	height = 1.8
	max_hp = 120.0
	hp = max_hp
	setup(g, id, "trader", at, is_puppet)
	exit = at
	model = People.build("scout", -1, "desert")
	add_child(model)
	var b := Kit.MM.MB.new()
	b.dirt = 0.2
	b.raw(Color(0.3, 0.24, 0.14), 0.95)
	b.bbox(Vector3(0, 1.25, 0.3), Vector3(0.5, 0.75, 0.34), 0.07)
	b.raw(Color(0.2, 0.25, 0.17), 0.95)
	b.cyl(Vector3(-0.36, 1.72, 0.3), Vector3(0.36, 1.72, 0.3), 0.11, 10)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit("traderpack")
	mi.mesh.surface_set_material(0, Kit.material())
	model.add_child(mi)


func think(delta: float) -> void:
	t += delta
	flags = (64 if fake else 0) | (16 if torn == 1 else 0) | (32 if torn == 2 else 0)
	moving = velocity
	match mode:
		COME:
			if walk_to(SPOT, 2.0, delta) < 0.9:
				mode = WAIT
				_knock = 0.6
		WAIT:
			step(Vector3.ZERO, delta)
			face(Vector3(-3.0, 0, 3.0) - global_position, delta)
			wait_t += delta
			_knock -= delta
			if _knock <= 0.0 and wait_t < 60.0:
				_knock = 14.0
				for i in 3:
					game.sound("knock", Vector3(-1.2 + i * 0.05, 1.5, 4.5), 0.0, 1.0)
				if wait_t < 3.0:
					game.tell("msg", ["Somebody's knocking. Look before you trade: no lantern means it's a trap.", "warn"])
			if fake and (game.way_in() or wait_t > 45.0):
				game.trader_turns(self)
			elif wait_t > 75.0:
				mode = LEAVE
				game.tell("msg", ["The trader's leaving", ""])
		LEAVE:
			if walk_to(exit, 2.0, delta) < 5.0:
				game.remove_foe(self)
		DOWN:
			step(Vector3.ZERO, delta)
			_down_t += delta
			if _down_t > 60.0:
				game.remove_foe(self)


func take_hit(dmg: float, _scare: float, from: Vector3, by: int, rip := 0) -> void:
	if mode == DOWN:
		return
	if not fake:          # a real trader can't be hurt (the owner shoots anything that moves in the fog): it bounces off his plates
		if game._time - _told > 5.0:
			_told = game._time
			game.sound("bang", global_position + Vector3(0, 1.2, 0), -6.0, 1.8)
			game.tell("msg", ["DON'T SHOOT! That's a trader: the one with the lantern.", "warn"])
		return
	hp -= dmg
	game.tell("blood", [global_position + Vector3(0, 1.25, 0), (global_position - from).normalized(), clampf(dmg / 35.0, 0.3, 1.8), false])
	if fake and hp > 0.0:
		game.trader_turns(self)
		return
	if hp <= 0.0:
		mode = DOWN
		collision_layer = 0
		torn = rip if rip > 0 else (2 if hp < -75.0 else 0)
		game.sound("scream", eye_pos(), 2.0, 1.1)
		game.trader_killed(self, by)


func is_down() -> bool:
	return mode == DOWN


func show_me(delta: float) -> void:
	if puppet:
		t += delta
		glide(delta)
	var is_fake: bool = fake if not puppet else flags & 64 != 0
	if has_node("Lantern") and is_fake:
		get_node("Lantern").free()
	if not has_node("Lantern") and not is_fake and t > 0.1:
		var l := Props.lantern()
		add_child(l)
		l.name = "Lantern"
	if has_node("Lantern"):
		var l := get_node("Lantern") as Node3D
		l.position = Vector3(-0.42, 0.95, -0.25).rotated(Vector3.UP, yaw) + Vector3(0, 0.02 * sin(t * 3.0), 0)
		l.visible = mode != DOWN
	if flags & 48 and _shown == 0 and Settings.gore:
		_shown = 2 if flags & 32 else 1
		game.gore.tear(global_position, yaw, _shown, {"id": "scout", "camo": "desert", "team": -1}, "foe%d" % uid)
		model.visible = _shown == 1
	model.rotation.y = yaw
	var sp := speed_now if puppet else Vector2(velocity.x, velocity.z).length()
	People.animate(model, {"speed": sp, "move": Vector2(0, 1), "aim_pitch": -0.5, "dead": mode == DOWN, "weapon": "rifle"}, delta)
	# a real trader keeps their hands free
	var sk: Skeleton3D = model.get_node("Skeleton")
	for w: String in ["W_rifle", "W_smg", "S_smg"]:
		var bi := sk.find_bone(w)
		if bi >= 0 and not is_fake:
			sk.set_bone_pose_scale(bi, Vector3.ONE * 0.0001)
