extends CharacterBody3D
## A person. "mine" is the one this computer plays: controls, camera, guns, what E does. The others are shown as
## War Front soldiers moved by the network.

const GD := preload("res://scripts/data/game_data.gd")
const Kit := preload("res://scripts/game/kit.gd")
const Bunker := preload("res://scripts/game/bunker.gd")
const People := preload("res://scripts/game/people.gd")
const Props := preload("res://scripts/game/props.gd")
const Cave := preload("res://scripts/game/cave.gd")
const V := preload("res://scripts/data/vehicles.gd")
const Car := preload("res://scripts/game/car.gd")
const NET_SIZE := 9
const REACH := 2.7

const PLASMA := Color(0.3, 1.0, 0.85)
var game: Node
var id := 1
var mine := false
var moving := Vector3.ZERO      # how fast they're really going (the monsters watch this)
var model: Node3D
var hot := false
# mine
var cam: Camera3D
var yaw := 0.0
var pitch := 0.0
var guns: Array = ["", ""]
var mags := {}
var spare := {}
var slot := 0                   # 0, 1 = guns; 2 to 6 = traps and bombs
var riding := 0                 # the vehicle they're in (0 = on foot), and which seat
var seat := 0
var chase := true               # in a vehicle: the camera behind it, or through your own eyes
var _idle := 0.0                # since the mouse last moved
var _body: Node3D               # you, sitting in it, for the camera behind
var torn_shown := 0             # how their body is being shown (game._show_bodies)
var death: Node                 # a monster is killing them right now (death.gd)
var by_seen := -1               # the last death of theirs this computer has shown (vit.by.n)
var tear_at := Vector3.INF      # where it let go of them (else they lie where they stand)
var vision := 0
var mil_on := false             # army rounds loaded
var battery := GD.BATTERY
var dust := 0.0                 # fallout on the glass of the mask
var cranking := false
var wiping := 0.0
var _crank_t := 0.0
var _stab := 0.0
var _blade: Node3D
var _dot: MeshInstance3D
var _squirt := 0.0
var light_on := false
var target := {}                # what E would do now
var hold := 0.0                 # 0..1 of a long press
var hurt_v := 0.0
var aiming := false
var crouched := false
var busy := false               # a menu is open
var hit_mark := 0.0
var _hand: Node3D
var _gun_node: Node3D
var _muzzle := Vector3.ZERO
var _wait := 0.0
var _reload := 0.0
var _kick := Vector2.ZERO
var _back := 0.0
var _bob := 0.0
var _step := 0.0
var _use_t := 0.0
var _use_on := {}
var _use_done := false
var _tick := 0.0
var _shake := 0.0
var _torch: SpotLight3D
var _ghost: Node3D
var _ghost_kind := ""
var _ghost_ok := false
var _eye := 1.62
var _cough := 0.0
var _heart := 0.0
var _shape: CollisionShape3D
var _aim_f := 0.0
var _fired := 0.0
var _land := 0.0
var _gone := 0.0                # how long you've been lying in pieces
var blood := 0.0                # on your face
# the others
var _net := PackedFloat32Array()
var _aim_pitch := 0.0
var _flags := 0
var _gun := 0
var _shot_t := 0.0


func start(g: Node, peer: int, is_mine: bool, n: int) -> void:
	game = g
	id = peer
	mine = is_mine
	name = "P%d" % peer
	collision_layer = 2
	collision_mask = 1 | 16             # the world, and vehicles
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	_shape = CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.3
	sh.height = 1.75
	_shape.shape = sh
	_shape.position.y = 0.875
	add_child(_shape)
	_torch = SpotLight3D.new()
	_torch.light_color = Color(1.0, 0.95, 0.82)
	_torch.light_energy = 5.0
	_torch.spot_range = 32.0
	_torch.spot_angle = 24.0
	_torch.spot_attenuation = 1.2
	_torch.light_volumetric_fog_energy = 3.5
	_torch.shadow_enabled = is_mine
	_torch.light_cull_mask = 0xFFFFF & ~2
	_torch.visible = false
	if mine:
		cam = Camera3D.new()
		cam.fov = Settings.fov
		cam.near = 0.04
		cam.far = 400.0
		cam.position.y = _eye
		add_child(cam)
		cam.current = true
		cam.add_child(_torch)
		_torch.position = Vector3(0.22, -0.16, -0.1)
		_hand = Node3D.new()
		cam.add_child(_hand)
		yaw = 0.0
	else:
		model = People.build("assault", n % 4, "woodland")
		add_child(model)
		add_child(_torch)
		_torch.position = Vector3(0.15, 1.35, -0.3)


func inside() -> bool:
	return Bunker.inside(global_position)


func _d(g: String) -> Dictionary:
	return game.gun_stats(g)


## What the eyes are doing: the scopes you've switched on, or the infrared sight you're looking through.
func seeing() -> int:
	if vision == 0 and _aim_f > 0.6 and gun() != "" and _d(gun()).get("infrared", false):
		return 2
	return vision


func gun() -> String:
	return guns[slot] if slot < 2 else ""


# ---------------------------------------------------------------- the mouse
func _unhandled_input(e: InputEvent) -> void:
	if not mine or busy:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := Settings.mouse_sensitivity * (cam.fov / Settings.fov)
		_idle = 0.0
		yaw = wrapf(yaw - e.relative.x * s, -PI, PI)
		pitch = clampf(pitch - e.relative.y * s * (-1.0 if Settings.invert_y else 1.0), -1.5, 1.5)


