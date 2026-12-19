extends "res://scripts/game/foe.gd"
## The Mother: the thing they all come from. She can't leave her nest. She slams the ground (a red ring shows where),
## spits, and screams: that brings more of them, but it opens her ribs, and then you can shoot her heart.

enum { SLEEP, AWAKE, OPEN, DYING }
const Cave := preload("res://scripts/game/cave.gd")
const MModel := preload("res://scripts/game/monster_model.gd")

var slam_t := 4.0
var scream_t := 11.0
var open_t := 0.0
var die_t := 0.0
var arm := 0
var slam_show := 0.0
var _parts := {}
var _open := 0.0
var _heart: Area3D
var _away := 0.0
var _shake := 0.0


func _init() -> void:
	set_physics_process(false)


func start(g: Node, id: int, at: Vector3, is_puppet: bool) -> void:
	radius = 2.3
	height = 5.2
	max_hp = GD.MOTHER["hp"] * (1.0 + 0.45 * (maxi(1, g.vit.size()) - 1)) * {"easy": 0.6, "normal": 1.0, "hard": 1.35}[Net.cfg["difficulty"]]
	hp = max_hp
	setup(g, id, "mother", at, is_puppet)
	yaw = atan2(-1.0, -1.0)                       # she looks at the way in
	model = Node3D.new()
	add_child(model)
	_build()
	_heart = Area3D.new()
	_heart.name = "Heart"
	_heart.collision_layer = 0
	_heart.collision_mask = 0
	_heart.monitoring = false
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.75
	cs.shape = sh
	_heart.add_child(cs)
	model.add_child(_heart)
	_heart.position = Vector3(0, 2.15, -2.15)


