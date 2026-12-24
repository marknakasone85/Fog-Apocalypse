extends Node3D
## Blood and guts (Settings.gore turns all of it off): splashes, pools, people torn open or ripped apart with their
## insides coming out, and the dead left lying in the buildings. Only for show: every computer makes its own.

const K := preload("res://scripts/battle/models_mats.gd")
const Soldier := preload("res://scripts/battle/models_soldier.gd")
const People := preload("res://scripts/game/people.gd")
const Kit := preload("res://scripts/game/kit.gd")

const RED := Color(0.3, 0.012, 0.01)
const DRY := Color(0.11, 0.022, 0.014)
const BLACK := Color(0.07, 0.012, 0.015)         # what the monsters bleed
const MAX_SPLATS := 90
const MAX_BODIES := 9
const MAX_BEASTS := 12
const Model := preload("res://scripts/game/monster_model.gd")
const GD_ := preload("res://scripts/data/game_data.gd")
const FLESH := Color(0.4, 0.03, 0.03)
const BONE := Color(0.78, 0.72, 0.58)

static var _parts := {}
static var _splat_tex: Array = []
static var _pool_tex: Texture2D
static var _wet: Texture2D
static var _gut_mat: StandardMaterial3D
static var _hole: StandardMaterial3D

var _splats: Array = []
var _bodies: Array = []         # [Node3D, key]
var _beasts: Array = []         # dead monsters


## Bodies stop moving after a while (nothing left to work out).
func _process(delta: float) -> void:
	for b: Node3D in _bodies + _beasts:
		var age: float = b.get_meta("age", 0.0) + delta
		b.set_meta("age", age)
		if age > 7.0 and not b.has_meta("still"):
			b.set_meta("still", true)
			for c in b.get_children():
				if c is RigidBody3D:
					(c as RigidBody3D).freeze = true


# ---------------------------------------------------------------- blood
## A burst of drops, and splashes where they land. dir: which way it flies. amount 0.2 (a graze) .. 3 (torn apart)
func blood(at: Vector3, dir: Vector3, amount: float, c := RED) -> void:
	if not Settings.gore:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = clampi(int(16.0 * amount), 5, 70)
	p.lifetime = 0.9
	p.direction = (dir + Vector3(0, 0.5, 0)).normalized()
	p.spread = 34.0 + 16.0 * amount
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.2 + 1.6 * amount
	p.gravity = Vector3(0, -11.0, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2 + 0.4 * amount
	var q := SphereMesh.new()
	q.radius = 0.028
	q.height = 0.075
	q.radial_segments = 6
	q.rings = 3
	p.mesh = q
	p.material_override = _drop_mat(c)
	add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
	var space := get_world_3d().direct_space_state
	for i in clampi(int(1.0 + amount * 2.5), 1, 9):
		var d := (dir.normalized() * 1.2 + Vector3(randf_range(-1, 1), randf_range(-1.6, 0.35), randf_range(-1, 1)) * (0.5 + 0.35 * amount)).normalized()
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + d * (2.0 + amount), 1))
		if r.is_empty():
			r = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + d, at + d + Vector3(0, -3.0, 0), 1))
		if not r.is_empty():
			splat(r["position"], r["normal"], randf_range(0.35, 0.75) * (0.7 + 0.4 * amount), c)


func splat(at: Vector3, n: Vector3, size: float, c := RED, parent: Node3D = null) -> Decal:
	_textures()
	return _decal(_splat_tex[randi() % _splat_tex.size()], at, n, size, c, parent)