func _physics_process(delta: float) -> void:
	if not mine:
		return
	if riding != 0:
		moving = game.cars[riding].vel if game.cars[riding].mine() else game.cars[riding].fwd() * game.cars[riding].speed
		velocity = Vector3.ZERO
		return
	var v: Dictionary = game.my()
	var dir := Vector3.ZERO
	var dead: bool = v["dead"]
	if not busy and not dead and not game.st["over"]:
		var i := Input.get_vector("left", "right", "forward", "back")
		dir = Vector3(i.x, 0, i.y).rotated(Vector3.UP, yaw)
		crouched = Input.is_action_pressed("crouch") or (crouched and _roof_low())
	var fast := not crouched and Input.is_action_pressed("sprint") and dir.length() > 0.2 and not aiming and _reload <= 0.0
	var speed: float = GD.CROUCH if crouched else (GD.SPRINT if fast else GD.WALK * (0.75 if aiming else 1.0))
	var want := dir * speed
	var grip := 14.0 if is_on_floor() else 3.0
	velocity.x = lerpf(velocity.x, want.x, clampf(delta * grip, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, want.z, clampf(delta * grip, 0.0, 1.0))
	if is_on_floor():
		velocity.y = 4.6 if Input.is_action_just_pressed("jump") and not busy and not dead and not crouched else 0.0
	else:
		velocity.y -= 14.0 * delta
	var was := is_on_floor()
	move_and_slide()
	if not was and is_on_floor():
		_land = 1.0
	if global_position.y < -5.0:
		global_position = Vector3(0, 0.2, 0)
	moving = Vector3(get_real_velocity().x, 0, get_real_velocity().z)
	# footsteps
	if is_on_floor() and moving.length() > 0.8:
		_step += moving.length() * delta
		_bob += moving.length() * delta
		if _step > (2.1 if fast else 1.5):
			_step = 0.0
			Sfx.play3d("footstep", global_position, 2.0 if fast else (-10.0 if crouched else -4.0), 0.8 if inside() else 1.0)
	var sh := _shape.shape as CapsuleShape3D
	var tall := 1.1 if crouched else 1.75
	if absf(sh.height - tall) > 0.01:
		sh.height = tall
		_shape.position.y = tall * 0.5


func _roof_low() -> bool:
	return not game.clear_line(global_position + Vector3(0, 0.5, 0), global_position + Vector3(0, 1.8, 0))


# ---------------------------------------------------------------- in a vehicle
## The game says where we're sitting (in_car 0 = on foot). Called every frame, after the vehicles have moved.
func ride(in_car: int, at: int, _delta: float) -> void:
	if in_car != riding:
		if in_car == 0:
			_step_out(game.cars.get(riding))
		elif mine:
			yaw = game.cars[in_car].yaw
			pitch = -0.1
			vision = vision if vision > 0 else 0
			_clear_ghost()
			if slot >= 2:
				slot = 0
			_make_gun()
		riding = in_car
		_shape.set_deferred("disabled", in_car != 0)
		if _body:
			_body.queue_free()
			_body = null
	if in_car == 0:
		return
	if at != seat and mine and at == 0:
		yaw = game.cars[in_car].yaw
	seat = at
	var c: Car = game.cars[in_car]
	if seat_kind() != "gun":                 # your eyes turn with it; the gunner's stay where they're aimed
		yaw = wrapf(yaw + c.turned, -PI, PI)
	global_position = c.seat_point(at) - Vector3(0, 0.62, 0)
	if mine and _body == null and c.seat_open(at):
		_body = People.build("assault", Net.players.keys().find(id) % 4, "woodland")
		game.add_child(_body)


func _step_out(c: Node3D) -> void:
	if c == null or not mine:
		return
	var h: Vector2 = c.d["half"]
	for o: Vector3 in [Vector3(-h.x - 0.6, 0.1, 0), Vector3(h.x + 0.6, 0.1, 0), Vector3(0, 0.1, h.y + 0.7), Vector3(0, 0.1, -h.y - 0.7)]:
		var p: Vector3 = c.global_transform * o
		if game.clear_line(c.global_position + Vector3(0, 1.2, 0), p + Vector3(0, 1.0, 0)):
			global_position = Vector3(p.x, maxf(c.global_position.y, 0.0) + 0.1, p.z)
			break
	pitch = clampf(pitch, -0.4, 0.4)


func seat_kind() -> String:
	if riding == 0:
		return ""
	var c: Car = game.cars[riding]
	if seat == c.gun_seat() and seat != 0:
		return "gun"
	return "drive" if seat == 0 else "ride"


## Sitting somewhere you can use your own gun?
func hands_free() -> bool:
	return riding == 0 or (seat_kind() == "ride" and game.cars[riding].seat_open(seat))


## How far somebody has to reach to get at you.
func girth() -> float:
	return game.cars[riding].d["half"].x + 0.35 if riding != 0 else 0.0


func _ride_buttons(dead: bool) -> void:
	if dead or busy:
		return
	var c: Car = game.cars[riding]
	if Input.is_action_just_pressed("use"):
		game.do("leave")
	if Input.is_action_just_pressed("crouch"):
		chase = not chase
	if Input.is_action_just_pressed("knife"):             # X: the next free seat
		var seats: Array = c.info()["seats"]
		for k in range(1, seats.size()):
			if seats[(seat + k) % seats.size()] == 0:
				game.do("seat", (seat + k) % seats.size())
				break
	if seat == 0 and Input.is_action_just_pressed("light"):
		game.do("carlights")
	if seat == c.gun_seat():
		if Input.is_action_pressed("fire"):
			_fire_mount(c, Input.is_action_just_pressed("fire"))
	elif seat == 0 and Input.is_action_just_pressed("fire"):
		game.do("horn")


## The gun on the vehicle: it shoots at what's in the middle of your screen.
func _fire_mount(c: Car, pressed: bool) -> void:
	if _wait > 0.0:
		return
	if c.info()["ammo"] <= 0:
		if pressed:
			Sfx.play2d("dry")
			game.hud.note("The belt's empty. Drive home: it's refilled when you get in by the bunker.", false)
		return
	var g: Dictionary = V.GUNS[c.d["gun"]]
	_wait = 60.0 / float(g["rpm"])
	var space := get_world_3d().direct_space_state
	var sp := deg_to_rad(g["spread"])
	var dir := (-cam.global_basis.z + cam.global_basis.x * randfn(0.0, sp * 0.6) + cam.global_basis.y * randfn(0.0, sp * 0.6)).normalized()
	var from := cam.global_position + dir * (3.0 if chase and seat == 0 else 0.6)
	var far := from + dir * float(g["range"])
	var skip: Array[RID] = [c.get_rid()]
	var q := PhysicsRayQueryParameters3D.create(from, far, 1 | 4, skip)
	q.collide_with_areas = true
	var r := space.intersect_ray(q)
	var at: Vector3 = r["position"] if not r.is_empty() else far
	var mz := c.muzzle()
	var q2 := PhysicsRayQueryParameters3D.create(mz, at + (at - mz).normalized() * 0.4, 1 | 4, skip)
	q2.collide_with_areas = true
	var r2 := space.intersect_ray(q2)
	var end: Vector3 = r2["position"] if not r2.is_empty() else at
	var hits: Array = []
	if not r2.is_empty():
		var o: Object = r2["collider"]
		if o is Area3D:
			o = (o as Area3D).get_parent()
		if o and "uid" in o:
			hits.append(o.uid)
			hit_mark = 1.0
			Sfx.play2d("hit_marker")
			game.fx.impact(end, r2["normal"], "foe")
		else:
			game.fx.impact(end, r2["normal"], "dust")
	game.fx.shot(mz, end, Color(1.0, 0.75, 0.35))
	Sfx.play3d(g["sound"], mz, -2.0)
	_shake = maxf(_shake, 0.35)
	game.do("vshot", [from, dir, hits, end])


func _ride_camera(delta: float) -> void:
	var c: Car = game.cars[riding]
	_idle += delta
	var what := seat_kind()
	var look := Vector3(pitch + _kick.y, yaw + _kick.x, 0)
	if what == "gun":
		var b := Basis(Vector3.UP, yaw)
		cam.global_position = c.global_transform * ((V.ALL[c.kind]["mount"] as Vector3) + Vector3(0, 0.84, 0)) + b * Vector3(0, 0, 0.5)
	elif (what == "drive" and chase) or (what == "ride" and not c.seat_open(seat)):
		if what == "drive" and _idle > 1.1 and absf(c.speed) > 2.5:          # leave the mouse alone and it swings round behind
			yaw = lerp_angle(yaw, c.yaw if c.speed > -1.0 else c.yaw + PI, clampf(delta * 2.6, 0.0, 1.0))
			pitch = lerpf(pitch, -0.16, clampf(delta * 1.5, 0.0, 1.0))
		look = Vector3(pitch, yaw, 0)
		var top := c.global_position + Vector3(0, float(c.d["tall"]) + 0.55, 0)
		var back := Basis.from_euler(Vector3(minf(pitch, 0.25), yaw, 0)) * Vector3(0, 0.25, 2.3 + (c.d["half"] as Vector2).y * 1.7)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + back, 1))
		cam.global_position = top + back if hit.is_empty() else (hit["position"] as Vector3).lerp(top, 0.08)
		cam.global_position.y = maxf(cam.global_position.y, 0.4)
	elif what == "drive":
		cam.global_position = c.global_transform * (Car.EYE[c.kind] as Vector3)
	else:
		cam.global_position = c.seat_point(seat) + Vector3(0, 0.74, 0)
	var sh := Vector3(sin(Time.get_ticks_msec() * 0.05), cos(Time.get_ticks_msec() * 0.043), 0) * _shake * 0.02
	cam.global_rotation = look + sh
	if _body:
		_body.visible = chase and what == "drive"
		_body.global_position = global_position
		_body.rotation.y = c.yaw
		People.set_mask(_body, game.my()["on"])
		People.animate(_body, {"speed": 0.0, "air": true, "aim_pitch": -0.2, "weapon": "rifle"}, delta)


# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	if not mine:
		_show_other(delta)
		return
	var v: Dictionary = game.my()
	var dead: bool = v["dead"]
	hurt_v = maxf(0.0, hurt_v - delta * 1.1)
	hit_mark = maxf(0.0, hit_mark - delta * 4.0)
	_shake = maxf(0.0, _shake - delta * 2.5)
	_land = maxf(0.0, _land - delta * 4.0)
	blood = maxf(0.0, blood - delta * (0.16 if not game.my()["on"] else 0.02))      # on the glass it stays until you wipe it
	_fired = maxf(0.0, _fired - delta)
	if not busy and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:         # controller look
		var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
		if absf(rx) > 0.12:
			yaw -= rx * delta * 2.8
		if absf(ry) > 0.12:
			pitch = clampf(pitch - ry * delta * 2.2, -1.5, 1.5)
	_buttons(delta, dead)
	_vision_ok()
	# the camera
	_kick = _kick.lerp(Vector2.ZERO, clampf(delta * 9.0, 0.0, 1.0))
	var eye := 0.28 if dead else (0.95 if crouched else 1.62)
	_eye = lerpf(_eye, eye, clampf(delta * 9.0, 0.0, 1.0))
	var b := sin(_bob * 4.2) * 0.022 * clampf(moving.length() / 4.0, 0.0, 1.3)
	cam.position = Vector3(cos(_bob * 2.1) * 0.015, _eye + b - _land * 0.07, 0)
	rotation.y = yaw
	var sh := Vector3(sin(Time.get_ticks_msec() * 0.05), cos(Time.get_ticks_msec() * 0.043), 0) * _shake * 0.02
	cam.rotation = Vector3(pitch + _kick.y + sh.x, _kick.x + sh.y, 0.9 if dead else 0.0)
	if dead and is_instance_valid(death):    # it's killing you: death.gd has the camera
		cam.global_transform = death.view(delta)
		_gone = 0.0
	elif dead and torn_shown > 0:            # you see what it did to you
		_gone += delta
		var a := _gone * 0.25
		var r := 2.3
		var from := global_position + Vector3(0, 0.5, 0)
		var at := from + Vector3(sin(a) * r, 1.5, cos(a) * r)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, at, 1))
		if not hit.is_empty():
			at = (hit["position"] as Vector3).lerp(from, 0.15)
		cam.global_position = at
		cam.look_at(global_position + Vector3(0, 0.2, 0))
	else:
		_gone = 0.0
		if riding != 0:
			_ride_camera(delta)
	var g := gun()
	aiming = not dead and not busy and hands_free() and g != "" and Input.is_action_pressed("aim") and _reload <= 0.0
	_aim_f = move_toward(_aim_f, 1.0 if aiming else 0.0, delta * 6.0)
	var zoom: float = _d(g)["zoom"] if g != "" else 1.0
	if vision > 0 and game.st["vision"] >= 2 and g != "":
		zoom *= 1.2
	cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(Settings.fov) * 0.5) / lerpf(1.0, zoom, _aim_f)))
	_torch.visible = light_on and not dead and battery > 0.0
	var charge := clampf(battery / (GD.BATTERY * 0.4), 0.0, 1.0)          # it goes dim, then flickers, then dies
	_torch.light_energy = 5.0 * (0.18 + 0.82 * charge) * (1.0 if battery > 14.0 or sin(Time.get_ticks_msec() * 0.031) > -0.4 else 0.15)
	if v["on"] and not inside():
		dust = minf(1.0, dust + delta / 210.0)
	if wiping > 0.0:
		wiping -= delta
		dust = move_toward(dust, 0.0, delta * 2.6)
		blood = move_toward(blood, 0.0, delta * 2.6)
	_show_gun(delta, dead)
	_find_target(v, dead)
	_feelings(delta, v)


func _buttons(delta: float, dead: bool) -> void:
	_wait -= delta
	if _reload > 0.0:
		_reload -= delta
		if _reload <= 0.0:
			_finish_reload()
	if busy or game.st["over"]:
		_use_t = 0.0
		hold = 0.0
		return
	if dead:
		if Input.is_action_just_pressed("use"):
			game.do("selfrevive" if game.vit.size() == 1 else "crawl")
		_use_t = 0.0
		hold = 0.0
		return
	if riding != 0:
		_ride_buttons(dead)
	for i in (10 if riding == 0 else (2 if hands_free() else 0)):
		if Input.is_action_just_pressed("slot%d" % (i + 1)):
			choose(i)
	if not hands_free():
		pass
	elif Input.is_action_just_pressed("next"):
		_cycle(1)
	elif Input.is_action_just_pressed("prev"):
		_cycle(-1)
	if Input.is_action_just_pressed("mask"):
		game.do("mask")
	if riding == 0 or seat != 0:
		_torch_button(delta)
	if riding == 0 and Input.is_action_just_pressed("knife"):
		_knife()
	if Input.is_action_just_pressed("wipe") and (dust > 0.05 or blood > 0.05):
		wiping = 0.5
		Sfx.play2d("wipe")
	if Input.is_action_just_pressed("flare"):
		game.do("flare", [cam.global_position - cam.global_basis.z * 0.4, -cam.global_basis.z])
	if Input.is_action_just_pressed("ammo"):
		if game.my()["pack"]["mil"] > 0 or mil_on:
			mil_on = not mil_on
			Sfx.play2d("reload", -4.0, 1.2)
			game.hud.note("Army rounds loaded: twice the damage, and you're shooting your money" if mil_on else "Ordinary ammo", true)
		else:
			game.hud.note("You haven't got any army rounds", false)
	if Input.is_action_just_pressed("ping"):
		var to := cam.global_position - cam.global_basis.z * 90.0
		var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, to, 1 | 4))
		game.do("ping", r["position"] if not r.is_empty() else to)
	if Input.is_action_just_pressed("radio"):
		game.hud.open_say()
		return
	if Input.is_action_just_pressed("eat"):
		game.do("eat")
	if Input.is_action_just_pressed("heal"):
		game.do("heal")
	if Input.is_action_just_pressed("vision"):
		_next_vision()
	if Input.is_action_just_pressed("reload"):
		_start_reload()
	if not hands_free():
		_clear_ghost()
	elif slot >= 2 and riding == 0:
		_trap_in_hand()
	elif gun() != "":
		_clear_ghost()
		if mags[gun()] <= 0 and spare[gun()] > 0 and _wait <= 0.0 and _reload <= 0.0:
			_start_reload()                  # empty: it reloads by itself
		var auto: bool = _d(gun())["auto"]
		if Input.is_action_just_pressed("fire") or (auto and Input.is_action_pressed("fire")):
			_fire(Input.is_action_just_pressed("fire"))
	else:
		_clear_ghost()
	if riding == 0:
		_use_button(delta)
	else:
		hold = 0.0


