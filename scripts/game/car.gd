extends CharacterBody3D
## A vehicle. Whoever's driving moves it on their own computer (so it feels quick) and tells the host; everybody else
## sees it glide along. What it's carrying, its fuel, health, seats and upgrades are in game.st["cars"][id].

const GD := preload("res://scripts/data/game_data.gd")
const V := preload("res://scripts/data/vehicles.gd")
const Models := preload("res://scripts/game/car_models.gd")
const Kit := preload("res://scripts/game/kit.gd")
## Where your eyes are in the driver's seat (the closed ones look out just in front of the windscreen).
const EYE := {"golf": Vector3(-0.28, 1.42, -0.05), "atv": Vector3(0, 1.5, 0.12), "car": Vector3(-0.38, 1.2, -0.05), "humvee": Vector3(-0.45, 1.64, -0.82), "truck": Vector3(-0.6, 2.42, -2.8)}

var game: Node
var id := 0
var kind := ""
var d: Dictionary
var model: Node3D
var yaw := 0.0
var turned := 0.0               # how much it turned this frame (the riders' eyes turn with it)
var speed := 0.0                # along its nose, m/s
var vel := Vector3.ZERO
var steer := 0.0
var hit_at := {}                # foe uid -> when it was last run over (host)
var hot := false
var _ups: Array = [-1]
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _have_net := false
var _wheels: Array = []
var _sk: Skeleton3D
var _bones: Array = []
var _spin := 0.0
var _lean := Vector2.ZERO
var _turret: Node3D
var _gun: Node3D
var _lamps: Array = []
var _bar: SpotLight3D
var _engine: Node
var _last := Vector3.ZERO
var _smoke: CPUParticles3D
var _bump_t := 0.0
var _fast := 0.0
var _was_on := false


func setup(g: Node, n: int, k: String) -> void:
	game = g
	id = n
	kind = k
	name = "Car%d" % n
	process_priority = -10                   # before the players, who sit in it
	process_physics_priority = -10
	collision_layer = 16
	collision_mask = 1 | 16 | 32          # the ground and buildings, other vehicles, and the no-parking box at the door
	floor_snap_length = 0.3
	d = V.stat(k, [])
	var half: Vector2 = d["half"]
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(half.x * 2.0, float(d["tall"]) * 0.75, half.y * 2.0)
	cs.shape = sh
	cs.position.y = float(d["tall"]) * 0.375 + 0.2
	add_child(cs)
	var foot := CollisionShape3D.new()       # a small round foot, so it rests on the ground
	var fs := SphereShape3D.new()
	fs.radius = 0.2
	foot.shape = fs
	foot.position.y = 0.2
	add_child(foot)
	for s: float in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(s * half.x * 0.65, 0.75 if k != "truck" else 1.5, -half.y - 0.1)
		l.rotation.x = -0.05
		l.light_color = Color(1.0, 0.93, 0.78)
		l.light_energy = 7.0
		l.spot_range = 38.0
		l.spot_angle = 27.0
		l.light_volumetric_fog_energy = 1.6
		l.shadow_enabled = s > 0.0 and Settings.quality >= 1
		l.visible = false
		add_child(l)
		_lamps.append(l)
	_smoke = CPUParticles3D.new()
	_smoke.amount = 16
	_smoke.lifetime = 2.2
	_smoke.direction = Vector3.UP
	_smoke.spread = 16.0
	_smoke.gravity = Vector3(0, 0.6, 0)
	_smoke.initial_velocity_min = 0.6
	_smoke.initial_velocity_max = 1.5
	_smoke.scale_amount_min = 0.5
	_smoke.scale_amount_max = 1.4
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.8)
	_smoke.mesh = q
	_smoke.material_override = game.fx._flame_mat(false)
	_smoke.color = Color(0.1, 0.1, 0.1, 0.3)
	_smoke.position = Vector3(0, 0.9, -half.y * 0.75)
	_smoke.emitting = false
	add_child(_smoke)


func info() -> Dictionary:
	return game.st["cars"][id]


func fwd() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func driver() -> int:
	return int(info()["seats"][0])


## Who decides where it goes: the driver's computer, or the host when nobody's driving.
func mine() -> bool:
	var who := driver()
	return who == multiplayer.get_unique_id() or (who == 0 and game.host)


func max_hp() -> float:
	return d["hp"]


func runs() -> bool:
	return info()["run"] and info()["fuel"] > 0.0


## Broken down: it doesn't keep anything out any more.
func wrecked() -> bool:
	return info()["hp"] <= 0.0


func air() -> bool:
	return d.get("air", false) and not wrecked()


func closed() -> bool:
	return d.get("closed", false)


## Can whoever's in this seat use their own gun, and be grabbed?
func seat_open(i: int) -> bool:
	if wrecked() or (i == gun_seat() and i != 0):          # the gunner is up through the roof
		return true
	return V.ALL[kind]["seats"][i][2] and not (closed() and kind == "car")


func gun_seat() -> int:
	return int(V.ALL[kind]["gun_seat"]) if d["gun"] != "" else -1