## A pool that spreads.
func pool(at: Vector3, size: float, c := RED, grow := 6.0, parent: Node3D = null) -> void:
	_textures()
	var d := _decal(_pool_tex, at + Vector3(0, 0.1, 0), Vector3.UP, size, c, parent)
	if grow > 0.0:
		var full := d.size
		d.size = Vector3(0.2, full.y, 0.2)
		var tw := create_tween()
		tw.tween_property(d, "size", full, grow).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _decal(tex: Texture2D, at: Vector3, n: Vector3, size: float, c: Color, parent: Node3D) -> Decal:
	var d := Decal.new()
	d.texture_albedo = tex
	d.texture_orm = _wet
	d.modulate = c
	d.size = Vector3(size, 0.5, size)
	d.cull_mask = 1
	d.upper_fade = 0.1
	d.lower_fade = 0.1
	d.normal_fade = 0.35
	d.distance_fade_enabled = true
	d.distance_fade_begin = 26.0
	d.distance_fade_length = 8.0
	(parent if parent else self).add_child(d)
	var x := n.cross(Vector3(0.13, 0.4, 0.91)).normalized()
	d.global_transform = Transform3D(Basis(x, n, x.cross(n)).rotated(n, randf() * TAU), at)
	if parent == null:
		_splats.append(d)
		if _splats.size() > MAX_SPLATS:
			(_splats.pop_front() as Node).queue_free()
	return d


static func _drop_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c * 1.25
	m.roughness = 0.2
	return m


## Splash and pool pictures, painted in code.
static func _textures() -> void:
	if _pool_tex:
		return
	var rng := RandomNumberGenerator.new()
	for k in 4:
		rng.seed = 90 + k
		var blobs: Array = [[Vector2(64, 64), rng.randf_range(13.0, 22.0)]]
		for i in 34:
			var a := rng.randf() * TAU
			var far := rng.randf_range(10.0, 56.0)
			blobs.append([Vector2(64, 64) + Vector2(cos(a), sin(a)) * far, rng.randf_range(1.2, 8.5) * (1.1 - far / 64.0) + 0.7])
		_splat_tex.append(_paint(blobs, 0.8))
	rng.seed = 5
	var big: Array = [[Vector2(64, 64), 38.0]]
	for i in 13:
		var a := TAU * i / 13.0 + rng.randf_range(-0.2, 0.2)
		big.append([Vector2(64, 64) + Vector2(cos(a), sin(a)) * rng.randf_range(28.0, 42.0), rng.randf_range(9.0, 17.0)])
	_pool_tex = _paint(big, 1.0)
	var o := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	o.fill(Color(1.0, 0.16, 0.0))
	_wet = ImageTexture.create_from_image(o)


static func _paint(blobs: Array, strength: float) -> Texture2D:
	var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var f := 0.0
			for b: Array in blobs:
				var d: float = (b[0] as Vector2).distance_squared_to(Vector2(x, y)) / (b[1] * b[1])
				if d < 4.0:
					f += maxf(0.0, 1.0 - d * 0.5)
			var a := smoothstep(0.42, 0.6, f) * strength
			im.set_pixel(x, y, Color(1, 1, 1, a) if f < 1.6 else Color(0.75, 0.75, 0.75, a))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


# ---------------------------------------------------------------- bodies
## Somebody killed by something with claws. style 1: torn open, the insides spill out. style 2: ripped apart.
## who: {"id": soldier model, "camo", "team"}. Returns the body (free it to clear it up). key: so it can be found again.
func tear(at: Vector3, yaw: float, style: int, who: Dictionary, key := "", with_model := false) -> Node3D:
	if not Settings.gore:
		return null
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	root.rotation.y = yaw
	root.set_meta("key", key)
	_bodies.append(root)
	if _bodies.size() > MAX_BODIES:
		_forget(_bodies[0])
	var floor_y := _floor(at)
	pool(Vector3(at.x, floor_y, at.z), 2.6 if style == 2 else 1.9, RED, 7.0, root)
	blood(at + Vector3(0, 1.0, 0), Vector3.UP, 3.0 if style == 2 else 1.8)
	Sfx.play3d("rip", at + Vector3.UP, 2.0)
	if style == 2:
		var up := _piece(root, "upper", who, Vector3(0, 1.05, 0), 5.0)
		var low := _piece(root, "lower", who, Vector3(0, 0.95, 0), 1.6)
		for e: Array in [["armL", Vector3(-0.25, 1.4, 0)], ["armR", Vector3(0.25, 1.4, 0)], ["leg", Vector3(0.12, 0.9, 0)]]:
			_piece(root, e[0], who, e[1], 4.0)
		for i in 2:
			var g := Guts.new()
			root.add_child(g)
			g.start(up, Vector3(0.03 * i, 0.02, -0.03), low if i == 0 else null, Vector3(0, 0.08, 0), floor_y, 30 if i == 0 else 20)
		for i in 7:
			_chunk(root, at + Vector3(0, 1.1, 0))
	else:
		if with_model:
			var m := People.build(who["id"], who["team"], who["camo"])
			root.add_child(m)
			for i in 8:
				People.animate(m, {"speed": 0.0, "dead": true, "weapon": "rifle"}, 0.12)
			m.position.y = 0.0
		var belly := Node3D.new()
		root.add_child(belly)
		belly.position = Vector3(0, 0.3, 0.0)
		_wound(belly, who)
		for i in 2:
			var g := Guts.new()
			root.add_child(g)
			g.start(belly, Vector3(0.04 - 0.08 * i, 0.06, 0.02 * i), null, Vector3.ZERO, floor_y, 26 - 6 * i)
	return root