## F: tap to switch the torch, hold to wind it up.
func _torch_button(delta: float) -> void:
	cranking = false
	if Input.is_action_just_pressed("light"):
		_crank_t = 0.0001
	elif Input.is_action_pressed("light") and _crank_t > 0.0:
		_crank_t += delta
		if _crank_t > 0.28:
			cranking = true
			battery = minf(GD.BATTERY, battery + delta * 42.0)
			if fmod(_crank_t, 0.17) < delta:
				Sfx.play2d("crank")
	elif Input.is_action_just_released("light"):
		if _crank_t < 0.28:
			light_on = not light_on
			Sfx.play2d("dry", -4.0, 1.6)
		_crank_t = 0.0
	if light_on:
		battery = maxf(0.0, battery - delta)


## A quick stab at whatever's right in front. On something that hasn't noticed you it's one stab, and nobody hears.
func _knife() -> void:
	if _stab > 0.0:
		return
	_stab = 0.45
	Sfx.play2d("swipe", -3.0, 1.3)
	var best: Node3D = null
	var near: float = GD.KNIFE["reach"]
	for f: Node3D in game.foes_near(global_position, 5.5):
		var to: Vector3 = f.global_position + Vector3(0, minf(f.height * 0.55, 1.5), 0) - cam.global_position
		var d: float = to.length() - f.radius
		if f.collision_layer != 0 and d < near and to.normalized().dot(-cam.global_basis.z) > 0.6:
			near = d
			best = f
	if best:
		hit_mark = 1.0
		blood = minf(1.0, blood + 0.15)
		game.do("stab", best.uid)


func choose(i: int) -> void:
	if i == slot:
		return
	if i >= 2 and game.my()["pack"][GD.TRAP_ORDER[i - 2]] <= 0:
		game.hud.note("You haven't got a %s. Make one at the workbench." % GD.TRAPS[GD.TRAP_ORDER[i - 2]]["name"], false)
		return
	slot = i
	_reload = 0.0
	_wait = 0.25
	_make_gun()


func _cycle(d: int) -> void:
	for k in range(1, 10):
		var i := posmod(slot + d * k, 10)
		if (i < 2 and guns[i] != "") or (i >= 2 and riding == 0 and game.my()["pack"][GD.TRAP_ORDER[i - 2]] > 0):
			choose(i)
			return


# ---------------------------------------------------------------- guns
## Take a gun from the wall (they never run out).
func take_gun(g: String) -> void:
	if GD.BUILT.has(g) and not game.st[g]:
		game.hud.note("Build it at the workbench first, when you know enough about them", false)
		return
	var i := guns.find(g)
	if i < 0:
		i = 0 if guns[0] == "" else (1 if guns[1] == "" else mini(slot, 1))
		guns[i] = g
	fill(g)
	slot = i
	_reload = 0.0
	_wait = 0.3
	_make_gun()
	game.hud.note("%s. Ammo full." % GD.GUNS[g]["name"], true)
	Sfx.play2d("reload")


func fill(g: String) -> void:
	mags[g] = _d(g)["mag"]
	spare[g] = _d(g)["reserve"]


func refill() -> void:
	var any := false
	for g: String in guns:
		if g != "":
			fill(g)
			any = true
	game.hud.note("Ammo full" if any else "Take a gun from the wall first", any)
	Sfx.play2d("reload" if any else "dry")


func _make_gun() -> void:
	if _gun_node:
		_gun_node.queue_free()
		_gun_node = null
	var g := gun()
	if g == "":
		return
	_gun_node = Bunker.gun_mesh(GD.GUNS[g]["model"], game.st["mods"].get(g, []))
	_gun_node.set_meta("mods", (game.st["mods"].get(g, []) as Array).size())
	_muzzle = _gun_node.get_meta("muzzle")
	var b := Kit.MM.MB.new()          # two gloved hands
	b.raw(Color(0.09, 0.09, 0.08), 0.8)
	var l: Vector3 = {"shotgun": Vector3(-0.01, -0.03, -0.33), "pistol": Vector3(-0.02, -0.07, 0.04), "revolver": Vector3(-0.02, -0.06, 0.07), "flamer": Vector3(0.0, -0.12, -0.2), "plasma": Vector3(0.0, -0.06, -0.2)}.get(g, Vector3(-0.01, -0.03, -0.22))
	b.sphere(Vector3(0.0, -0.06, 0.03), 0.042, 9, 6, Vector3(0.9, 1.15, 1.0))
	b.sphere(l + Vector3(0, -0.005, 0), 0.042, 9, 6, Vector3(1.1, 0.9, 1.25))
	b.raw(Color(0.2, 0.22, 0.15), 0.95)
	b.cyl(Vector3(0.015, -0.085, 0.06), Vector3(0.12, -0.3, 0.36), 0.042, 9, true, 0.055)
	b.cyl(l + Vector3(-0.015, -0.03, 0.03), Vector3(-0.26, -0.32, 0.2), 0.042, 9, true, 0.055)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit("hands")
	for i in mi.mesh.get_surface_count():
		mi.mesh.surface_set_material(i, Kit.material())
	_gun_node.add_child(mi)
	for c in _gun_node.get_children():
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(c as MeshInstance3D).layers = 2             # (your own torch doesn't light your own gun)
	_hand.add_child(_gun_node)