func _build() -> void:
	var hide := func(b, c: Color, rough := 0.6) -> void:
		b.dirt = 0.0
		b.raw(c, rough)
		b.col.a = 0.7
	var c := Color(0.3, 0.17, 0.14)
	var add := func(parent: Node3D, n: String, at: Vector3, make: Callable) -> Node3D:
		var j := Node3D.new()
		j.position = at
		parent.add_child(j)
		var b := Kit.MM.MB.new()
		make.call(b)
		var mi := MeshInstance3D.new()
		mi.mesh = b.commit(n)
		for i in mi.mesh.get_surface_count():
			mi.mesh.surface_set_material(i, Kit.creature_material())
		j.add_child(mi)
		_parts[n] = j
		return j
	var body: Node3D = add.call(model, "body", Vector3.ZERO, func(b) -> void:
		hide.call(b, c)
		b.sphere(Vector3(0, 1.0, 0.9), 2.6, 18, 10, Vector3(1.15, 0.75, 1.1))
		b.sphere(Vector3(0, 2.5, 0.2), 1.75, 18, 10, Vector3(1.05, 1.1, 0.95))
		for i in 16:                                  # lumps and half-grown things
			var a := TAU * i / 16.0
			b.sphere(Vector3(cos(a) * 2.5, 0.5 + 0.7 * absf(sin(i * 2.1)), 0.9 + sin(a) * 2.4), 0.4 + 0.22 * absf(sin(i * 1.7)), 9, 5)
		b.raw(Color(0.12, 0.01, 0.01), 0.2)
		b.sphere(Vector3(0, 2.15, -1.25), 0.85, 14, 8, Vector3(0.9, 1.15, 0.5))          # the hole in her chest
		b.raw(Color(0.62, 0.56, 0.42), 0.5)
		for i in 8:
			b.cyl(Vector3(0, 1.5 + i * 0.4, 1.75 - 0.1 * i), Vector3(0, 1.9 + i * 0.45, 2.5 - 0.16 * i), 0.12, 6, false, 0.01))
	add.call(body, "heart", Vector3(0, 2.15, -1.55), func(b) -> void:
		b.dirt = 0.0
		b.raw(Color(0.95, 0.14, 0.06), 0.2, 0.0, 0.5)
		b.sphere(Vector3.ZERO, 0.5, 14, 8, Vector3(0.9, 1.15, 0.8))
		b.raw(Color(0.4, 0.02, 0.02), 0.2, 0.0, 0.1)
		for i in 5:
			b.cyl(Vector3(0.1 * (i - 2), 0.4, 0), Vector3(0.25 * (i - 2), 1.0, 0.2), 0.07, 6))
	for s: float in [-1.0, 1.0]:
		add.call(body, "ribs" + ("L" if s < 0.0 else "R"), Vector3(s * 0.95, 2.15, -1.2), func(b) -> void:
			hide.call(b, c * 1.1)
			b.sphere(Vector3(-s * 0.35, 0, -0.35), 0.75, 12, 7, Vector3(0.75, 1.45, 0.35))
			b.raw(Color(0.66, 0.6, 0.46), 0.5)
			for i in 6:
				var y := -0.8 + i * 0.32
				b.cyl(Vector3(0, y, 0), Vector3(-s * 0.5, y - 0.05, -0.6), 0.07, 6, false, 0.06)
				b.cyl(Vector3(-s * 0.5, y - 0.05, -0.6), Vector3(-s * 0.98, y - 0.12, -0.55), 0.06, 6, false, 0.008))
	var head: Node3D = add.call(body, "head", Vector3(0, 4.1, -0.7), func(b) -> void:
		hide.call(b, c.lightened(0.05))
		b.sphere(Vector3(0, 0.25, 0.1), 0.95, 16, 9, Vector3(0.95, 0.95, 1.2))
		b.raw(Color(0.16, 0.012, 0.01), 0.2)
		b.sphere(Vector3(0, -0.12, -0.75), 0.62, 14, 8, Vector3(1.05, 0.95, 0.75))
		b.raw(Color(0.72, 0.66, 0.5), 0.35)
		for ring in 2:
			for i in 14:
				var a := TAU * i / 14.0 + ring * 0.2
				var r := 0.6 - ring * 0.16
				var q := Vector3(cos(a) * r, -0.12 + sin(a) * r * 0.9, -1.02 - ring * 0.06)
				b.cyl(q, q + Vector3(-cos(a) * 0.2, -sin(a) * 0.2, -0.16), 0.045, 5, false, 0.003)
		b.raw(Color(0.45, 0.38, 0.28), 0.6)
		for i in 9:
			var a := PI * i / 8.0
			b.cyl(Vector3(cos(a) * 0.75, 0.6 + sin(a) * 0.4, 0.2), Vector3(cos(a) * 1.35, 1.0 + sin(a) * 0.95, 0.55), 0.11, 6, false, 0.01))
	MModel._eyes(head, _parts, [Vector3(-0.42, 0.5, -0.78), Vector3(0.42, 0.5, -0.78), Vector3(-0.66, 0.24, -0.62), Vector3(0.66, 0.24, -0.62), Vector3(-0.2, 0.74, -0.7), Vector3(0.2, 0.74, -0.7)], 0.085)
	for i in 4:
		var s := -1.0 if i % 2 == 0 else 1.0
		var up: Node3D = add.call(body, "arm%d" % i, Vector3(s * (1.6 if i < 2 else 1.9), 3.2 if i < 2 else 1.9, -0.4 if i < 2 else 0.1), func(b) -> void:
			hide.call(b, c)
			b.sphere(Vector3.ZERO, 0.45, 10, 6)
			b.cyl(Vector3.ZERO, Vector3(s * 1.1, 1.3, -0.5), 0.34, 10, false, 0.24)
			b.sphere(Vector3(s * 1.1, 1.3, -0.5), 0.27, 9, 5))
		add.call(up, "fore%d" % i, Vector3(s * 1.1, 1.3, -0.5), func(b) -> void:
			hide.call(b, c)
			b.cyl(Vector3.ZERO, Vector3(s * 0.7, -1.9, -1.3), 0.25, 10, false, 0.15)
			b.raw(Color(0.5, 0.44, 0.33), 0.4)
			b.cyl(Vector3(s * 0.7, -1.85, -1.25), Vector3(s * 0.85, -3.5, -1.75), 0.17, 8, false, 0.01))
	var l := OmniLight3D.new()
	l.name = "Glow"
	l.light_color = Color(1.0, 0.18, 0.08)
	l.omni_range = 11.0
	l.position = Vector3(0, 2.2, -2.8)
	body.add_child(l)
	_parts["light"] = l