## A dead monster. style 1: it drops where it stood, shot full of holes. style 2: torn apart: head and limbs come
## off and its insides come out. It stays there (the oldest go when there are more than MAX_BEASTS).
func beast(kind: String, at: Vector3, yaw: float, style: int) -> void:
	if not Settings.gore:
		return
	var size: float = {"stalker": 1.0, "crawler": 0.6, "brute": 1.7, "shade": 1.1, "howler": 0.9, "spitter": 0.9}.get(kind, 1.0)
	var frame: String = GD_.FRAME.get(kind, kind)
	var root := Node3D.new()
	add_child(root)
	var floor_y := _floor(at)
	root.global_position = Vector3(at.x, floor_y, at.z)
	root.rotation.y = yaw
	_beasts.append(root)
	if _beasts.size() > MAX_BEASTS:
		(_beasts.pop_front() as Node3D).queue_free()
	var m := Model.build(kind)
	root.add_child(m)
	Model.animate(m, {"speed": 0.0, "mood": "calm", "attack": 0.0, "stun": false, "melt": 1.0}, 0.0)       # (eyes out)
	var p: Dictionary = m.get_meta("parts")
	pool(root.global_position, (2.5 if style == 2 else 1.7) * size, BLACK, 7.0, root)
	blood(at + Vector3(0, 0.9 * size, 0), Vector3.UP, (3.0 if style == 2 else 1.6) * size, BLACK)
	Sfx.play3d("rip" if style == 2 else "squelch", at + Vector3.UP, 2.0 if style == 2 else 0.0)
	# limp
	for lr: String in ["L", "R"]:
		var s := -1.0 if lr == "L" else 1.0
		if p.has("arm" + lr):
			# (flat: it's going to lie on its back or its face, so nothing sticks up in the air)
			(p["arm" + lr] as Node3D).rotation = Vector3(randf_range(-0.1, 0.12), 0, s * randf_range(0.3, 1.4))
			(p["fore" + lr] as Node3D).rotation = Vector3(randf_range(-0.1, 0.2), 0, s * randf_range(-0.6, 0.3))
			(p["leg" + lr] as Node3D).rotation = Vector3(randf_range(-0.06, 0.06), 0, s * randf_range(0.05, 0.45))
			(p["shin" + lr] as Node3D).rotation = Vector3(0, 0, s * randf_range(-0.5, 0.2))
	if p.has("spine"):
		(p["spine"] as Node3D).rotation = Vector3(0, randf_range(-0.2, 0.2), randf_range(-0.25, 0.25))
	for i in 4:
		if p.has("leg%d" % i):
			(p["leg%d" % i] as Node3D).rotation = Vector3(randf_range(-0.9, 0.9), 0, randf_range(-0.5, 0.5))
	(p["head"] as Node3D).rotation = Vector3(randf_range(-0.4, 0.4), randf_range(-0.8, 0.8), randf_range(-0.5, 0.5))
	var chest: Node3D = p.get("spine", p["hips"])
	# holes in it
	for i in (5 if style == 2 else 3):
		var hole := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = randf_range(0.035, 0.07) * size
		sm.height = sm.radius * 1.3
		sm.radial_segments = 8
		sm.rings = 4
		hole.mesh = sm
		hole.material_override = _hole_mat()
		hole.scale = Vector3(1.0, 1.3, 0.3)
		chest.add_child(hole)
		hole.position = Vector3(randf_range(-0.14, 0.14), randf_range(0.15, 0.7), -randf_range(0.12, 0.2)) * size if frame != "crawler" \
			else Vector3(randf_range(-0.15, 0.15), 0.16, randf_range(-0.3, 0.3))
	if style == 2:
		var off: Array = ["head", "armL", "armR", "legL"] if frame != "crawler" else ["head", "leg0", "leg3"]
		if frame == "brute":
			off = ["head", "armR", "legL"]
		for key: String in off:
			if p.has(key):
				_rip_off(root, p[key], size)
		for i in 2:
			var g := Guts.new()
			root.add_child(g)
			g.start(chest, Vector3(0.05 * i - 0.02, 0.3 * size if frame != "crawler" else 0.05, -0.12 * size), null, Vector3.ZERO, floor_y, 28 - 8 * i)
		for i in 4:
			_chunk(root, at + Vector3(0, 0.9 * size, 0))
	elif randf() < 0.4 and frame != "crawler":
		var g := Guts.new()
		root.add_child(g)
		g.start(chest, Vector3(0, 0.3 * size, -0.14 * size), null, Vector3.ZERO, floor_y, 20)
	# and down it goes: onto its back or its face (the crawler rolls over)
	var tw: Tween = root.create_tween()          # (the body's own: it stops if the body is cleared away)
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if frame == "crawler":
		var side := -1.0 if randf() < 0.5 else 1.0
		tw.tween_property(m, "rotation:z", side * 1.45, 0.35)
		tw.parallel().tween_property(m, "position:y", -0.3, 0.35)
	else:
		var back := randf() < 0.6
		tw.tween_property(m, "rotation:x", 1.5 if back else -1.5, 0.5)
		tw.parallel().tween_property(m, "position:y", (0.2 if back else 0.24) * size, 0.5)
	tw.tween_callback(Sfx.play3d.bind("thud", root.global_position, -6.0 + 4.0 * size, 1.3 / size))      # (no lambda: nothing to outlive)