func _show_gun(delta: float, dead: bool) -> void:
	_back = lerpf(_back, 0.0, clampf(delta * 12.0, 0.0, 1.0))
	if _gun_node and gun() != "" and int(_gun_node.get_meta("mods", 0)) != (game.st["mods"].get(gun(), []) as Array).size():
		_make_gun()                      # something's just been fitted
	_stab = maxf(0.0, _stab - delta)
	if _stab > 0.0 and _blade == null:
		_blade = Props.knife()
		cam.add_child(_blade)
	if _blade:
		var k := sin(clampf(1.0 - _stab / 0.45, 0.0, 1.0) * PI)
		_blade.visible = _stab > 0.0
		_blade.position = Vector3(0.22 - 0.2 * k, -0.2 + 0.08 * k, -0.28 - 0.42 * k)
		_blade.rotation = Vector3(0.1, 0.5 - 0.5 * k, -0.4)
	_laser(dead)
	_hand.visible = not dead and hands_free() and _stab <= 0.05 and not (scoped() and _aim_f > 0.85)
	var fast := moving.length() > GD.WALK + 0.8
	var down := 0.0
	if _reload > 0.0:
		down = 0.14
	elif _wait > 0.12 and _fired <= 0.0:
		down = 0.2
	var rest := Vector3(0.19, -0.2 - down, -0.46)
	var gg := gun()
	var line := 0.126
	if gg != "":
		line = {"shotgun": 0.1, "pistol": 0.101, "revolver": 0.093, "crossbow": 0.126, "flamer": 0.1, "plasma": 0.1}.get(gg, 0.126)
		var fitted: Array = game.st["mods"].get(gg, [])
		if "scope" in fitted or "infrared" in fitted:
			line = (0.15 if gg in ["rifle", "smg", "lmg", "sniper"] else 0.11) + 0.02
	var sight := Vector3(0.0, -line, -0.24 if not gg in ["pistol", "revolver"] else -0.42)
	var sway := Vector3(cos(_bob * 2.1) * 0.012, absf(sin(_bob * 2.1)) * 0.012, 0) * clampf(moving.length() / 3.0, 0.0, 1.4) * (1.0 - 0.8 * _aim_f)
	var at := rest.lerp(sight, _aim_f * _aim_f * (3.0 - 2.0 * _aim_f)) + sway + Vector3(0, 0, _back)
	var rot := Vector3(_back * 0.8, 0.0, 0.0)
	if fast and _aim_f < 0.1:
		rot += Vector3(-0.35, 0.5, 0.1)
		at += Vector3(-0.02, -0.03, 0.04)
	if _reload > 0.0:
		rot += Vector3(0.35, 0.25, -0.5)
	_hand.position = _hand.position.lerp(at, clampf(delta * 16.0, 0.0, 1.0))
	_hand.rotation = _hand.rotation.lerp(rot, clampf(delta * 12.0, 0.0, 1.0))


## The red dot of a laser sight.
func _laser(dead: bool) -> void:
	var on: bool = not dead and gun() != "" and "laser" in game.st["mods"].get(gun(), []) and _reload <= 0.0
	if _dot == null:
		if not on:
			return
		_dot = MeshInstance3D.new()
		var q := SphereMesh.new()
		q.radius = 0.012
		q.height = 0.024
		q.radial_segments = 8
		q.rings = 4
		_dot.mesh = q
		var m := Kit.eye_material()
		m.set_shader_parameter("col", Color(1.0, 0.05, 0.03))
		m.set_shader_parameter("power", 2.0)
		_dot.material_override = m
		_dot.top_level = true
		_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_dot)
	_dot.visible = on
	if on:
		var from := cam.global_position
		var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * 45.0, 1 | 4))
		_dot.visible = not r.is_empty()
		if not r.is_empty():
			_dot.global_position = r["position"] + (r["normal"] as Vector3) * 0.01
			_dot.scale = Vector3.ONE * clampf(from.distance_to(r["position"]) * 0.16, 0.5, 4.0)


## Looking down a proper scope?
func scoped() -> bool:
	return gun() == "sniper" or (gun() != "" and "scope" in game.st["mods"].get(gun(), []))


func _start_reload() -> void:
	var g := gun()
	if g == "" or _reload > 0.0 or mags[g] >= int(_d(g)["mag"]):
		return
	if spare[g] <= 0:
		game.hud.note("No ammo left! There's plenty in the bunker.", false)
		return
	_reload = GD.GUNS[g]["reload"]
	Sfx.play2d("reload", -3.0)


func _finish_reload() -> void:
	var g := gun()
	if g != "":
		var n := mini(int(_d(g)["mag"]) - int(mags[g]), spare[g])
		mags[g] += n
		spare[g] -= n


func reloading() -> float:
	return 0.0 if _reload <= 0.0 or gun() == "" else 1.0 - _reload / float(GD.GUNS[gun()]["reload"])


func _fire(pressed: bool) -> void:
	var g := gun()
	if _wait > 0.0 or _reload > 0.0:
		return
	if mags[g] <= 0:
		if pressed:
			Sfx.play2d("dry")
		if pressed or spare[g] > 0:
			_start_reload()                  # empty: reload by itself, even with the trigger held
		return
	var d: Dictionary = _d(g)
	mags[g] -= 1
	_wait = 60.0 / float(d["rpm"])
	_fired = 0.3
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var spread := deg_to_rad(d["spread"]) * lerpf(1.0, 0.35 if d["pellets"] == 1 else 0.75, _aim_f) * (1.0 + clampf(moving.length() / 6.0, 0.0, 1.0)) * (0.7 if crouched else 1.0)
	var hits: Array = []
	var space := get_world_3d().direct_space_state
	var mz := _hand.global_transform * _muzzle
	for i in int(d["pellets"]):
		var dir := (fwd + cam.global_basis.x * randfn(0.0, spread * 0.6) + cam.global_basis.y * randfn(0.0, spread * 0.6)).normalized()
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * float(d["range"]), 1 | 4)
		q.collide_with_areas = true
		var r := space.intersect_ray(q)
		var end: Vector3 = r["position"] if not r.is_empty() else from + dir * float(d["range"])
		if not r.is_empty():
			var c: Object = r["collider"]
			var heart := false
			if c is Area3D:
				heart = (c as Area3D).name == "Heart"
				c = (c as Area3D).get_parent()
				if heart:
					c = c.get_parent()             # (the Mother's heart hangs on her model)
			if c and "uid" in c:
				var head: bool = heart or (c.kind != "mother" and c.kind != "egg" and end.y > c.global_position.y + c.height * 0.8)
				hits.append([c.uid, head])
				hit_mark = 1.0
				game.fx.impact(end, r["normal"], "foe")
				Sfx.play2d("hit_marker", 0.0, 1.35 if head else 1.0)
			elif i < 4:
				game.fx.impact(end, r["normal"], "dust")
				Sfx.play3d("impact_dirt", end, -4.0)
		if g == "flamer":
			game.fx.flame(mz, end)
		elif i < 5 and g != "crossbow":
			game.fx.shot(mz, end, PLASMA if g == "plasma" else (Color(1.0, 0.8, 0.45) if not mil_on else Color(1.0, 0.45, 0.2)), i == 0 and not d.get("quiet", false))
			if g == "plasma":
				game.fx.flash(end, PLASMA, 5.0, 7.0)
	if g == "flamer":
		_squirt -= 1.0
		if _squirt <= 0.0:
			_squirt = 3.0
			Sfx.play3d("whoosh", mz, 2.0, randf_range(0.8, 1.1))
	else:
		Sfx.play3d(d["sound"] if not d.get("quiet", false) or g == "crossbow" else "hushed", mz, -3.0)
	var strong: bool = mil_on and game.my()["pack"]["mil"] > 0 and not g in ["crossbow", "flamer", "plasma"]
	if mil_on and not strong and game.my()["pack"]["mil"] <= 0:
		mil_on = false
	var k := deg_to_rad(d["kick"]) * lerpf(1.0, 0.65, _aim_f)
	_kick += Vector2(randf_range(-0.4, 0.4) * k, k)
	pitch = clampf(pitch + k * 0.28, -1.5, 1.5)
	_back = minf(_back + 0.035 + float(d["kick"]) * 0.012, 0.13)
	game.do("shot", [g, from, fwd, hits, strong])