func seat_point(i: int) -> Vector3:
	return global_transform * (V.ALL[kind]["seats"][i][1] as Vector3)


## The nearest bit of bodywork to this point, at door-handle height.
func side_of(from: Vector3) -> Vector3:
	var l := global_transform.affine_inverse() * from
	var h: Vector2 = d["half"]
	return global_transform * Vector3(clampf(l.x, -h.x, h.x), clampf(l.y, 0.6, minf(float(d["tall"]), 1.3)), clampf(l.z, -h.y, h.y * 0.55))


func back_point() -> Vector3:
	return global_transform * Vector3(0, 0.9, (d["half"] as Vector2).y)


# ---------------------------------------------------------------- driving
func _physics_process(delta: float) -> void:
	if not mine():
		return
	var i := info()
	var driving: bool = driver() != 0 and runs() and not game.st["over"] and not game.st["won"]
	var gas := 0.0
	var wheel := 0.0
	var hand := false
	if driving and not game.me.busy:
		gas = Input.get_action_strength("forward") - Input.get_action_strength("back")
		wheel = Input.get_action_strength("left") - Input.get_action_strength("right")
		hand = Input.is_action_pressed("jump")
	_bump_t -= delta
	var top: float = d["speed"]
	if not on_road(global_position):
		top *= d["rough"]
	if absf(gas) < 0.05:
		speed = move_toward(speed, 0.0, delta * (1.2 + absf(speed) * 0.22 + (6.0 if not driving else 0.0)))
	elif gas > 0.0:
		speed += float(d["pull"]) * gas * delta * (2.4 if speed < 0.0 else maxf(0.0, 1.0 - speed / top) * 1.35)
	elif speed > 0.6:
		speed = maxf(0.0, speed - 15.0 * delta)
	else:
		speed = maxf(-top * 0.35, speed - float(d["pull"]) * 0.7 * delta)
	if speed > top:
		speed = move_toward(speed, top, delta * 7.0)
	if hand:
		speed = move_toward(speed, 0.0, delta * 8.0)
	steer = move_toward(steer, wheel, delta * (3.4 if absf(wheel) > 0.05 else 5.5))
	var rate: float = steer * float(d["turn"]) * clampf(absf(speed) / 4.5, 0.0, 1.0) * signf(speed) / (1.0 + absf(speed) * 0.04)
	var dy := rate * delta * (1.55 if hand else 1.0)
	yaw = wrapf(yaw + dy, -PI, PI)
	turned += dy
	rotation.y = yaw
	if absf(speed) < 0.02 and vel.length() < 0.05 and is_on_floor():
		vel = Vector3.ZERO
		return
	vel = vel.lerp(fwd() * speed, clampf(delta * float(d["grip"]) * (0.2 if hand else 1.0), 0.0, 1.0))
	velocity = Vector3(vel.x, velocity.y - 18.0 * delta if not is_on_floor() else -0.5, vel.z)
	var before := vel
	move_and_slide()
	var real := get_real_velocity()
	real.y = 0.0
	_fast = maxf(_fast - delta * 25.0, before.length())      # how fast it was going a moment ago: stopping can take two frames
	if is_on_wall() and before.length() > 1.5:
		var hit := maxf((before - real).length(), _fast - real.length())
		_fast = real.length()
		vel = real * 0.7
		speed = vel.dot(fwd())
		if hit > 5.0 and _bump_t <= 0.0:
			_bump_t = 0.5
			game.do("bump", [id, hit])
			game.me.shake(hit * 0.09)
	if global_position.y < -2.0:
		global_position.y = 0.1
	i["pos"] = global_position
	i["yaw"] = yaw


## The host says something got in the way: lose some speed.
func slow(by: float) -> void:
	speed *= by
	vel *= by


static func on_road(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	for r: Array in GD.ROADS:
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q, r[0], r[1])) < 4.4:
			return true
	return false


# ---------------------------------------------------------------- over the network
func to_net(a: PackedFloat32Array) -> void:
	for v: float in [float(id), global_position.x, global_position.y, global_position.z, yaw, speed, steer]:
		a.append(v)


func apply_net(p: Vector3, y: float, s: float, w: float) -> void:
	_net_pos = p
	_net_yaw = y
	_have_net = true
	speed = s
	steer = w
	if global_position.distance_to(p) > 12.0:
		global_position = p
		yaw = y


# ---------------------------------------------------------------- what you see
func _build(ups: Array) -> void:
	_ups = ups.duplicate()
	d = V.stat(kind, ups)
	if model:
		model.queue_free()
	model = Models.build(kind, ups)
	add_child(model)
	hot = false
	_wheels.clear()
	_bones.clear()
	_sk = model.get_node_or_null("Body") as Skeleton3D
	var n := 0
	while model.has_node("Wheel%d" % n):
		_wheels.append(model.get_node("Wheel%d" % n))
		_bones.append(_sk.find_bone("Wheel%d" % n) if _sk else -1)
		n += 1
	_turret = model.get_node_or_null("Turret") as Node3D
	_gun = model.get_node_or_null("Turret/Gun") as Node3D
	if "lights" in ups and _bar == null:
		_bar = SpotLight3D.new()
		_bar.position = Vector3(0, float(d["tall"]) + 0.2, -0.4)
		_bar.rotation.x = -0.1
		_bar.light_color = Color(1.0, 0.97, 0.9)
		_bar.light_energy = 16.0
		_bar.spot_range = 75.0
		_bar.spot_angle = 40.0
		_bar.light_volumetric_fog_energy = 0.7
		add_child(_bar)


