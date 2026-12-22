extends CharacterBody3D
## Anything that walks about and isn't a player: shared by monsters and raiders. The host thinks for them
## (think()); everybody else only shows where they are (puppets, moved by apply_net()).

const GD := preload("res://scripts/data/game_data.gd")
const Kit := preload("res://scripts/game/kit.gd")
const Bunker := preload("res://scripts/game/bunker.gd")
const KINDS := ["stalker", "crawler", "brute", "raider", "egg", "mother", "trader", "shade", "howler", "spitter"]      # (new ones at the END: the index is what's sent)

var game: Node                  # game.gd
var uid := 0
var kind := ""
var hp := 100.0
var max_hp := 100.0
var mode := 0                   # monsters and raiders each have their own list
var flags := 0                  # 1 = hitting, 2 = shooting, 4 = carrying loot, 8 = stunned, 16 = torn open, 32 = ripped apart, 64 = not really a trader
var puppet := false
var model: Node3D
var yaw := 0.0
var speed_now := 0.0
var radius := 0.4
var height := 1.8
var hot := false
var t := 0.0

var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _path := PackedVector3Array()
var _path_i := 0
var _path_t := 0.0
var _path_to := Vector3.INF
var _stuck_t := 0.0
var _stuck_at := Vector3.ZERO
var _dodge_t := 0.0
var _dodge := 1.0


func setup(g: Node, id: int, k: String, at: Vector3, is_puppet: bool) -> void:
	game = g
	uid = id
	kind = k
	puppet = is_puppet
	name = "Foe%d" % id
	collision_layer = 4
	collision_mask = 0 if is_puppet else 1          # (not vehicles: they climb over them, so a parked car is no wall)
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.4
	position = at
	_net_pos = at
	_stuck_at = at
	t = randf() * 5.0
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	# they stoop to get through doors (2.3 m high, 1.7 m wide)
	sh.radius = minf(radius, 0.6)
	sh.height = maxf(minf(height, 2.1), sh.radius * 2.0 + 0.01)
	cs.shape = sh
	cs.position.y = sh.height * 0.5
	add_child(cs)
	if height > 2.1 or radius > 0.6:
		# the part that only bullets can hit: their real size
		var a := Area3D.new()
		a.name = "Hit"
		a.collision_layer = 4
		a.collision_mask = 0
		a.monitoring = false
		var big := CollisionShape3D.new()
		var bs := CapsuleShape3D.new()
		bs.radius = radius
		bs.height = height
		big.shape = bs
		big.position.y = height * 0.5
		a.add_child(big)
		add_child(a)


func eye_pos() -> Vector3:
	return global_position + Vector3(0, height * 0.85, 0)


func inside() -> bool:
	return Bunker.inside(global_position)


# ---------------------------------------------------------------- walking (host)
## Walk towards `to` round the walls. Returns the distance still to go (straight line).
func walk_to(to: Vector3, speed: float, delta: float) -> float:
	var here := global_position
	_path_t -= delta
	if _path_t <= 0.0 or _path_to.distance_to(to) > 4.0:
		_path_t = randf_range(0.45, 0.8) + here.distance_to(to) * 0.012
		_path_to = to
		_path = game.find_path(here, to)
		_path_i = 1
	var aim := to
	while _path_i < _path.size():
		var d := _path[_path_i] - here
		if Vector2(d.x, d.z).length() < 0.45 and absf(d.y) < 1.2 and _path_i < _path.size() - 1:
			_path_i += 1
			continue
		aim = _path[_path_i]
		break
	var dir := aim - here
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.05 else Vector3.ZERO
	# keep a little apart from the others
	for o: Node3D in game.foes_near(here, 1.6):
		if o != self:
			var away: Vector3 = here - o.global_position
			away.y = 0.0
			var gap := away.length()
			if gap > 0.01:
				dir += away / gap * clampf((radius + o.radius + 0.35 - gap), 0.0, 1.0)
	# stuck on something: slide sideways for a moment
	_stuck_t += delta
	if _stuck_t > 1.4:
		if here.distance_to(_stuck_at) < 0.35 and speed > 0.5:
			_dodge_t = 0.7
			_dodge = 1.0 if randf() < 0.5 else -1.0
			_path_t = 0.0
		_stuck_t = 0.0
		_stuck_at = here
	if _dodge_t > 0.0:
		_dodge_t -= delta
		dir = dir.rotated(Vector3.UP, _dodge * 1.3)
	dir = dir.normalized() if dir.length() > 0.05 else Vector3.ZERO
	step(dir * speed, delta)
	if dir != Vector3.ZERO:
		face(dir, delta)
	return here.distance_to(to)


func step(v: Vector3, delta: float) -> void:
	velocity.x = move_toward(velocity.x, v.x, delta * 18.0)
	velocity.z = move_toward(velocity.z, v.z, delta * 18.0)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()
	speed_now = Vector2(velocity.x, velocity.z).length()
	if global_position.y < -3.0:
		global_position.y = 0.2


func face(dir: Vector3, delta: float, quick := 7.0) -> void:
	if Vector2(dir.x, dir.z).length() > 0.01:
		yaw = lerp_angle(yaw, atan2(-dir.x, -dir.z), clampf(delta * quick, 0.0, 1.0))


# ---------------------------------------------------------------- over the network
func to_net(a: PackedFloat32Array) -> void:
	var p := global_position
	for v: float in [float(uid), float(KINDS.find(kind)), p.x, p.y, p.z, yaw, float(mode), float(flags), hp / max_hp]:
		a.append(v)


func apply_net(p: Vector3, y: float, m: int, f: int, h: float) -> void:
	if global_position.distance_to(p) > 8.0:
		global_position = p
	_net_pos = p
	_net_yaw = y
	mode = m
	flags = f
	hp = h * max_hp
	if collision_layer != 0 and is_down():       # on a friend's computer too, what's dead doesn't stop bullets
		collision_layer = 0
		if has_node("Hit"):
			(get_node("Hit") as Area3D).collision_layer = 0


## Dead, melting or burst: nothing to hit any more.
func is_down() -> bool:
	return false


func glide(delta: float) -> void:
	var before := global_position
	global_position = global_position.lerp(_net_pos, clampf(delta * 10.0, 0.0, 1.0))
	yaw = lerp_angle(yaw, _net_yaw, clampf(delta * 10.0, 0.0, 1.0))
	speed_now = lerpf(speed_now, Vector2(global_position.x - before.x, global_position.z - before.z).length() / maxf(delta, 0.001), 0.2)


func set_hot(on: bool) -> void:
	if on != hot and model:
		hot = on
		Kit.set_hot(model, on)


func think(_delta: float) -> void:
	pass


func show_me(_delta: float) -> void:
	pass


## rip: how badly they're torn up if this kills them (gore.gd): 0 not at all, 1 torn open, 2 ripped apart
func take_hit(_dmg: float, _scare: float, _from: Vector3, _by: int, _rip := 0) -> void:
	pass