# ---------------------------------------------------------------- putting traps down
func _trap_in_hand() -> void:
	var kind: String = GD.TRAP_ORDER[slot - 2]
	if game.my()["pack"][kind] <= 0:
		_clear_ghost()
		slot = 0
		_make_gun()
		return
	if kind == "fire":
		_bottle_in_hand()
		return
	if _ghost_kind != kind:
		_clear_ghost()
		_ghost = Props.make_trap(kind)
		_ghost_kind = kind
		game.add_child(_ghost)
		_tint(_ghost)
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var space := get_world_3d().direct_space_state
	var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 3.3, 1))
	var at: Vector3 = r["position"] - dir * 0.3 if not r.is_empty() else from + dir * 3.0
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.2, 0), at + Vector3(0, -4.0, 0), 1))
	_ghost_ok = not down.is_empty() and (down["normal"] as Vector3).y > 0.9 and (down["position"] as Vector3).distance_to(global_position) < 4.0
	_ghost.visible = _ghost_ok
	if _ghost_ok:
		_ghost.global_position = down["position"]
		_ghost.rotation.y = yaw
		if Input.is_action_just_pressed("fire") and _wait <= 0.0:
			_wait = 0.4
			game.do("place", [kind, down["position"], yaw])


## A Fire Bomb: hold it up, click to throw.
func _bottle_in_hand() -> void:
	if _ghost_kind != "fire":
		_clear_ghost()
		_ghost_kind = "fire"
		_ghost = Props.bottle()
		cam.add_child(_ghost)
		_ghost.position = Vector3(0.24, -0.28, -0.5)
		_ghost.rotation.z = -0.25
	_ghost_ok = true
	_ghost.visible = _wait <= 0.0
	if Input.is_action_just_pressed("fire") and _wait <= 0.0:
		_wait = 0.8
		Sfx.play2d("swipe", -4.0)
		game.do("throw", [cam.global_position - cam.global_basis.z * 0.4, -cam.global_basis.z])


func _tint(n: Node) -> void:
	if n is MeshInstance3D:
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.4, 1.0, 0.5, 0.45)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		(n as MeshInstance3D).material_override = m
	for c in n.get_children():
		_tint(c)


func _clear_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_ghost_kind = ""


# ---------------------------------------------------------------- night vision and thermal
func _next_vision() -> void:
	if not inside() and not GD.VISION[game.st["vision"]]["outside"]:
		game.hud.note("The scopes only work inside the bunker. Make goggles at the workbench.", false)
		return
	vision = (vision + 1) % 3
	Sfx.play2d("vision", 0.0, 1.0 if vision > 0 else 0.6)
	game.hud.note(["Scopes off", "Night vision", "Thermal: warm bodies glow"][vision], true)


func _vision_ok() -> void:
	if vision > 0 and ((not inside() and not GD.VISION[game.st["vision"]]["outside"]) or game.my()["dead"]):
		vision = 0


# ---------------------------------------------------------------- what E does
func _find_target(v: Dictionary, dead: bool) -> void:
	target = {}
	if dead or busy or riding != 0:
		return
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var best := 0.0
	var list: Array = []
	for u: Dictionary in game.world.bunker.uses:
		list.append([u["kind"], u.get("arg"), u["pos"]])
	for i in game.world.containers.size():
		list.append(["search", i, game.world.containers[i]["pos"]])
	for c: int in game.cars:
		if from.distance_to(game.cars[c].global_position) < 8.0:
			list.append(["car", c, game.cars[c].side_of(from)])
			list.append(["boot", c, game.cars[c].back_point()])
	list.append(["pump", null, game.world.pumps])
	if game.st["after"]:
		list.append_array(game.rebuild.targets())
	for t: int in game.traps:
		list.append(["trap", t, game.traps[t]["pos"] + Vector3(0, 0.08 if game.traps[t]["kind"] == "shock" else 0.7, 0)])
	for b: int in game.bags:
		list.append(["bag", b, game.bags[b]["pos"] + Vector3(0, 0.25, 0)])
	for f: int in game.foes:
		if game.foes[f].kind == "trader" and game.foes[f].mode == 1:
			list.append(["trade", f, game.foes[f].global_position + Vector3(0, 1.45, 0)])
	if not game.st["mother"]:
		list.append(["log", null, Cave.LOG])
		list.append(["charges", null, Cave.CRATE])
	for p: int in game.people_nodes:
		if p != id and game.vit.has(p) and game.vit[p]["dead"]:
			list.append(["revive", p, game.people_nodes[p].global_position + Vector3(0, 0.3, 0)])
	for e: Array in list:
		var to: Vector3 = (e[2] as Vector3) - from
		var d := to.length()
		if d > (3.6 if e[0] == "trade" else REACH) or (e[0] == "food" or e[0] == "water") and d > 2.3:
			continue
		var look := to.dot(fwd) / maxf(d, 0.01)
		if d < 0.9:
			look += 0.15
		var score := look * 1.4 - d * 0.14 + (0.6 if e[0] == "trade" else 0.0)
		if look > 0.72 and score > best:
			# not through a wall
			var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, e[2], 1))
			if r.is_empty() or (r["position"] as Vector3).distance_to(e[2]) < 0.75:
				best = score
				target = {"kind": e[0], "arg": e[1], "pos": e[2]}
	if not target.is_empty():
		_describe(v)