# ---------------------------------------------------------------- thinking (host)
func think(delta: float) -> void:
	t += delta
	slam_show = maxf(0.0, slam_show - delta)
	flags = (1 if slam_show > 0.0 else 0) | (arm << 4)
	if mode == DYING:
		die_t += delta
		if int(die_t * 3.0) != int((die_t - delta) * 3.0):
			game.tell("blood", [global_position + Vector3(randf_range(-2, 2), randf_range(1, 4.5), randf_range(-2, 1)), Vector3(randf_range(-1, 1), 1, randf_range(-1, 1)), 3.0, false])
			game.sound("rip", global_position + Vector3(0, 3, 0), 2.0, 0.7)
		if die_t > 4.2:
			game.mother_dead(self)
		return
	var p: Node3D = game.nearest_person(global_position, 27.0)
	if p == null or not Cave.inside(p.global_position):
		_away += delta
		if _away > 6.0:
			mode = SLEEP
			hp = minf(max_hp, hp + max_hp * 0.006 * delta)       # leave her alone and she heals
		return
	_away = 0.0
	if mode == SLEEP:
		mode = AWAKE
		slam_t = 3.0
		scream_t = 9.0
		game.sound("mother", global_position + Vector3(0, 4, 0), 3.0)
		game.tell("msg", ["THE MOTHER", "bad"])
	var wild := hp < max_hp * 0.5
	slam_t -= delta
	scream_t -= delta
	if mode == OPEN:
		open_t -= delta
		if open_t <= 0.0:
			mode = AWAKE
	elif scream_t <= 0.0:
		scream_t = 13.0 if wild else 17.0
		mode = OPEN
		open_t = 6.0
		slam_t = maxf(slam_t, 3.0)
		game.sound("mother", global_position + Vector3(0, 4, 0), 4.0, 1.15)
		game.mother_calls(3 if wild else 2)
		return
	if slam_t <= 0.0:
		slam_t = randf_range(2.0, 2.9) if wild else randf_range(3.0, 4.2)
		arm = randi() % 4
		slam_show = 1.1
		var who: Array = game.people().filter(func(q: Node3D) -> bool: return Cave.inside(q.global_position) and q.global_position.distance_to(global_position) < 27.0)
		who.shuffle()
		for i in mini(who.size(), 3 if wild else 2):
			var q: Node3D = who[i]
			var at: Vector3 = q.global_position + q.moving * 0.55
			if q.global_position.distance_to(global_position) < 15.0:
				game.danger(at, GD.MOTHER["slam_r"], 1.1, GD.MOTHER["slam"], "slam")
			else:
				game.danger(at, 1.8, 1.25, GD.MOTHER["spit"], "spit")
		if wild and who.size() > 0:
			game.danger(who[0].global_position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), GD.MOTHER["slam_r"], 1.35, GD.MOTHER["slam"], "slam")


func take_hit(dmg: float, _scare: float, _from: Vector3, _by: int, _rip := 0) -> void:
	if mode == DYING:
		return
	hp -= dmg * 0.5
	_hit()


## Hit in the open heart. (Knowing about it is worth more: the last piece of intel.)
func hit_heart(dmg: float) -> void:
	if mode == OPEN:
		hp -= dmg * (3.0 if game.intel_step() >= 3 else 1.8)
		_hit()