static func _hole_mat() -> StandardMaterial3D:
	if _hole == null:
		_hole = StandardMaterial3D.new()
		_hole.albedo_color = Color(0.16, 0.015, 0.02)
		_hole.roughness = 0.25
	return _hole


## Tear a joint (and everything hanging from it) off a monster and throw it.
func _rip_off(root: Node3D, j: Node3D, size: float) -> void:
	var was := j.global_transform
	var stump_at := j.position
	var parent := j.get_parent() as Node3D
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = 6.0 * size
	rb.linear_damp = 0.4
	rb.angular_damp = 1.5
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.13 * size
	cs.shape = sh
	rb.add_child(cs)
	root.add_child(rb)
	rb.global_transform = was.orthonormalized()
	parent.remove_child(j)
	rb.add_child(j)
	j.transform = Transform3D.IDENTITY
	rb.linear_velocity = Vector3(randf_range(-1, 1), randf_range(0.5, 1.0), randf_range(-1, 1)) * 4.5
	rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 6.0
	for e: Array in [[parent, stump_at], [rb, Vector3.ZERO]]:           # wet ends, on the body and on the piece
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.075 * size
		sm.height = 0.11 * size
		sm.radial_segments = 8
		sm.rings = 4
		mi.mesh = sm
		mi.material_override = gut_material()
		(e[0] as Node3D).add_child(mi)
		mi.position = e[1]


## Clear one body up (they were revived, or it's old).
func clear_body(key: String) -> void:
	for b: Node3D in _bodies.duplicate():
		if b.get_meta("key") == key:
			_forget(b)


func _forget(b: Node3D) -> void:
	_bodies.erase(b)
	b.queue_free()


func _floor(at: Vector3) -> float:
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.8, 0), at + Vector3(0, -4.0, 0), 1))
	return (r["position"] as Vector3).y if not r.is_empty() else at.y