func _describe(v: Dictionary) -> void:
	var s: Dictionary = game.st
	var text := ""
	var long := ""
	match target["kind"]:
		"gun": text = "Take the %s" % GD.GUNS[target["arg"]]["name"] if not GD.BUILT.has(target["arg"]) or s[target["arg"]] else "(%s: build it at the workbench)" % GD.BUILT[target["arg"]]
		"radio": text = "Listen to the radio"
		"trade": text = "Trade"
		"ammo": text = "Fill up on ammo (never runs out)"
		"armor": text = "Put on armour" if v["armor"] < 99.0 else "Armour's already on"
		"medikits": text = "Take a medikit (%d left)" % s["medikits"]
		"masks": text = "Hang up the spare mask" if v["pack"]["mask"] > 0 else ("Take a gas mask (%d left)" % s["masks"] if not v["has"] else ("New glass for your mask" if v["glass"] < 99.0 else ("New filter" if game.counts_filters() and v["filter"] < GD.FILTER_LIFE - 5.0 else "Gas masks (%d spare)" % s["masks"])))
		"door":
			if s["broken"]:
				long = "Fix the door"
			else:
				text = "Shut the door" if s["door_open"] else "Open the door"
				if s["door_hp"] < GD.DOOR_HP - 0.5:
					long = "fix it (%d%%)" % int(s["door_hp"])
		"shutter": text = "Open the shutter" if s["shut"][target["arg"]] else "Close the shutter"
		"pump": text = "Fill a can with fuel (%d left today)" % s["pump"]
		"build":
			var pr := GD.project(target["arg"])
			var why: String = game.cant_build(target["arg"])
			var have: int = v["pack"]["scrap"] + s["scrap"]
			if why != "":
				text = why
			elif have <= 0:
				text = "%s: you need scrap (crates, toolboxes, car boots)" % pr["do"]
			else:
				long = "%s: %d more scrap (you have %d%s). You get: %s" % [str(pr["do"]).left(1).to_lower() + str(pr["do"]).substr(1), int(pr["cost"]) - int(s["built"].get(pr["id"], 0)),
					v["pack"]["scrap"], ", and %d on the bench" % s["scrap"] if s["scrap"] > 0 else "", pr["gives"]]
		"car":
			var i: Dictionary = s["cars"][target["arg"]]
			var full: float = V.stat(i["kind"], i["ups"])["hp"]
			var pc := int(i["hp"] / full * 100.0)
			var nm: String = V.ALL[i["kind"]]["name"]
			if i["run"]:
				text = "Get in: %s  (%d%% health, %d%% fuel)" % [nm, pc, int(i["fuel"])]
			else:
				text = "%s: broken down (%d%%, it runs at %d%%)" % [nm, pc, int(V.DRIVES_AT)]
			if pc < 99:
				var need: int = V.scrap_to_run(i["kind"], i["hp"] / full * 100.0)
				long = ("fix it: %d scrap gets it running (%d in your pack)" % [need, v["pack"]["scrap"]]) if not i["run"] else "fix it with scrap (%d in your pack)" % v["pack"]["scrap"]
		"boot":
			var i: Dictionary = s["cars"][target["arg"]]
			var n: int = game.boot_count(i)
			var mine_n := 0
			for k: String in game.BOOT:
				mine_n += maxi(0, v["pack"][k] - (1 if k == "medikit" else 0))
			if game.car_home(target["arg"]) and n > int(i["cargo"].get("fuel", 0)):
				text = "Unload it all into the bunker (%s)" % game.list_items(i["cargo"])
			elif mine_n > 0:
				text = "Put your things in the back (%d of %d)" % [n, V.ALL[i["kind"]]["hold"]]
			else:
				text = "In the back: %s" % game.list_items(i["cargo"])
			if v["pack"]["fuel"] > 0 and i["fuel"] < 97.0 and V.ALL[i["kind"]]["tank"] > 0.0:
				long = "pour in a can of fuel (%d%% now)" % int(i["fuel"])
		"bench": text = "Workbench: make traps and upgrades"
		"intel": text = "Pin %d intel on the board" % v["pack"]["intel"] if v["pack"]["intel"] > 0 else "Read the intel board"
		"log": text = "Play the last recording"
		"charges": text = "Take a Blast Charge"
		"food", "water":
			var n: int = v["pack"][target["kind"]]
			text = "Store %d %s" % [n, target["kind"]] if n > 0 else "%s (%d on the shelf)" % ["Eat" if target["kind"] == "food" else "Drink", s[target["kind"]]]
		"table": text = "Eat and drink (%d food, %d water)" % [s["food"], s["water"]]
		"search":
			var c: Dictionary = game.world.containers[target["arg"]]
			text = ("Empty %s" if game.empty.has(target["arg"]) else "Search the %s") % GD.CONTAINER_NAMES[c["kind"]]
		"bag": text = "Pick up: " + game.list_items(game.bags[target["arg"]]["has"])
		"trap":
			var t: Dictionary = game.traps[target["arg"]]
			match t["kind"]:
				"lure": text = "Switch the Noise Maker %s" % ("off" if t["on"] > 0.0 else "on")
				"turret": text = "Reload the Scare Gun"
				"charge": text = "IT'S LIT. RUN!"
			long = "" if t["kind"] == "charge" else ("pick it up" if t["kind"] in ["lure", "turret"] else "Pick up the %s" % GD.TRAPS[t["kind"]]["name"])
		"revive":
			long = "Revive %s" % Net.player_name(target["arg"]) if v["pack"]["medikit"] > 0 else ""
			text = "" if long != "" else "You need a medikit to revive %s" % Net.player_name(target["arg"])
	target["text"] = text
	target["long"] = long


func _use_button(delta: float) -> void:
	hold = 0.0
	if Input.is_action_just_pressed("use"):
		_use_on = target.duplicate()
		_use_t = 0.0001
		_use_done = false
		_tick = 0.0
		if not _use_on.is_empty() and _use_on["long"] == "":
			_tap(_use_on)
			_use_done = true
	elif Input.is_action_pressed("use") and _use_t > 0.0 and not _use_done:
		_use_t += delta
		if target.is_empty() or _use_on.is_empty() or target["kind"] != _use_on["kind"] or target["arg"] != _use_on["arg"]:
			_use_t = 0.0
			return
		match _use_on["kind"]:
			"door":
				if _use_t > 0.3:
					hold = clampf(game.st["door_hp"] / GD.DOOR_HP, 0.02, 1.0)
					_tick -= delta
					if _tick <= 0.0 and game.st["door_hp"] < GD.DOOR_HP:
						_tick = 0.25
						game.do("fix")
			"car":
				if _use_t > 0.3:
					var i: Dictionary = game.st["cars"][_use_on["arg"]]
					hold = clampf(i["hp"] / float(V.stat(i["kind"], i["ups"])["hp"]), 0.02, 1.0)
					_tick -= delta
					if _tick <= 0.0 and hold < 0.995:
						_tick = V.FIX_EVERY
						game.do("carfix", _use_on["arg"])
			"build":
				if _use_t > 0.3:
					var pr := GD.project(_use_on["arg"])
					hold = clampf(float(game.st["built"].get(_use_on["arg"], 0)) / float(pr["cost"]), 0.02, 1.0)
					_tick -= delta
					if _tick <= 0.0:
						_tick = 0.2
						game.do("build", _use_on["arg"])
			"boot":
				hold = clampf((_use_t - 0.2) / 0.9, 0.0, 1.0)
				if hold >= 1.0:
					game.do("carfuel", _use_on["arg"])
					_use_done = true
			"trap":
				hold = clampf((_use_t - 0.2) / 0.6, 0.0, 1.0)
				if hold >= 1.0:
					game.do("untrap", _use_on["arg"])
					_use_done = true
			"revive":
				hold = clampf(_use_t / GD.REVIVE_TIME, 0.0, 1.0)
				if hold >= 1.0:
					game.do("revive", _use_on["arg"])
					_use_done = true
	elif Input.is_action_just_released("use"):
		if _use_t > 0.0 and _use_t < 0.3 and not _use_done and not _use_on.is_empty() and _use_on["text"] != "":
			_tap(_use_on)
		_use_t = 0.0


