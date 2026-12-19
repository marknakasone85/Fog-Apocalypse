extends RefCounted
## The things in the fog, built from simple shapes and moved by swinging their joints.
##   stalker: very tall and thin, arms down to its knees, a head with nothing on it but two eyes and a mouth
##   crawler: low and quick on four high-kneed legs
##   brute: wide as a door, with fists like boulders
## Their eyes say how they feel: white = calm, orange = getting angry, red = run.

const Kit := preload("res://scripts/game/kit.gd")
const EYES := {"calm": Color(0.85, 0.92, 1.0), "warn": Color(1.0, 0.45, 0.05), "angry": Color(1.0, 0.04, 0.02), "scared": Color(0.35, 0.6, 1.0)}

static var _meshes := {}


static func build(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var p := {"kind": kind, "t": randf() * 10.0, "phase": randf() * TAU, "eye": null}
	match kind:
		"stalker": _stalker(root, p)
		"crawler": _crawler(root, p)
		_: _brute(root, p)
	root.set_meta("parts", p)
	return root


static func _joint(parent: Node3D, n: String, at: Vector3) -> Node3D:
	var j := Node3D.new()
	j.name = n
	j.position = at
	parent.add_child(j)
	return j


static func _part(parent: Node3D, key: String, make: Callable) -> void:
	if not _meshes.has(key):
		var b := Kit.MM.MB.new()
		b.dirt = 0.0
		make.call(b)
		var m := b.commit(key)
		for i in m.get_surface_count():
			m.surface_set_material(i, Kit.creature_material())
		_meshes[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[key]
	parent.add_child(mi)


static func _hide(b, c: Color, rough := 0.85) -> void:
	b.raw(c, rough)
	b.col.a = 0.7


static func _eyes(head: Node3D, p: Dictionary, at: Array, r: float) -> void:
	var m := Kit.eye_material()
	for q: Vector3 in at:
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 10
		s.rings = 5
		mi.mesh = s
		mi.material_override = m
		mi.set_meta("eye", true)
		mi.position = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(mi)
	p["eye"] = m


static func _claws(b, at: Vector3, length: float, n: int, spread: float) -> void:
	b.raw(Color(0.06, 0.05, 0.045), 0.35)
	for i in n:
		var x := (i - (n - 1) * 0.5) * spread
		b.cyl(at + Vector3(x, 0, 0), at + Vector3(x * 1.5, -length, -length * 0.25), 0.016, 5, false, 0.002)


# ---------------------------------------------------------------- the three of them
static func _stalker(root: Node3D, p: Dictionary) -> void:
	var c := Color(0.25, 0.23, 0.2)
	var hips := _joint(root, "Hips", Vector3(0, 1.18, 0))
	_part(hips, "st_hips", func(b) -> void:
		_hide(b, c)
		b.sphere(Vector3.ZERO, 0.16, 10, 6, Vector3(1.0, 0.8, 0.8)))
	var spine := _joint(hips, "Spine", Vector3(0, 0.06, 0))
	_part(spine, "st_spine", func(b) -> void:
		_hide(b, c)
		b.cyl(Vector3.ZERO, Vector3(0, 0.36, -0.03), 0.06, 10, false, 0.1)
		b.sphere(Vector3(0, 0.56, -0.04), 0.22, 12, 8, Vector3(0.95, 1.25, 0.62))
		b.raw(Color(0.2, 0.19, 0.17), 0.5)
		for i in 5:                                # ribs and a knobbly back
			b.sphere(Vector3(0, 0.2 + i * 0.13, 0.13 + 0.03 * sin(i)), 0.035, 6, 4)
			for s: float in [-1.0, 1.0]:
				b.cyl(Vector3(s * 0.04, 0.4 + i * 0.065, -0.2), Vector3(s * 0.2, 0.43 + i * 0.065, -0.07), 0.013, 5, false)
		_hide(b, c)
		b.cyl(Vector3(0, 0.72, -0.05), Vector3(0, 0.92, -0.13), 0.06, 8, false, 0.05))
	var head := _joint(spine, "Head", Vector3(0, 0.94, -0.15))
	_part(head, "st_head", func(b) -> void:
		_hide(b, c.lightened(0.06), 0.8)
		b.sphere(Vector3(0, 0.12, 0.02), 0.15, 12, 8, Vector3(0.68, 1.3, 1.25))
		b.raw(Color(0.02, 0.01, 0.01), 0.3)
		b.sphere(Vector3(0, -0.02, -0.1), 0.07, 10, 6, Vector3(0.9, 1.5, 0.6))
		b.raw(Color(0.62, 0.58, 0.46), 0.4)
		for i in 6:
			b.cyl(Vector3(-0.045 + i * 0.018, 0.045, -0.142), Vector3(-0.045 + i * 0.018, 0.012, -0.15), 0.006, 4, false, 0.001)
			b.cyl(Vector3(-0.045 + i * 0.018, -0.05, -0.135), Vector3(-0.045 + i * 0.018, -0.02, -0.15), 0.006, 4, false, 0.001))
	_eyes(head, p, [Vector3(-0.055, 0.14, -0.135), Vector3(0.055, 0.14, -0.135)], 0.021)
	for s: float in [-1.0, 1.0]:
		var lr := "L" if s < 0.0 else "R"
		var arm := _joint(spine, "Arm" + lr, Vector3(s * 0.25, 0.68, -0.04))
		_part(arm, "st_arm", func(b) -> void:
			_hide(b, c)
			b.sphere(Vector3.ZERO, 0.055, 8, 5)
			b.cyl(Vector3.ZERO, Vector3(0, -0.62, 0), 0.045, 8, false, 0.028))
		var fore := _joint(arm, "Fore", Vector3(0, -0.62, 0))
		_part(fore, "st_fore", func(b) -> void:
			_hide(b, c)
			b.sphere(Vector3.ZERO, 0.033, 7, 4)
			b.cyl(Vector3.ZERO, Vector3(0, -0.62, -0.02), 0.034, 8, false, 0.022)
			b.sphere(Vector3(0, -0.66, -0.02), 0.06, 8, 5, Vector3(1.0, 1.2, 0.6))
			_claws(b, Vector3(0, -0.7, -0.02), 0.34, 4, 0.034))
		p["arm" + lr] = arm
		p["fore" + lr] = fore
		var leg := _joint(hips, "Leg" + lr, Vector3(s * 0.11, -0.04, 0))
		_part(leg, "st_leg", func(b) -> void:
			_hide(b, c)
			b.cyl(Vector3.ZERO, Vector3(0, -0.56, 0), 0.06, 8, false, 0.034))
		var shin := _joint(leg, "Shin", Vector3(0, -0.56, 0))
		_part(shin, "st_shin", func(b) -> void:
			_hide(b, c)
			b.sphere(Vector3.ZERO, 0.042, 7, 4)
			b.cyl(Vector3.ZERO, Vector3(0, -0.52, 0.02), 0.038, 8, false, 0.024)
			b.sphere(Vector3(0, -0.55, -0.06), 0.06, 8, 4, Vector3(0.9, 0.5, 2.0)))
		p["leg" + lr] = leg
		p["shin" + lr] = shin
	p["hips"] = hips
	p["spine"] = spine
	p["head"] = head
	p["hip_y"] = 1.18


static func _crawler(root: Node3D, p: Dictionary) -> void:
	var c := Color(0.2, 0.16, 0.14)
	var hips := _joint(root, "Hips", Vector3(0, 0.52, 0))
	_part(hips, "cr_body", func(b) -> void:
		_hide(b, c)
		b.sphere(Vector3(0, 0.02, 0.28), 0.22, 12, 7, Vector3(1.0, 0.85, 1.5))
		b.sphere(Vector3(0, 0.05, -0.22), 0.2, 12, 7, Vector3(1.15, 0.85, 1.2))
		b.raw(Color(0.5, 0.42, 0.3), 0.5)
		for i in 7:
			b.cyl(Vector3(0, 0.2 + 0.02 * sin(i), -0.35 + i * 0.14), Vector3(0, 0.31 - 0.012 * i, -0.31 + i * 0.14), 0.022, 5, false, 0.003))
	var head := _joint(hips, "Head", Vector3(0, 0.08, -0.46))
	_part(head, "cr_head", func(b) -> void:
		_hide(b, c.lightened(0.06), 0.8)
		b.sphere(Vector3(0, 0, -0.06), 0.14, 10, 6, Vector3(1.0, 0.8, 1.3))
		b.raw(Color(0.25, 0.03, 0.02), 0.3)
		b.sphere(Vector3(0, -0.07, -0.14), 0.08, 8, 5, Vector3(1.0, 0.5, 1.2))
		b.raw(Color(0.65, 0.6, 0.48), 0.4)
		for i in 7:
			var x := (i - 3) * 0.026
			b.cyl(Vector3(x, -0.035, -0.22 + absf(x) * 0.6), Vector3(x, -0.105, -0.23 + absf(x) * 0.6), 0.01, 4, false, 0.001))
	_eyes(head, p, [Vector3(-0.07, 0.05, -0.2), Vector3(0.07, 0.05, -0.2), Vector3(-0.1, 0.0, -0.17), Vector3(0.1, 0.0, -0.17)], 0.018)
	var i := 0
	for z: float in [-0.28, 0.34]:
		for s: float in [-1.0, 1.0]:
			var leg := _joint(hips, "Leg%d" % i, Vector3(s * 0.17, 0.02, z))
			_part(leg, "cr_leg%d" % int(s), func(b) -> void:
				_hide(b, c)
				b.cyl(Vector3.ZERO, Vector3(s * 0.3, 0.26, 0), 0.055, 7, false, 0.04)
				b.sphere(Vector3(s * 0.3, 0.26, 0), 0.045, 7, 4)
				b.cyl(Vector3(s * 0.3, 0.26, 0), Vector3(s * 0.42, -0.5, 0), 0.038, 7, false, 0.014)
				b.raw(Color(0.06, 0.05, 0.045), 0.35)
				b.cyl(Vector3(s * 0.42, -0.46, 0), Vector3(s * 0.43, -0.54, -0.1), 0.014, 5, false, 0.002))
			p["leg%d" % i] = leg
			i += 1
	p["hips"] = hips
	p["head"] = head
	p["hip_y"] = 0.52


static func _brute(root: Node3D, p: Dictionary) -> void:
	var c := Color(0.3, 0.27, 0.23)
	var hips := _joint(root, "Hips", Vector3(0, 1.15, 0))
	_part(hips, "br_hips", func(b) -> void:
		_hide(b, c)
		b.sphere(Vector3.ZERO, 0.42, 12, 7, Vector3(1.05, 0.8, 0.85)))
	var spine := _joint(hips, "Spine", Vector3(0, 0.15, 0))
	_part(spine, "br_spine", func(b) -> void:
		_hide(b, c)
		b.sphere(Vector3(0, 0.25, -0.02), 0.5, 14, 8, Vector3(1.0, 0.95, 0.85))
		b.sphere(Vector3(0, 0.82, -0.06), 0.68, 16, 9, Vector3(1.2, 0.82, 0.82))
		b.raw(Color(0.42, 0.38, 0.3), 0.8)
		b.col.a = 0.1
		for i in 9:                                # plates of bone over the shoulders
			var a := PI * i / 8.0
			b.push_at(Vector3(cos(a) * 0.72, 1.12 + sin(a) * 0.2, 0.16), Basis(Vector3.BACK, a - PI * 0.5) * Basis(Vector3.RIGHT, 0.5))
			b.bbox(Vector3.ZERO, Vector3(0.2, 0.1, 0.34), 0.035)
			b.pop())
	var head := _joint(spine, "Head", Vector3(0, 1.16, -0.48))
	_part(head, "br_head", func(b) -> void:
		_hide(b, c.lightened(0.04), 0.8)
		b.sphere(Vector3(0, 0, -0.04), 0.22, 12, 7, Vector3(1.0, 0.95, 1.1))
		b.raw(Color(0.14, 0.02, 0.015), 0.3)
		b.sphere(Vector3(0, -0.1, -0.18), 0.13, 10, 6, Vector3(1.1, 0.55, 0.8))
		b.raw(Color(0.66, 0.6, 0.46), 0.4)
		for s: float in [-1.0, 1.0]:
			b.cyl(Vector3(s * 0.11, -0.15, -0.22), Vector3(s * 0.14, 0.03, -0.3), 0.03, 6, false, 0.004)
			b.cyl(Vector3(s * 0.05, -0.15, -0.26), Vector3(s * 0.05, -0.05, -0.3), 0.018, 5, false, 0.003))
	_eyes(head, p, [Vector3(-0.09, 0.06, -0.24), Vector3(0.09, 0.06, -0.24)], 0.03)
	for s: float in [-1.0, 1.0]:
		var lr := "L" if s < 0.0 else "R"
		var arm := _joint(spine, "Arm" + lr, Vector3(s * 0.8, 0.95, -0.08))
		_part(arm, "br_arm", func(b) -> void:
			_hide(b, c)
			b.sphere(Vector3(0, -0.04, 0), 0.28, 10, 6)
			b.cyl(Vector3.ZERO, Vector3(0, -0.72, 0), 0.22, 10, false, 0.17))
		var fore := _joint(arm, "Fore", Vector3(0, -0.72, 0))
		_part(fore, "br_fore", func(b) -> void:
			_hide(b, c)
			b.sphere(Vector3.ZERO, 0.19, 9, 5)
			b.cyl(Vector3.ZERO, Vector3(0, -0.62, 0), 0.2, 10, false, 0.23)
			b.sphere(Vector3(0, -0.78, 0), 0.3, 10, 6, Vector3(1.0, 1.0, 0.95))
			_claws(b, Vector3(0, -0.95, -0.1), 0.2, 3, 0.14))
		p["arm" + lr] = arm
		p["fore" + lr] = fore
		var leg := _joint(hips, "Leg" + lr, Vector3(s * 0.27, -0.12, 0))
		_part(leg, "br_leg", func(b) -> void:
			_hide(b, c)
			b.cyl(Vector3.ZERO, Vector3(0, -0.52, 0), 0.25, 10, false, 0.18))
		var shin := _joint(leg, "Shin", Vector3(0, -0.52, 0))
		_part(shin, "br_shin", func(b) -> void:
			_hide(b, c)
			b.sphere(Vector3.ZERO, 0.18, 8, 5)
			b.cyl(Vector3.ZERO, Vector3(0, -0.44, 0), 0.17, 10, false, 0.19)
			b.sphere(Vector3(0, -0.46, -0.08), 0.2, 10, 5, Vector3(1.0, 0.4, 1.4)))
		p["leg" + lr] = leg
		p["shin" + lr] = shin
	p["hips"] = hips
	p["spine"] = spine
	p["head"] = head
	p["hip_y"] = 1.15


# ---------------------------------------------------------------- moving
## st: speed (m/s), mood ("calm" "warn" "angry" "scared"), attack (0..1 through a swing, 0 = none), stun, melt (0..1)
static func animate(m: Node3D, st: Dictionary, delta: float) -> void:
	var p: Dictionary = m.get_meta("parts")
	p["t"] += delta
	var t: float = p["t"]
	var speed: float = st["speed"]
	var mood: String = st["mood"]
	var angry := mood == "angry" or mood == "scared"
	var atk: float = st["attack"]
	var swing := sin(clampf(atk, 0.0, 1.0) * PI)
	var shake := Vector3(sin(t * 61.0), sin(t * 73.0), sin(t * 67.0)) * 0.09 if st["stun"] else Vector3.ZERO
	var em: ShaderMaterial = p["eye"]
	em.set_shader_parameter("col", EYES[mood])
	em.set_shader_parameter("power", (1.0 if mood == "calm" else 1.5 + 0.4 * sin(t * 9.0)) * (1.0 - st["melt"]))
	var hips: Node3D = p["hips"]
	var head: Node3D = p["head"]
	var mv := clampf(speed / 1.2, 0.0, 1.0)
	match p["kind"]:
		"crawler":
			p["phase"] = fmod(p["phase"] + delta * (2.0 + speed * 2.6), TAU)
			var ph: float = p["phase"]
			for i in 4:
				var leg: Node3D = p["leg%d" % i]
				var q := ph + (0.0 if i == 0 or i == 3 else PI)
				leg.rotation = Vector3(0.55 * sin(q) * mv, 0, 0)
				leg.position.y = 0.02 + maxf(0.0, cos(q)) * 0.12 * mv
			hips.position = Vector3(0, p["hip_y"] + 0.05 * absf(sin(ph)) * mv + 0.02 * sin(t * 2.0) + 0.25 * swing, -0.35 * swing)
			hips.rotation = Vector3(0.35 * swing, 0.08 * sin(ph) * mv, 0) + shake
			head.rotation = Vector3(-0.4 * swing + 0.1 * sin(t * 1.3), 0.5 * sin(t * 0.9) * (1.0 - mv), 0.2 * sin(t * 2.1))
		"brute":
			p["phase"] = fmod(p["phase"] + delta * (1.0 + speed * 1.35), TAU)
			_biped(p, mv, 0.42, 0.18, speed)
			var sp: Node3D = p["spine"]
			sp.rotation = Vector3(-0.22 - 0.1 * mv - 0.35 * swing + 0.03 * sin(t * 1.4), 0.1 * sin(p["phase"]) * mv, 0) + shake
			for lr: String in ["L", "R"]:
				var s := -1.0 if lr == "L" else 1.0
				(p["arm" + lr] as Node3D).rotation = Vector3(0.35 * sin(p["phase"]) * mv * s + 2.5 * swing + 0.15, 0, s * (0.22 + 0.2 * swing))
				(p["fore" + lr] as Node3D).rotation = Vector3(0.35 + 0.5 * swing, 0, 0)
			head.rotation = Vector3(0.2 + 0.2 * swing, 0.35 * sin(t * 0.6) * (1.0 - mv), 0)
		_:
			p["phase"] = fmod(p["phase"] + delta * (0.8 + speed * 1.55), TAU)
			_biped(p, mv, 0.55 if angry else 0.4, 0.0, speed)
			var sp: Node3D = p["spine"]
			sp.rotation = Vector3(-(0.5 if angry else 0.16) - 0.2 * swing + 0.03 * sin(t * 1.1), 0.12 * sin(p["phase"]) * mv, 0.05 * sin(t * 0.7)) + shake
			for lr: String in ["L", "R"]:
				var s := -1.0 if lr == "L" else 1.0
				var reach := 0.9 if angry else 0.1
				var sw := swing if (lr == "R") == (fmod(t, 2.0) < 1.0) or atk <= 0.0 else swing * 0.4
				(p["arm" + lr] as Node3D).rotation = Vector3(reach + 0.4 * sin(p["phase"]) * mv * s + 1.7 * sw, 0, s * (0.1 + 0.15 * float(angry)))
				(p["fore" + lr] as Node3D).rotation = Vector3(0.25 + 0.5 * float(angry) - 0.6 * sw, 0, 0)
			# calm ones tilt their heads and stare
			head.rotation = Vector3(0.35 if angry else 0.1, 0.3 * sin(t * 0.5) * (1.0 - mv), (0.45 * sin(t * 0.33)) if not angry else 0.1 * sin(t * 17.0))


static func _biped(p: Dictionary, mv: float, stride: float, splay: float, speed: float) -> void:
	var ph: float = p["phase"]
	var amp := stride * mv * clampf(0.6 + speed * 0.12, 0.6, 1.4)
	for lr: String in ["L", "R"]:
		var s := -1.0 if lr == "L" else 1.0
		var q := ph if lr == "L" else ph + PI
		(p["leg" + lr] as Node3D).rotation = Vector3(amp * sin(q) + 0.12, 0, s * splay * 0.4)
		(p["shin" + lr] as Node3D).rotation = Vector3(-0.2 - maxf(0.0, cos(q)) * amp * 1.5, 0, 0)
	(p["hips"] as Node3D).position = Vector3(0, p["hip_y"] - 0.04 * amp + 0.05 * absf(sin(ph)) * mv, 0)


static func set_melt(n: Node, v: float) -> void:
	if n is MeshInstance3D and not n.has_meta("eye"):
		(n as MeshInstance3D).set_instance_shader_parameter("melt", v)
	for c in n.get_children():
		set_melt(c, v)