func _piece(root: Node3D, part: String, who: Dictionary, at: Vector3, speed: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = 8.0
	rb.linear_damp = 0.4
	rb.angular_damp = 1.5
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	var dim: Array = {"upper": [0.17, 0.72, 0.3], "lower": [0.15, 0.95, -0.4], "armL": [0.06, 0.6, -0.28], "armR": [0.06, 0.6, -0.28], "leg": [0.08, 0.9, -0.42]}[part]
	sh.radius = dim[0]
	sh.height = dim[1]
	cs.shape = sh
	cs.position.y = dim[2]
	rb.add_child(cs)
	rb.add_child(_mesh(part, who))
	root.add_child(rb)
	rb.position = at
	rb.linear_velocity = Vector3(randf_range(-1, 1), randf_range(0.35, 0.9), randf_range(-1, 1)) * speed
	rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * speed * 1.6
	return rb


func _chunk(root: Node3D, at: Vector3) -> void:
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.angular_damp = 2.0
	rb.linear_damp = 0.5
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.05
	cs.shape = sh
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = randf_range(0.035, 0.085)
	s.height = s.radius * randf_range(1.2, 2.2)
	s.radial_segments = 8
	s.rings = 4
	mi.mesh = s
	mi.material_override = gut_material()
	rb.add_child(mi)
	root.add_child(rb)
	rb.global_position = at
	rb.linear_velocity = Vector3(randf_range(-3, 3), randf_range(1.5, 5), randf_range(-3, 3))


func _wound(n: Node3D, _who: Dictionary) -> void:
	var b := K.MB.new()
	b.dirt = 0.0
	b.raw(FLESH, 0.18)
	b.sphere(Vector3(0, 0.02, 0), 0.15, 12, 6, Vector3(0.85, 0.35, 1.25))
	b.raw(FLESH * 0.5, 0.15)
	b.sphere(Vector3(0, 0.05, 0), 0.1, 10, 5, Vector3(0.8, 0.3, 1.2))
	b.raw(BONE, 0.5)
	for i in 4:
		for s: float in [-1.0, 1.0]:
			b.cyl(Vector3(s * 0.1, 0.03, -0.2 - i * 0.045), Vector3(s * 0.035, 0.1, -0.19 - i * 0.045), 0.009, 5)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit("wound")
	mi.mesh.surface_set_material(0, Kit.material())
	n.add_child(mi)


## One part of a person, with a wet red end where it came off.
static func _mesh(part: String, who: Dictionary) -> MeshInstance3D:
	var key := "%s|%s" % [part, who["id"]]
	if not _parts.has(key):
		var b := K.MB.new()
		var id: String = who["id"]
		match part:
			"upper":
				Soldier.torso(b, id)
				b.push_at(Vector3(0, 0.5, 0))
				Soldier.head(b, id)
				b.pop()
				_stump(b, Vector3(0, 0.0, 0), -1.0, 0.15, 0.1)
				b.raw(BONE, 0.5)
				for i in 4:                              # the backbone hangs out
					b.sphere(Vector3(0.005 * i, -0.05 - i * 0.045, 0.05), 0.028, 7, 4)
				for s: float in [-1.0, 1.0]:
					b.cyl(Vector3(s * 0.1, 0.02, -0.03), Vector3(s * 0.12, -0.08, -0.05), 0.011, 5, true, 0.004)
			"lower":
				Soldier.pelvis(b, id)
				_stump(b, Vector3(0, 0.1, 0), 1.0, 0.15, 0.1)
				b.push_at(Vector3(-0.1, -0.03, 0))
				_leg(b, id, -1.0)
				b.pop()
				_stump(b, Vector3(0.1, -0.05, 0), -1.0, 0.075, 0.08)
			"leg":
				_leg(b, id, 1.0)
				_stump(b, Vector3(0, 0.04, 0), 1.0, 0.08, 0.085)
			_:
				var s := -1.0 if part == "armL" else 1.0
				Soldier.upper_arm(b, id, s)
				b.push_at(Vector3(0, -0.3, 0))
				Soldier.forearm(b, id)
				b.pop()
				_stump(b, Vector3(0, 0.03, 0), 1.0, 0.055, 0.055)
		_parts[key] = b.commit(key)
	var mi := MeshInstance3D.new()
	mi.mesh = _parts[key]
	var kinds: PackedStringArray = mi.mesh.get_meta("kinds", PackedStringArray())
	for i in kinds.size():
		mi.set_surface_override_material(i, K.for_kind(kinds[i], who["camo"], who["team"], "soldier"))
	return mi


static func _leg(b, id: String, side: float) -> void:
	Soldier.thigh(b, id, side)
	b.push_at(Vector3(0, -0.43, 0), Basis(Vector3.RIGHT, -0.3))
	Soldier.shin(b, id)
	b.push_at(Vector3(0, -0.41, 0))
	Soldier.boot(b, id)
	b.pop()
	b.pop()


static func _stump(b, at: Vector3, up: float, rx: float, rz: float) -> void:
	b.dirt = 0.0
	b.raw(FLESH, 0.15)
	b.sphere(at, 1.0, 12, 6, Vector3(rx * 1.04, 0.045, rz * 1.04))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rx * 1000.0)
	for i in 11:                                         # ragged strips of skin and cloth
		var a := TAU * i / 11.0
		var p := at + Vector3(cos(a) * rx, 0, sin(a) * rz)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.022
		var tip := p + Vector3(rng.randf_range(-0.02, 0.02), up * rng.randf_range(0.03, 0.1), rng.randf_range(-0.02, 0.02))
		b.raw(FLESH * rng.randf_range(0.5, 1.1), 0.25)
		b.tri(p - side, p + side, tip, Vector3(cos(a), 0, sin(a)))
		b.tri(p - side, p + side, tip, -Vector3(cos(a), 0, sin(a)))
	b.raw(BONE, 0.45)
	b.cyl(at, at + Vector3(0, up * 0.07, 0), minf(rx, rz) * 0.28, 8)