func _tap(u: Dictionary) -> void:
	if u["text"] == "" or u["kind"] == "trap" and game.traps.has(u["arg"]) and game.traps[u["arg"]]["kind"] == "charge":
		return
	match u["kind"]:
		"gun": take_gun(u["arg"])
		"ammo": refill()
		"bench":
			game.do("bench")
			game.hud.open_bench()
		"trade":
			game.do("hail", u["arg"])
			if game.foes.has(u["arg"]) and not game.foes[u["arg"]].flags & 64:
				game.hud.open_trade(u["arg"])
		"car":
			if game.st["cars"][u["arg"]]["run"]:
				game.do("ride", u["arg"])
			else:
				game.hud.note("It won't start. Hold E to fix it with scrap.", false)
		"intel":
			if game.my()["pack"]["intel"] > 0:
				game.do("intel")
			else:
				game.hud.open_intel()
		"revive", "build": game.hud.note(u["text"], false)
		_: game.do(u["kind"], u["arg"])


# ---------------------------------------------------------------- how you feel
func _feelings(delta: float, v: Dictionary) -> void:
	_cough -= delta
	if v.get("sick", false) and not v["dead"] and _cough <= 0.0:
		_cough = randf_range(1.6, 3.2)
		Sfx.play2d("cough")
		_shake = maxf(_shake, 0.4)
	_heart -= delta
	if not v["dead"] and v["hp"] < 35.0 and _heart <= 0.0:
		_heart = lerpf(0.65, 1.1, v["hp"] / 35.0)
		Sfx.play2d("heart")


func on_hurt(dmg: float, _from: Vector3) -> void:
	hurt_v = minf(1.0, hurt_v + 0.25 + dmg * 0.02)
	_shake = minf(1.5, _shake + 0.3 + dmg * 0.03)
	Sfx.play2d("hurt", -2.0)
	blood = minf(1.0, blood + dmg * 0.02)


## Is their torch shining? (The host asks, for the pale ones.)
func torch_on() -> bool:
	return (light_on and battery > 0.0) if mine else _flags & 4 != 0


## The way they're looking.
func aim_dir() -> Vector3:
	var y := yaw
	var x := pitch
	if not mine and _net.size() == NET_SIZE:
		y = _net[3]
		x = _net[4]
	return Vector3(-sin(y) * cos(x), sin(x), -cos(y) * cos(x))


func shake(x: float) -> void:
	_shake = maxf(_shake, x)


# ---------------------------------------------------------------- over the network
func to_net() -> PackedFloat32Array:
	if not mine:
		return _net if _net.size() == NET_SIZE else PackedFloat32Array([global_position.x, global_position.y, global_position.z, 0, 0, 0, 0, 0, 0])
	var f := (1 if crouched else 0) | (4 if light_on and battery > 0.0 else 0) | (8 if _fired > 0.15 else 0) | (16 if not is_on_floor() else 0)
	return PackedFloat32Array([global_position.x, global_position.y, global_position.z, yaw, pitch, moving.x, moving.z, f, GD.GUN_ORDER.find(gun())])


func apply_net(a: PackedFloat32Array, at: int) -> void:
	_net = a.slice(at, at + NET_SIZE)
	if global_position.distance_to(Vector3(_net[0], _net[1], _net[2])) > 6.0:
		global_position = Vector3(_net[0], _net[1], _net[2])
	_flags = int(_net[7])
	_gun = int(_net[8])
	moving = Vector3(_net[5], 0, _net[6])


func _show_other(delta: float) -> void:
	var v: Dictionary = game.vit.get(id, {})
	if _net.size() == NET_SIZE and riding != 0:
		yaw = lerp_angle(yaw, _net[3], clampf(delta * 14.0, 0.0, 1.0))
		_aim_pitch = lerpf(_aim_pitch, _net[4], clampf(delta * 14.0, 0.0, 1.0))
	elif _net.size() == NET_SIZE:
		var want := Vector3(_net[0], _net[1], _net[2]) + moving * 0.06
		global_position = global_position.lerp(want, clampf(delta * 14.0, 0.0, 1.0))
		yaw = lerp_angle(yaw, _net[3], clampf(delta * 14.0, 0.0, 1.0))
		_aim_pitch = lerpf(_aim_pitch, _net[4], clampf(delta * 14.0, 0.0, 1.0))
	_shot_t -= delta
	rotation.y = yaw
	_torch.rotation.x = _aim_pitch
	_torch.visible = _flags & 4 != 0 and not v.get("dead", false)
	People.set_mask(model, v.get("on", false))
	var lv := moving.rotated(Vector3.UP, -yaw)
	if riding != 0:
		model.visible = game.cars[riding].seat_open(seat) and torn_shown != 2
		lv = Vector3.ZERO
	elif torn_shown != 2:
		model.visible = true
	if is_instance_valid(death) and death.doll != null:      # (it has them: death.gd shows the body)
		model.visible = false
	People.animate(model, {"speed": moving.length() if riding == 0 else 0.0, "move": Vector2(lv.x, -lv.z), "aim_pitch": _aim_pitch, "sprint": moving.length() > GD.WALK + 1.0,
		"air": _flags & 16 != 0 or riding != 0, "firing": _shot_t > 0.0, "dead": v.get("dead", false), "weapon": {"pistol": "smg", "revolver": "smg", "crossbow": "rifle", "flamer": "lmg", "plasma": "rifle"}.get(GD.GUN_ORDER[_gun], GD.GUN_ORDER[_gun]) if _gun >= 0 and _gun < GD.GUN_ORDER.size() else "rifle"}, delta)
	model.position.y = -0.35 if _flags & 1 else 0.0


## Somebody else fired: their flash, streak and bang.
func show_shot(to: Vector3, g: String) -> void:
	if mine:
		return
	_shot_t = 0.15
	var mz := People.muzzle(model)
	if not GD.GUNS.has(g):
		return
	if g == "flamer":
		game.fx.flame(mz, to)
		Sfx.play3d("whoosh", mz)
		return
	var quiet: bool = _d(g).get("quiet", false)
	if g != "crossbow":
		game.fx.shot(mz, to, PLASMA if g == "plasma" else Color(1.0, 0.8, 0.45), not quiet)
	Sfx.play3d(_d(g)["sound"] if not quiet or g == "crossbow" else "hushed", mz)


func set_hot(on: bool) -> void:
	if model and on != hot:
		hot = on
		Kit.set_hot(model, on)
