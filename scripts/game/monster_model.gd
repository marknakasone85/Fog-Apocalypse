extends RefCounted
## The things in the fog, built from simple shapes and moved by swinging their joints.
##   stalker: very tall and thin, arms down to its knees, a head with nothing on it but two eyes and a mouth
##   crawler: low and quick on four high-kneed legs
##   brute: wide as a door, with fists like boulders
## Their eyes say how they feel: white = calm, orange = getting angry, red = run.

const Kit := preload("res://scripts/game/kit.gd")
## The newer ones are built on the old bodies:
##   shade (the Pale One): a stalker stretched thin, bone white, with holes where its eyes should be
##   howler: a stooped stalker whose jaw hangs open over a throat like a bag
##   spitter: a crawler half as big again, with a swollen green sack on its back
const FRAME := {"shade": "stalker", "howler": "stalker", "spitter": "crawler"}
const EYES := {"calm": Color(0.85, 0.92, 1.0), "warn": Color(1.0, 0.45, 0.05), "angry": Color(1.0, 0.04, 0.02), "scared": Color(0.35, 0.6, 1.0)}

static var _meshes := {}


static func build(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	# kind: the body it's built on (how it moves); look: which monster it is
	var p := {"kind": FRAME.get(kind, kind), "look": kind, "t": randf() * 10.0, "phase": randf() * TAU, "eye": null}
	match p["kind"]:
		"stalker": _stalker(root, p, kind)
		"crawler": _crawler(root, p, kind)
		_: _brute(root, p)
	root.scale = {"shade": Vector3(0.88, 1.12, 0.88), "howler": Vector3(1.0, 0.88, 1.0), "spitter": Vector3(1.5, 1.5, 1.5)}.get(kind, Vector3.ONE)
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
static func _stalker(root: Node3D, p: Dictionary, look := "stalker") -> void:
	var c: Color = {"shade": Color(0.78, 0.77, 0.72), "howler": Color(0.3, 0.19, 0.16)}.get(look, Color(0.25, 0.23, 0.2))
	var k: String = {"shade": "sh", "howler": "ho"}.get(look, "st")
	var hips := _joint(root, "Hips", Vector3(0, 1.18, 0))
	_part(hips, k + "_hips", func(b) -> void:
		_hide(b, c)
		b.sphere(Vector3.ZERO, 0.16, 10, 6, Vector3(1.0, 0.8, 0.8)))
	var spine := _joint(hips, "Spine", Vector3(0, 0.06, 0))
	_part(spine, k + "_spine", func(b) -> void:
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
	_part(head, k + "_head", func(b) -> void:
		_hide(b, c.lightened(0.06), 0.8)
		b.sphere(Vector3(0, 0.12, 0.02), 0.15, 12, 8, Vector3(0.68, 1.3, 1.25))
		if look == "shade":                        # no mouth, no eyes: two deep holes and a slit
			b.raw(Color(0.01, 0.01, 0.01), 0.9)
			for sx: float in [-1.0, 1.0]:
				b.sphere(Vector3(sx * 0.052, 0.16, -0.13), 0.04, 8, 5, Vector3(1.0, 1.6, 0.5))
			b.sphere(Vector3(0, -0.01, -0.125), 0.03, 8, 5, Vector3(0.5, 2.6, 0.5))
			return
		b.raw(Color(0.02, 0.01, 0.01), 0.3)
		if look == "howler":                       # the jaw hangs open, over a throat like a bag
			b.sphere(Vector3(0, -0.1, -0.1), 0.1, 10, 6, Vector3(0.95, 2.0, 0.7))
			b.raw(Color(0.52, 0.22, 0.2), 0.4)
			b.sphere(Vector3(0, -0.3, 0.0), 0.15, 10, 7, Vector3(1.0, 1.25, 1.0))
		else:
			b.sphere(Vector3(0, -0.02, -0.1), 0.07, 10, 6, Vector3(0.9, 1.5, 0.6))
		b.raw(Color(0.62, 0.58, 0.46), 0.4)
		for i in 6:
			b.cyl(Vector3(-0.045 + i * 0.018, 0.045, -0.142), Vector3(-0.045 + i * 0.018, 0.012, -0.15), 0.006, 4, false, 0.001)
			b.cyl(Vector3(-0.045 + i * 0.018, -0.05, -0.135), Vector3(-0.045 + i * 0.018, -0.02, -0.15), 0.006, 4, false, 0.001))
	_eyes(head, p, [Vector3(-0.055, 0.14, -0.135), Vector3(0.055, 0.14, -0.135)], 0.021 if look != "shade" else 0.002)
	for s: float in [-1.0, 1.0]:
		var lr := "L" if s < 0.0 else "R"
		var arm := _joint(spine, "Arm" + lr, Vector3(s * 0.25, 0.68, -0.04))
		_part(arm, k + "_arm", func(b) -> void:
			_hide(b, c)
			b.sphere(Vector3.ZERO, 0.055, 8, 5)
			b.cyl(Vector3.ZERO, Vector3(0, -0.62, 0), 0.045, 8, false, 0.028))
		var fore := _joint(arm, "Fore", Vector3(0, -0.62, 0))
		_part(fore, k + "_fore", func(b) -> void:
			_hide(b, c)
			b.sphere(Vector3.ZERO, 0.033, 7, 4)
			b.cyl(Vector3.ZERO, Vector3(0, -0.62, -0.02), 0.034, 8, false, 0.022)
			b.sphere(Vector3(0, -0.66, -0.02), 0.06, 8, 5, Vector3(1.0, 1.2, 0.6))
			_claws(b, Vector3(0, -0.7, -0.02), 0.34 if look != "shade" else 0.6, 4, 0.034))
		p["arm" + lr] = arm
		p["fore" + lr] = fore
		var leg := _joint(hips, "Leg" + lr, Vector3(s * 0.11, -0.04, 0))
		_part(leg, k + "_leg", func(b) -> void:
			_hide(b, c)
			b.cyl(Vector3.ZERO, Vector3(0, -0.56, 0), 0.06, 8, false, 0.034))
		var shin := _joint(leg, "Shin", Vector3(0, -0.56, 0))
		_part(shin, k + "_shin", func(b) -> void:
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


static func _crawler(root: Node3D, p: Dictionary, look := "crawler") -> void:
	var c: Color = Color(0.2, 0.16, 0.14) if look == "crawler" else Color(0.2, 0.25, 0.13)
	var k: String = "cr" if look == "crawler" else "sp"
	var hips := _joint(root, "Hips", Vector3(0, 0.52, 0))
	_part(hips, k + "_body", func(b) -> void:
		_hide(b, c)
		b.sphere(Vector3(0, 0.02, 0.28), 0.22, 12, 7, Vector3(1.0, 0.85, 1.5))
		b.sphere(Vector3(0, 0.05, -0.22), 0.2, 12, 7, Vector3(1.15, 0.85, 1.2))
		b.raw(Color(0.5, 0.42, 0.3), 0.5)
		for i in 7:
			b.cyl(Vector3(0, 0.2 + 0.02 * sin(i), -0.35 + i * 0.14), Vector3(0, 0.31 - 0.012 * i, -0.31 + i * 0.14), 0.022, 5, false, 0.003)
		if look == "spitter":                      # the sack on its back, and the boils round it
			b.raw(Color(0.5, 0.68, 0.14), 0.25)
			b.sphere(Vector3(0, 0.27, 0.16), 0.27, 12, 8, Vector3(1.0, 0.95, 1.25))
			for i in 6:
				b.sphere(Vector3(0.2 * cos(i * 1.1), 0.2 + 0.06 * sin(i * 2.0), 0.16 + 0.26 * sin(i * 1.1)), 0.07, 7, 5))
	var head := _joint(hips, "Head", Vector3(0, 0.08, -0.46))
	_part(head, k + "_head", func(b) -> void:
		_hide(b, c.lightened(0.06), 0.8)
		b.sphere(Vector3(0, 0, -0.06), 0.14, 10, 6, Vector3(1.0, 0.8, 1.3))
		b.raw(Color(0.25, 0.03, 0.02), 0.3)
		b.sphere(Vector3(0, -0.07, -0.14), 0.08, 8, 5, Vector3(1.0, 0.5, 1.2))
		b.raw(Color(0.65, 0.6, 0.48), 0.4)
		for i in 7:
			var x := (i - 3) * 0.026
			b.cyl(Vector3(x, -0.035, -0.22 + absf(x) * 0.6), Vector3(x, -0.105, -0.23 + absf(x) * 0.6), 0.01, 4, false, 0.001))
	var at: Array = [Vector3(-0.07, 0.05, -0.2), Vector3(0.07, 0.05, -0.2), Vector3(-0.1, 0.0, -0.17), Vector3(0.1, 0.0, -0.17)]
	if look == "spitter":
		at += [Vector3(-0.035, 0.09, -0.19), Vector3(0.035, 0.09, -0.19)]
	_eyes(head, p, at, 0.018)
	var i := 0
	for z: float in [-0.28, 0.34]:
		for s: float in [-1.0, 1.0]:
			var leg := _joint(hips, "Leg%d" % i, Vector3(s * 0.17, 0.02, z))
			_part(leg, k + "_leg%d" % int(s), func(b) -> void:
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
	var pose: bool = st.get("pose", false)
	if pose and p["look"] == "shade":          # light on it: it stops exactly as it was, mid-stride
		p["t"] -= delta
		return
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
			if pose:                               # a howler calling: back arched, arms out, head thrown back and shaking
				sp.rotation = Vector3(0.28, 0, 0)
				head.rotation = Vector3(0.95, 0, 0.06 * sin(t * 31.0))
				for lr: String in ["L", "R"]:
					var s := -1.0 if lr == "L" else 1.0
					(p["arm" + lr] as Node3D).rotation = Vector3(-0.3, 0, s * 0.85)
					(p["fore" + lr] as Node3D).rotation = Vector3(0.5, 0, 0)
	if float(st.get("kill", -1.0)) >= 0.0:
		_kill(p, st["kill"], st.get("lead", false))


## How high a brute has you, 0 (on the ground) to 1 (over its head), k seconds into killing you: up, down, up, down.
## death.gd moves your body by the same number.
static func slam(k: float) -> float:
	return smoothstep(0.45, 1.05, k) * (1.0 - smoothstep(1.3, 1.42, k)) + smoothstep(1.7, 2.2, k) * (1.0 - smoothstep(2.26, 2.38, k))


## Killing somebody. k: seconds since it began (the times are GD.DEATH's: it comes apart at 3.3, the roar is at 4.5).
## lead: it's the one doing it, and death.gd moves the body in step with this. The others (and every one of them when
## gore is off) just crouch over what's on the ground and claw at it.
##   stalker, pale one, howler: picks you up by the chest, looks at you, puts a hand through you, pulls you in two
##   crawler, spitter: on top of you, front legs going like a sewing machine, then rears up for the last one
##   brute: over its head and down onto the ground, twice, then both fists
static func _kill(p: Dictionary, k: float, lead: bool) -> void:
	var head: Node3D = p["head"]
	var hips: Node3D = p["hips"]
	var roar := smoothstep(4.5, 4.8, k) * (1.0 - smoothstep(5.5, 5.8, k)) if lead else 0.0
	if p["kind"] == "crawler":
		var rear := smoothstep(3.05, 3.25, k) * (1.0 - smoothstep(3.3, 3.45, k)) if lead else 0.0
		var busy := 1.0 - roar
		for i in 4:
			var leg: Node3D = p["leg%d" % i]
			var front := 1.0 if i < 2 else 0.0
			var q := k * 15.0 + i * PI
			leg.rotation = Vector3(lerpf(0.2, 0.95, front) * sin(q) * busy - 0.85 * rear * front, 0, 0)
			leg.position.y = 0.02 + 0.16 * maxf(0.0, sin(q)) * busy * front
		hips.position = Vector3(0, p["hip_y"] + 0.05 * absf(sin(k * 15.0)) * busy + 0.32 * rear, -0.2 + 0.12 * rear)
		hips.rotation = Vector3(0.38 - 0.8 * rear - 0.55 * roar, 0.24 * sin(k * 21.0) * smoothstep(3.4, 3.7, k) * busy, 0)
		head.rotation = Vector3(-0.45 - 0.25 * absf(sin(k * 9.0)) * busy + 1.0 * roar, 0.12 * sin(k * 23.0), 0.12 * sin(k * 31.0) * roar)
		return
	var sp: Node3D = p["spine"]
	var brute: bool = p["kind"] == "brute"
	for lr: String in ["L", "R"]:                 # feet planted
		var s := -1.0 if lr == "L" else 1.0
		(p["leg" + lr] as Node3D).rotation = Vector3(0.14 + 0.1 * s, 0, s * (0.16 if brute else 0.07))
		(p["shin" + lr] as Node3D).rotation = Vector3(-0.3, 0, 0)
	hips.position = Vector3(0, p["hip_y"] - 0.03, 0)
	if not lead:
		sp.rotation = Vector3(-0.85 + 0.06 * sin(k * 7.0), 0.1 * sin(k * 3.5), 0)
		for lr: String in ["L", "R"]:
			var s := -1.0 if lr == "L" else 1.0
			var sw := maxf(0.0, sin(k * 7.5 + (0.0 if lr == "L" else PI)))
			(p["arm" + lr] as Node3D).rotation = Vector3(0.35 + 0.95 * sw, 0, s * 0.18)
			(p["fore" + lr] as Node3D).rotation = Vector3(0.3 - 0.5 * sw, 0, 0)
		head.rotation = Vector3(0.3, 0.2 * sin(k * 2.3), 0.1 * sin(k * 13.0))
		return
	var after := smoothstep(3.5, 4.2, k) * (1.0 - roar)         # hunched over what's left
	if brute:
		var h := slam(k)
		var both := smoothstep(2.7, 3.1, k) * (1.0 - smoothstep(3.2, 3.32, k))        # both fists up...
		var down := smoothstep(3.2, 3.32, k) * (1.0 - smoothstep(3.6, 4.1, k))        # ...and down
		var grab := smoothstep(0.0, 0.4, k) * (1.0 - smoothstep(2.4, 2.7, k))
		sp.rotation = Vector3(-0.2 - 0.7 * grab * (1.0 - h) + 0.25 * h + 0.3 * both - 0.75 * down - 0.4 * after + 0.45 * roar, 0, 0)
		for lr: String in ["L", "R"]:
			var s := -1.0 if lr == "L" else 1.0
			var x := lerpf(0.15, lerpf(0.7, 2.95, h), grab) if lr == "R" else 0.2 - 0.35 * h
			x = lerpf(x, 2.9, both)
			x = lerpf(x, 0.75, down)
			x = lerpf(lerpf(x, 0.4, after), -0.2, roar)
			(p["arm" + lr] as Node3D).rotation = Vector3(x, 0, s * (0.22 + 0.85 * roar))
			(p["fore" + lr] as Node3D).rotation = Vector3(0.35 - 0.2 * h + 0.3 * roar, 0, 0)
		head.rotation = Vector3(0.2 + 0.25 * h + 0.55 * roar, 0.06 * sin(k * 27.0) * roar, 0)
		return
	var grab := smoothstep(0.0, 0.45, k)
	var lift := smoothstep(0.55, 1.4, k)
	var back := smoothstep(2.2, 2.38, k) * (1.0 - smoothstep(2.4, 2.5, k))      # one arm drawn back...
	var stab := smoothstep(2.4, 2.5, k)                                        # ...and through
	var rip := smoothstep(3.2, 3.35, k) * (1.0 - after)
	var held := grab * (1.0 - smoothstep(3.4, 3.9, k))
	sp.rotation = Vector3(-0.14 - 0.95 * grab * (1.0 - lift) - 0.7 * after + 0.42 * roar + 0.03 * sin(k * 1.3), 0, 0.04 * sin(k * 0.9))
	for lr: String in ["L", "R"]:
		var s := -1.0 if lr == "L" else 1.0
		var x := lerpf(0.1, lerpf(0.6, 1.5, lift), held) + 0.3 * after
		if lr == "R":
			x += -1.0 * back + 0.25 * stab * held
		x = lerpf(x, -0.3, roar)
		(p["arm" + lr] as Node3D).rotation = Vector3(x, 0, s * (0.12 + 0.95 * rip + 0.85 * roar))
		(p["fore" + lr] as Node3D).rotation = Vector3(lerpf(0.5, 0.05, lift * held) + 0.1 * roar, 0, 0)
	# it holds you up and has a look at you, head on one side
	head.rotation = Vector3(0.15 + 0.8 * roar, 0.12 * sin(k * 1.7) * (1.0 - roar), 0.5 * sin(k * 1.1) * lift * (1.0 - stab) + 0.07 * sin(k * 31.0) * roar)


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