static func gut_material() -> StandardMaterial3D:
	if _gut_mat == null:
		_gut_mat = StandardMaterial3D.new()
		_gut_mat.albedo_color = Color(0.46, 0.1, 0.1)
		_gut_mat.roughness = 0.18
		_gut_mat.metallic_specular = 0.8
		_gut_mat.vertex_color_use_as_albedo = true
		_gut_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _gut_mat


# ---------------------------------------------------------------- the dead in the buildings
## Somebody who didn't make it, long ago. Built once, doesn't move. Part of the world, so the same for everybody.
static func old_body(parent: Node3D, at: Vector3, yaw: float, sd: int) -> void:
	_textures()
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	root.visible = Settings.gore
	root.add_to_group("gore")
	root.add_to_group("old_dead")          # (buried once people are back: rebuild.gd)
	parent.add_child(root)
	var who := {"id": ["assault", "scout", "engineer"][sd % 3], "camo": ["grey", "jungle", "desert"][sd % 3], "team": -1}
	for e: Array in [["upper", Vector3(0, 0.13, -0.35), Vector3(-1.5, 0.2, 0)], ["lower", Vector3(0.15, 0.14, 0.55), Vector3(1.45, 0.3, 0)], ["armL", Vector3(-0.8, 0.06, -0.5), Vector3(1.5, 1.2, 0)],
			["leg", Vector3(0.95, 0.09, 0.4), Vector3(1.5, -0.9, 0)]]:
		var m := _mesh(e[0], who)
		m.position = e[1]
		m.rotation = (e[2] as Vector3) + Vector3(0, rng.randf_range(-0.3, 0.3), 0)
		root.add_child(m)
	var pts := PackedVector3Array()
	var p := Vector3(0, 0.12, -0.2)
	var a := rng.randf() * TAU
	for i in 34:
		pts.append(p)
		a += rng.randf_range(-1.0, 1.15)
		p = Vector3(p.x + cos(a) * 0.08, 0.035 + 0.03 * rng.randf(), p.z + sin(a) * 0.08 + 0.012)
	var g := MeshInstance3D.new()
	g.mesh = tube(pts, 0.026)
	g.material_override = gut_material()
	root.add_child(g)
	for i in 5:
		var d := Decal.new()
		d.texture_albedo = _pool_tex if i == 0 else _splat_tex[i % 4]
		d.modulate = DRY
		var s := 2.8 if i == 0 else rng.randf_range(0.8, 1.7)
		d.size = Vector3(s, 0.6, s)
		d.position = Vector3.ZERO if i == 0 else Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6))
		d.rotation.y = rng.randf() * TAU
		d.distance_fade_enabled = true
		d.distance_fade_begin = 24.0
		d.distance_fade_length = 8.0
		root.add_child(d)