func show_me(delta: float) -> void:
	var i := info()
	if i["ups"] != _ups:
		_build(i["ups"])
	if not mine():
		var was := yaw
		if _have_net:
			var ahead := Vector3(-sin(_net_yaw), 0, -cos(_net_yaw)) * speed * 0.07
			global_position = global_position.lerp(_net_pos + ahead, clampf(delta * 11.0, 0.0, 1.0))
			yaw = lerp_angle(yaw, _net_yaw, clampf(delta * 11.0, 0.0, 1.0))
		turned += wrapf(yaw - was, -PI, PI)
		rotation.y = yaw
	# the body leans into it and shakes off the road
	var acc := (speed - _last.x) / maxf(delta, 0.001)
	_last.x = speed
	var bumpy := 0.0 if on_road(global_position) else clampf(absf(speed) / 14.0, 0.0, 1.0)
	_last.y += absf(speed) * delta
	_lean = _lean.lerp(Vector2(clampf(acc * 0.006, -0.07, 0.07), clampf(steer * speed * 0.0065, -0.09, 0.09)), clampf(delta * 5.0, 0.0, 1.0))
	model.rotation = Vector3(_lean.x + 0.012 * bumpy * sin(_last.y * 2.1), 0, _lean.y * (-1.0 if kind == "atv" else 1.0) + 0.014 * bumpy * sin(_last.y * 1.7 + 1.0))
	model.position.y = 0.02 * bumpy * sin(_last.y * 3.1)
	_spin = fmod(_spin - speed * delta / float(d["wheel"]), TAU)
	for w in _wheels.size():
		var turn := steer * 0.5 if w < 2 or (kind == "truck" and w < 4) else 0.0
		var b := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, _spin)
		if _bones[w] >= 0:
			_sk.set_bone_pose_rotation(_bones[w], b.get_rotation_quaternion())
		else:
			(_wheels[w] as Node3D).basis = b
	# the gun points where the gunner's looking
	var gs := gun_seat()
	var gunner: int = i["seats"][gs] if gs >= 0 else 0
	if _turret and gunner != 0 and game.people_nodes.has(gunner):
		var p: Node3D = game.people_nodes[gunner]
		var ty := wrapf(p.yaw - yaw, -PI, PI)
		if kind == "atv":
			ty = clampf(ty, -0.5, 0.5)
		_turret.rotation.y = lerp_angle(_turret.rotation.y, ty, clampf(delta * 14.0, 0.0, 1.0))
		_gun.rotation.x = lerpf(_gun.rotation.x, clampf(p.pitch if p.mine else p._aim_pitch, -0.5, 0.9), clampf(delta * 14.0, 0.0, 1.0))
	# lamps, smoke, engine
	var on: bool = i["lights"] and i["fuel"] > 0.0 and i["run"]
	for l: SpotLight3D in _lamps:
		l.visible = on
	if _bar:
		_bar.visible = on
	_smoke.emitting = not i["run"] or i["hp"] < 25.0
	var going: bool = i["run"] and i["fuel"] > 0.0 and driver() != 0
	if going and not _was_on:
		Sfx.play3d("starter" if kind != "golf" else "vision", global_position + Vector3.UP)
	_was_on = going
	if going and _engine == null:
		_engine = Sfx.engine(d["engine"])
		add_child(_engine)
		(_engine as AudioStreamPlayer3D).position = Vector3(0, 0.8, 0)
		(_engine as AudioStreamPlayer3D).play()
	elif not going and _engine:
		_engine.queue_free()
		_engine = null
	if _engine:
		var r := clampf(absf(speed) / float(d["speed"]), 0.0, 1.0)
		var gear := fmod(r * 3.2, 1.0) * 0.45 + r * 0.5 if kind != "golf" else r        # it changes up
		Sfx.set_engine(_engine, clampf(gear, 0.04, 1.0) * float(d["pitch"]), clampf(acc * 0.14, 0.1, 1.0))


func set_hot(on: bool) -> void:
	if model and on != hot:
		hot = on
		Kit.set_hot(model, on)


func muzzle() -> Vector3:
	var m := model.get_node_or_null("Turret/Gun/Muzzle1") as Node3D
	return m.global_position if m else global_position + Vector3(0, 1.5, 0)


## Somebody else fired the gun on it.
func fired(to: Vector3) -> void:
	var g: Dictionary = V.GUNS.get(d["gun"], {})
	if not g.is_empty():
		game.fx.shot(muzzle(), to, Color(1.0, 0.75, 0.35))
		Sfx.play3d(g["sound"], muzzle())