func _hit() -> void:
	if mode == SLEEP:
		_away = 0.0
	if hp <= 0.0 and mode != DYING:
		mode = DYING
		die_t = 0.0
		collision_layer = 0
		game.sound("mother", global_position + Vector3(0, 4, 0), 5.0, 0.75)
		game.tell("msg", ["SHE'S DYING!", "good"])


# ---------------------------------------------------------------- showing her
func show_me(delta: float) -> void:
	if puppet:
		t += delta
		global_position = _net_pos
		arm = (flags >> 4) & 3
		if mode == DYING:
			die_t += delta
	model.rotation.y = yaw
	var wake := 0.35 if mode == SLEEP else 1.0
	_open = move_toward(_open, 1.0 if mode == OPEN or mode == DYING else 0.0, delta * 2.2)
	_heart.collision_layer = 4 if _open > 0.5 and mode == OPEN else 0
	var b: Node3D = _parts["body"]
	var shake := Vector3(sin(t * 47.0), sin(t * 59.0), sin(t * 53.0)) * (0.07 if mode == DYING else 0.0)
	var sink := clampf(die_t / 4.0, 0.0, 1.0) if mode == DYING else 0.0
	b.scale = Vector3(1.0 + 0.02 * sin(t * 1.6) + 0.25 * sink, 1.0 - 0.025 * sin(t * 1.6) - 0.5 * sink, 1.0 + 0.02 * sin(t * 1.6) + 0.25 * sink)
	b.rotation = Vector3(-0.08 * sin(t * 0.8) * wake, 0.14 * sin(t * 0.6) * wake, 0) + shake
	(_parts["ribsL"] as Node3D).rotation.y = -1.5 * _open
	(_parts["ribsR"] as Node3D).rotation.y = 1.5 * _open
	var beat := 1.0 + 0.16 * pow(maxf(0.0, sin(t * (7.0 if mode == OPEN else 2.4))), 4.0)
	(_parts["heart"] as Node3D).scale = Vector3.ONE * beat
	var h: Node3D = _parts["head"]
	h.rotation = Vector3(0.45 * _open - 0.25 * (1.0 - wake), 0.35 * sin(t * 0.7) * wake, 0.16 * sin(t * 1.1) * wake) + shake * 2.0
	for i in 4:
		var s := -1.0 if i % 2 == 0 else 1.0
		var u: Node3D = _parts["arm%d" % i]
		var f: Node3D = _parts["fore%d" % i]
		var hit := 0.0
		if flags & 1 and arm == i:
			hit = 1.0
		u.set_meta("h", move_toward(u.get_meta("h", 0.0), hit, delta * (2.2 if hit > 0.0 else 4.5)))
		var k: float = u.get_meta("h")
		u.rotation = Vector3(0.14 * sin(t * 1.3 + i * 1.7) * wake + 1.1 * k, 0.2 * sin(t * 0.9 + i) * wake, s * (0.1 * sin(t * 1.1 + i * 2.0) - 0.25 * k)) + shake
		f.rotation = Vector3(0.12 * sin(t * 1.7 + i) * wake + 0.7 * k - 0.4 * (1.0 - wake), 0, 0)
	var em: ShaderMaterial = _parts["eye"]
	em.set_shader_parameter("col", Color(1.0, 0.05, 0.02) if mode != SLEEP else Color(0.5, 0.1, 0.05))
	em.set_shader_parameter("power", 0.5 if mode == SLEEP else 1.6 - sink * 1.6)
	(_parts["light"] as OmniLight3D).light_energy = (0.4 + 2.8 * _open * beat) * (1.0 - sink)
	_shake -= delta
	if _shake <= 0.0 and mode != DYING:
		_shake = randf_range(4.0, 9.0)
		Sfx.play3d("growl", eye_pos(), 3.0, 0.45)