## A wet, lumpy tube through these points.
static func tube(pts: PackedVector3Array, r: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var sides := 6
	var last := pts.size() - 1
	var side := Vector3.RIGHT
	for i in pts.size():
		var t := (pts[mini(i + 1, last)] - pts[maxi(i - 1, 0)])
		t = t.normalized() if t.length_squared() > 1e-8 else Vector3.UP
		side = (side - t * side.dot(t))
		side = side.normalized() if side.length_squared() > 1e-5 else t.cross(Vector3(0.3, 0.8, 0.52)).normalized()
		var up := t.cross(side)
		var rr := r * (0.82 + 0.3 * absf(sin(i * 1.35))) * (0.5 if i == 0 or i == last else 1.0)
		var shade := 0.75 + 0.35 * absf(sin(i * 0.8 + 1.0))
		for k in sides:
			var a := TAU * k / sides
			var d := side * cos(a) + up * sin(a)
			v.append(pts[i] + d * rr)
			n.append(d)
			c.append(Color(shade, shade * 0.92, shade * 0.9))
		if i > 0:
			var b0 := (i - 1) * sides
			for k in sides:
				var k2 := (k + 1) % sides
				for q: int in [b0 + k, b0 + sides + k, b0 + k2, b0 + k2, b0 + sides + k, b0 + sides + k2]:
					idx.append(q)
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v
	ar[Mesh.ARRAY_NORMAL] = n
	ar[Mesh.ARRAY_COLOR] = c
	ar[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	return m


## Intestines: a rope of points that falls, drags and settles, held at one end (or both) by the body.
class Guts extends MeshInstance3D:
	const SEG := 0.075
	var p := PackedVector3Array()
	var o := PackedVector3Array()
	var a: Node3D
	var a_at := Vector3.ZERO
	var b: Node3D
	var b_at := Vector3.ZERO
	var ground := 0.0
	var t := 0.0
	var r := 0.027

	func start(from: Node3D, from_at: Vector3, to: Node3D, to_at: Vector3, floor_y: float, count: int) -> void:
		top_level = true
		global_transform = Transform3D.IDENTITY
		material_override = load("res://scripts/game/gore.gd").gut_material()
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a = from
		a_at = from_at
		b = to
		b_at = to_at
		ground = floor_y + r
		var at := a.global_transform * a_at
		var throw := Vector3(randf_range(-1, 1), 0.9, randf_range(-1, 1)) * 0.035
		for i in count:
			var q := at + Vector3(randf_range(-0.05, 0.05), randf_range(-0.03, 0.05), randf_range(-0.05, 0.05))
			p.append(q)
			o.append(q - throw * (0.4 + float(i) / count))

	func _process(delta: float) -> void:
		t += delta
		if not is_instance_valid(a):
			set_process(false)
			return
		var n := p.size()
		if b and is_instance_valid(b) and (a.global_transform * a_at).distance_to(b.global_transform * b_at) > SEG * n * 0.95:
			b = null                                  # it snaps
		var g := Vector3(0, -9.0, 0) * minf(delta, 0.033) * minf(delta, 0.033)
		for i in n:
			var v := (p[i] - o[i]) * 0.97
			if p[i].y <= ground + 0.002:
				v.x *= 0.6
				v.z *= 0.6
			o[i] = p[i]
			p[i] += v + g
		for k in 5:
			p[0] = a.global_transform * a_at
			if b and is_instance_valid(b):
				p[n - 1] = b.global_transform * b_at
			for i in n - 1:
				var d := p[i + 1] - p[i]
				var l := d.length()
				if l > SEG:
					var f := d * ((l - SEG) / l) * 0.5
					p[i] += f
					p[i + 1] -= f
			for i in range(0, n - 3, 2):              # it's fat: it can't fold through itself
				var d := p[i + 3] - p[i]
				var l := d.length()
				if l < r * 2.2 and l > 0.0001:
					p[i + 3] += d / l * (r * 2.2 - l) * 0.5
			for i in n:
				p[i].y = maxf(p[i].y, ground)
		mesh = load("res://scripts/game/gore.gd").tube(p, r)
		if t > 5.0:
			set_process(false)
