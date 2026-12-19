extends RefCounted
## Small things: gas masks, medikits, cans, bottles, the shotgun, the traps and dropped loot bags.

const Kit := preload("res://scripts/game/kit.gd")


static func _node(mb, n: String) -> Node3D:
	var root := Node3D.new()
	root.name = n
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mb.commit(n)
	for i in mi.mesh.get_surface_count():
		mi.mesh.surface_set_material(i, Kit.material())
	root.add_child(mi)
	return root


static func gas_mask() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.1, 0.11, 0.09), 0.75)
	b.sphere(Vector3(0, 0, 0), 0.11, 14, 8, Vector3(0.85, 1.15, 0.75))
	b.raw(Color(0.3, 0.32, 0.26), 0.5, 0.3)
	b.cyl(Vector3(0, -0.07, -0.06), Vector3(0, -0.1, -0.16), 0.045, 12)
	for s: float in [-1.0, 1.0]:
		b.raw(Color(0.25, 0.26, 0.24), 0.4, 0.5)
		b.cyl(Vector3(s * 0.045, 0.03, -0.06), Vector3(s * 0.05, 0.03, -0.095), 0.037, 12)
		b.raw(Color(0.5, 0.55, 0.3), 0.1, 0.4)
		b.cyl(Vector3(s * 0.05, 0.03, -0.094), Vector3(s * 0.05, 0.03, -0.099), 0.03, 12)
	b.raw(Color(0.15, 0.14, 0.1), 0.9)
	b.box(Vector3(0, 0.15, 0.0), Vector3(0.02, 0.1, 0.01))
	return _node(b, "GasMask")


static func medikit() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.72, 0.1, 0.08), 0.6)
	b.bbox(Vector3.ZERO, Vector3(0.24, 0.17, 0.1), 0.02)
	b.raw(Color(0.92, 0.92, 0.88), 0.5)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0, 0, s * 0.052), Vector3(0.1, 0.032, 0.004))
		b.box(Vector3(0, 0, s * 0.052), Vector3(0.032, 0.1, 0.0042))
	b.raw(Color(0.1, 0.1, 0.1), 0.7)
	b.box(Vector3(0, 0.1, 0), Vector3(0.09, 0.02, 0.02))
	return _node(b, "Medikit")


static func can_mesh() -> Mesh:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.6, 0.6, 0.58), 0.35, 0.7)
	b.cyl(Vector3.ZERO, Vector3(0, 0.15, 0), 0.052, 12)
	b.raw(Color(0.62, 0.18, 0.1), 0.6)
	b.cyl(Vector3(0, 0.015, 0), Vector3(0, 0.135, 0), 0.054, 12, false)
	b.raw(Color(0.85, 0.75, 0.4), 0.6)
	b.cyl(Vector3(0, 0.055, 0), Vector3(0, 0.095, 0), 0.0545, 12, false)
	var m := b.commit("can")
	m.surface_set_material(0, Kit.material())
	return m


static func bottle_mesh() -> Mesh:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.25, 0.48, 0.62), 0.15, 0.1)
	b.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.055, 0.0), Vector2(0.058, 0.02), Vector2(0.056, 0.2), Vector2(0.02, 0.27), Vector2(0.02, 0.29)]), 12)
	b.raw(Color(0.9, 0.9, 0.9), 0.5)
	b.cyl(Vector3(0, 0.285, 0), Vector3(0, 0.315, 0), 0.023, 10)
	var m := b.commit("bottle")
	m.surface_set_material(0, Kit.material())
	return m


## A pump shotgun in the same style as War Front's guns. Returns where the muzzle is.
static func shotgun(b) -> Vector3:
	b.dirt = 0.0
	b.raw(Color(0.07, 0.07, 0.07), 0.45, 0.5)
	b.bbox(Vector3(0, 0.05, 0.0), Vector3(0.046, 0.08, 0.24), 0.01)
	b.cyl(Vector3(0, 0.07, -0.1), Vector3(0, 0.07, -0.66), 0.015, 10)
	b.cyl(Vector3(0, 0.035, -0.1), Vector3(0, 0.035, -0.58), 0.013, 10)
	b.box(Vector3(0, 0.092, -0.64), Vector3(0.006, 0.014, 0.01))
	b.raw(Color(0.3, 0.17, 0.08), 0.6)
	b.bbox(Vector3(0, 0.035, -0.34), Vector3(0.05, 0.045, 0.17), 0.015)
	b.push_at(Vector3(0, 0.015, 0.27), Basis(Vector3.RIGHT, 0.12))
	b.bbox(Vector3.ZERO, Vector3(0.042, 0.1, 0.32), 0.016)
	b.pop()
	b.push_at(Vector3(0, -0.03, 0.09), Basis(Vector3.RIGHT, -0.4))
	b.bbox(Vector3.ZERO, Vector3(0.036, 0.1, 0.045), 0.012)
	b.pop()
	return Vector3(0, 0.07, -0.68)


# ---------------------------------------------------------------- traps
static func lure() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.2
	b.raw(Color(0.15, 0.15, 0.14), 0.6, 0.5)
	for i in 3:
		var a := TAU * i / 3.0
		b.cyl(Vector3(0, 0.75, 0), Vector3(cos(a) * 0.34, 0.0, sin(a) * 0.34), 0.02, 6)
	b.raw(Color(0.65, 0.5, 0.1), 0.5, 0.2)
	b.bbox(Vector3(0, 0.82, 0), Vector3(0.24, 0.2, 0.2), 0.03)
	b.raw(Color(0.55, 0.12, 0.08), 0.5, 0.2)
	for s: float in [-1.0, 1.0]:
		b.lathe_on(Vector3(s * 0.1, 0.98, 0), Vector3(s, 0.15, 0), PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.05, 0.12), Vector2(0.14, 0.26), Vector2(0.13, 0.262), Vector2(0.03, 0.12)]), 14)
	b.raw(Color(0.5, 0.5, 0.48), 0.3, 0.8)
	b.sphere(Vector3(0, 1.02, 0), 0.07, 10, 6)
	var n := _node(b, "Lure")
	_lamp(n, Vector3(0, 1.16, 0), Color(1.0, 0.75, 0.1))
	return n


static func turret() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.2
	b.raw(Color(0.14, 0.15, 0.14), 0.6, 0.5)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		b.cyl(Vector3(0, 0.6, 0), Vector3(cos(a) * 0.45, 0.0, sin(a) * 0.45), 0.03, 6)
		b.cyl(Vector3(cos(a) * 0.45, 0.0, sin(a) * 0.45), Vector3(cos(a) * 0.45, 0.03, sin(a) * 0.45), 0.07, 8)
	b.cyl(Vector3(0, 0.55, 0), Vector3(0, 0.72, 0), 0.09, 12)
	var n := _node(b, "Turret")
	var h := Kit.MM.MB.new()
	h.dirt = 0.1
	h.raw(Color(0.26, 0.3, 0.2), 0.6, 0.3)
	h.bbox(Vector3(0, 0.1, 0.02), Vector3(0.24, 0.22, 0.4), 0.03)
	h.raw(Color(0.2, 0.22, 0.15), 0.7, 0.2)
	h.bbox(Vector3(0.2, 0.06, 0.05), Vector3(0.14, 0.2, 0.24), 0.02)
	h.raw(Color(0.06, 0.06, 0.06), 0.4, 0.7)
	for s: float in [-0.05, 0.05]:
		h.cyl(Vector3(s, 0.11, -0.16), Vector3(s, 0.11, -0.6), 0.02, 8)
		h.cyl(Vector3(s, 0.11, -0.56), Vector3(s, 0.11, -0.66), 0.028, 8)
	h.cyl(Vector3(0, 0.25, -0.1), Vector3(0, 0.25, -0.19), 0.05, 12)
	var head := _node(h, "Head")
	head.position = Vector3(0, 0.74, 0)
	n.add_child(head)
	var mk := Marker3D.new()
	mk.name = "Muzzle"
	mk.position = Vector3(0, 0.11, -0.7)
	head.add_child(mk)
	_lamp(head, Vector3(0, 0.25, -0.2), Color(1.0, 0.1, 0.05))
	return n


static func shock() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.1
	b.raw(Color(0.16, 0.16, 0.16), 0.5, 0.6)
	b.bbox(Vector3(0, 0.025, 0), Vector3(1.3, 0.05, 1.3), 0.02)
	b.raw(Color(0.7, 0.55, 0.1), 0.6)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * 0.6, 0.053, 0), Vector3(0.06, 0.006, 1.2))
		b.box(Vector3(0, 0.053, s * 0.6), Vector3(1.2, 0.006, 0.06))
	b.raw(Color(0.6, 0.35, 0.15), 0.3, 0.9)
	for i in 6:
		b.cyl(Vector3(-0.5, 0.065, -0.45 + i * 0.18), Vector3(0.5, 0.065, -0.45 + i * 0.18), 0.012, 6)
	var n := _node(b, "Shock")
	_lamp(n, Vector3(0.5, 0.08, 0.5), Color(0.3, 0.7, 1.0), 0.03)
	return n


static func bag() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.2
	b.raw(Color(0.3, 0.26, 0.16), 0.95)
	b.sphere(Vector3(0, 0.2, 0), 0.26, 12, 7, Vector3(1.2, 0.8, 0.85))
	b.raw(Color(0.16, 0.13, 0.08), 0.9)
	b.cyl(Vector3(-0.1, 0.38, 0), Vector3(0.1, 0.38, 0), 0.03, 8)
	b.box(Vector3(0, 0.22, 0.22), Vector3(0.2, 0.14, 0.04))
	var n := _node(b, "Bag")
	_lamp(n, Vector3(0, 0.46, 0), Color(1.0, 0.85, 0.5), 0.025)
	(n.get_node("Light") as OmniLight3D).light_energy = 0.18
	return n


static func make_trap(kind: String) -> Node3D:
	match kind:
		"lure": return lure()
		"turret": return turret()
		"charge": return charge()
		"fire": return bottle()
		"mine": return mine()
		"sensor": return sensor()
		"lamp": return lamp()
	return shock()


## A small glowing lamp, so traps and bags can be found in the fog. Meta "lamp" on the parent.
static func _lamp(n: Node3D, at: Vector3, c: Color, r := 0.04) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Lamp"
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 3.0
	mi.material_override = m
	mi.position = at
	n.add_child(mi)
	var l := OmniLight3D.new()
	l.name = "Light"
	l.light_color = c
	l.light_energy = 0.5
	l.omni_range = 2.5
	l.position = at
	l.light_volumetric_fog_energy = 2.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 36.0
	n.add_child(l)


static func charge() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.1
	b.raw(Color(0.2, 0.24, 0.13), 0.8)
	b.bbox(Vector3(0, 0.1, 0), Vector3(0.5, 0.2, 0.36), 0.03)
	b.raw(Color(0.62, 0.12, 0.08), 0.6)
	for i in 5:
		b.cyl(Vector3(-0.18 + i * 0.09, 0.22, -0.16), Vector3(-0.18 + i * 0.09, 0.22, 0.16), 0.042, 10)
	b.raw(Color(0.08, 0.08, 0.08), 0.6)
	for z: float in [-0.08, 0.08]:
		b.box(Vector3(0, 0.22, z), Vector3(0.5, 0.1, 0.03))
	b.bbox(Vector3(0, 0.3, 0), Vector3(0.18, 0.07, 0.14), 0.01)
	var n := _node(b, "Charge")
	_lamp(n, Vector3(0, 0.37, 0), Color(1.0, 0.1, 0.05), 0.035)
	return n


static func bottle() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.16, 0.3, 0.1), 0.1, 0.2)
	b.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.045, 0.0), Vector2(0.047, 0.15), Vector2(0.018, 0.22), Vector2(0.018, 0.28)]), 12)
	b.raw(Color(0.75, 0.7, 0.55), 0.95)
	b.cyl(Vector3(0, 0.27, 0), Vector3(0.02, 0.35, 0), 0.016, 6)
	var n := _node(b, "Bottle")
	_lamp(n, Vector3(0.02, 0.38, 0), Color(1.0, 0.55, 0.12), 0.035)
	return n


# ---------------------------------------------------------------- more guns (0.3.0). Each returns where the muzzle is.
static func pistol(b) -> Vector3:
	b.dirt = 0.0
	b.raw(Color(0.07, 0.07, 0.075), 0.4, 0.5)
	b.bbox(Vector3(0, 0.07, -0.06), Vector3(0.034, 0.042, 0.21), 0.006)
	b.raw(Color(0.05, 0.05, 0.05), 0.7, 0.1)
	b.bbox(Vector3(0, 0.035, -0.05), Vector3(0.03, 0.03, 0.17), 0.005)
	b.push_at(Vector3(0, -0.025, 0.03), Basis(Vector3.RIGHT, -0.22))
	b.bbox(Vector3.ZERO, Vector3(0.032, 0.11, 0.05), 0.008)
	b.pop()
	b.box(Vector3(0, 0.095, -0.15), Vector3(0.005, 0.01, 0.008))
	return Vector3(0, 0.07, -0.18)


static func revolver(b) -> Vector3:
	b.dirt = 0.0
	b.raw(Color(0.3, 0.3, 0.31), 0.25, 0.9)
	b.cyl(Vector3(0, 0.075, -0.05), Vector3(0, 0.075, -0.26), 0.014, 10)
	b.bbox(Vector3(0, 0.055, -0.13), Vector3(0.016, 0.02, 0.2), 0.004)
	b.cyl(Vector3(0, 0.06, 0.02), Vector3(0, 0.06, -0.05), 0.03, 12)
	b.bbox(Vector3(0, 0.06, 0.03), Vector3(0.022, 0.07, 0.05), 0.006)
	b.raw(Color(0.28, 0.15, 0.07), 0.6)
	b.push_at(Vector3(0, -0.02, 0.07), Basis(Vector3.RIGHT, -0.35))
	b.bbox(Vector3.ZERO, Vector3(0.032, 0.12, 0.045), 0.012)
	b.pop()
	return Vector3(0, 0.075, -0.27)


static func crossbow(b) -> Vector3:
	b.dirt = 0.0
	b.raw(Color(0.1, 0.1, 0.1), 0.6, 0.2)
	b.bbox(Vector3(0, 0.04, -0.1), Vector3(0.04, 0.05, 0.5), 0.01)
	b.bbox(Vector3(0, 0.02, 0.28), Vector3(0.04, 0.1, 0.26), 0.014)
	b.push_at(Vector3(0, -0.04, 0.05), Basis(Vector3.RIGHT, -0.3))
	b.bbox(Vector3.ZERO, Vector3(0.032, 0.1, 0.045), 0.01)
	b.pop()
	b.raw(Color(0.16, 0.17, 0.12), 0.5, 0.3)
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(0, 0.05, -0.33), Vector3(s * 0.16, 0.05, -0.3), 0.013, 6)
		b.cyl(Vector3(s * 0.16, 0.05, -0.3), Vector3(s * 0.26, 0.05, -0.2), 0.011, 6, true, 0.006)
		b.raw(Color(0.5, 0.48, 0.4), 0.8)
		b.cyl(Vector3(s * 0.26, 0.05, -0.2), Vector3(0, 0.072, -0.02), 0.003, 4, false)
		b.raw(Color(0.16, 0.17, 0.12), 0.5, 0.3)
	b.raw(Color(0.45, 0.45, 0.45), 0.3, 0.8)
	b.cyl(Vector3(0, 0.074, 0.0), Vector3(0, 0.074, -0.42), 0.005, 6)
	b.cyl(Vector3(0, 0.074, -0.42), Vector3(0, 0.074, -0.46), 0.011, 6, true, 0.001)
	b.raw(Color(0.08, 0.08, 0.08), 0.4, 0.4)
	b.bbox(Vector3(0, 0.115, 0.04), Vector3(0.03, 0.04, 0.09), 0.008)
	return Vector3(0, 0.074, -0.46)


## Station 9's cutting tool with the safety off: a fat coil round a glass tube, and a cell underneath.
static func plasma(b) -> Vector3:
	b.dirt = 0.05
	b.raw(Color(0.2, 0.22, 0.24), 0.35, 0.8)
	b.bbox(Vector3(0, 0.04, 0.05), Vector3(0.06, 0.1, 0.34), 0.015)               # the body
	b.cyl(Vector3(0, 0.05, -0.12), Vector3(0, 0.05, -0.6), 0.02, 10)               # the tube's frame
	b.raw(Color(0.42, 0.24, 0.1), 0.35, 0.8)
	for i in 6:                                                                   # copper coils
		b.cyl(Vector3(0, 0.05, -0.2 - i * 0.06), Vector3(0, 0.05, -0.225 - i * 0.06), 0.042, 12)
	b.raw(Color(0.3, 1.0, 0.9), 0.2, 0.0, 2.2)
	b.cyl(Vector3(0, 0.05, -0.14), Vector3(0, 0.05, -0.62), 0.012, 8)              # what's glowing inside
	b.sphere(Vector3(0, 0.05, -0.64), 0.022, 8, 5)
	b.cyl(Vector3(0.033, 0.0, 0.0), Vector3(0.033, 0.0, 0.12), 0.014, 8)           # the charge light
	b.raw(Color(0.12, 0.13, 0.14), 0.5, 0.6)
	b.bbox(Vector3(0, -0.07, -0.02), Vector3(0.05, 0.11, 0.09), 0.012)            # the cell
	b.cyl(Vector3(0, 0.05, -0.6), Vector3(0, 0.05, -0.67), 0.034, 12, false, 0.02)
	b.raw(Color(0.06, 0.06, 0.06), 0.7)
	b.push_at(Vector3(0, -0.06, 0.17), Basis(Vector3.RIGHT, -0.25))
	b.bbox(Vector3.ZERO, Vector3(0.034, 0.1, 0.045), 0.01)                        # the grip
	b.pop()
	b.bbox(Vector3(0, 0.03, 0.3), Vector3(0.04, 0.09, 0.16), 0.012)                # the stock
	return Vector3(0, 0.05, -0.69)


static func flamer(b) -> Vector3:
	b.dirt = 0.1
	b.raw(Color(0.3, 0.12, 0.07), 0.5, 0.4)
	b.cyl(Vector3(0, -0.07, 0.04), Vector3(0, -0.07, -0.3), 0.06, 14)
	b.raw(Color(0.16, 0.16, 0.16), 0.4, 0.7)
	b.cyl(Vector3(0, 0.05, 0.12), Vector3(0, 0.05, -0.62), 0.022, 10)
	b.cyl(Vector3(0, 0.05, -0.56), Vector3(0, 0.05, -0.7), 0.04, 12, false, 0.05)
	b.bbox(Vector3(0, 0.04, 0.12), Vector3(0.05, 0.08, 0.2), 0.012)
	b.cyl(Vector3(0.04, -0.03, -0.2), Vector3(0.03, 0.06, -0.48), 0.01, 6)
	b.raw(Color(0.06, 0.06, 0.06), 0.7)
	b.push_at(Vector3(0, -0.05, 0.16), Basis(Vector3.RIGHT, -0.25))
	b.bbox(Vector3.ZERO, Vector3(0.034, 0.1, 0.045), 0.01)
	b.pop()
	b.raw(Color(1.0, 0.5, 0.1), 0.4, 0.0, 0.4)
	b.sphere(Vector3(0, 0.02, -0.7), 0.012, 6, 4)
	return Vector3(0, 0.05, -0.72)


static func knife() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.5, 0.5, 0.52), 0.2, 0.9)
	b.bbox(Vector3(0, 0, -0.14), Vector3(0.006, 0.03, 0.2), 0.002)
	b.raw(Color(0.06, 0.06, 0.06), 0.7)
	b.bbox(Vector3(0, 0, 0.02), Vector3(0.024, 0.032, 0.12), 0.006)
	b.bbox(Vector3(0, 0, -0.04), Vector3(0.03, 0.06, 0.014), 0.004)
	return _node(b, "Knife")


## Bits bolted on at the workbench. Returns how much further out the muzzle is.
static func mods(b, g: String, fitted: Array, muzzle: Vector3) -> float:
	b.dirt = 0.0
	var out := 0.0
	var top := 0.15 if g in ["rifle", "smg", "lmg", "sniper"] else 0.11
	if "barrel" in fitted:
		b.raw(Color(0.2, 0.2, 0.21), 0.3, 0.8)
		b.cyl(muzzle + Vector3(0, 0, 0.14), muzzle + Vector3(0, 0, -0.02), 0.021, 10)
	if "silencer" in fitted:
		b.raw(Color(0.05, 0.05, 0.05), 0.55, 0.3)
		b.cyl(muzzle, muzzle + Vector3(0, 0, -0.17), 0.023, 12)
		out = 0.17
	if "scope" in fitted or "infrared" in fitted:
		b.raw(Color(0.08, 0.08, 0.08), 0.4, 0.4)
		b.lathe_on(Vector3(0, top + 0.02, 0.06), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0), Vector2(0.024, 0.0), Vector2(0.024, 0.05), Vector2(0.017, 0.07), Vector2(0.017, 0.15), Vector2(0.029, 0.2), Vector2(0.029, 0.24), Vector2(0, 0.24)]), 12)
		if "infrared" in fitted:
			b.raw(Color(0.9, 0.12, 0.05), 0.2, 0.0, 0.2)
			b.cyl(Vector3(0, top + 0.02, -0.181), Vector3(0, top + 0.02, -0.184), 0.024, 12)
			b.raw(Color(0.12, 0.13, 0.1), 0.6, 0.2)
			b.bbox(Vector3(0.035, top + 0.02, -0.04), Vector3(0.04, 0.045, 0.08), 0.008)
	if "laser" in fitted:
		b.raw(Color(0.07, 0.07, 0.07), 0.5, 0.2)
		b.bbox(Vector3(0.032, muzzle.y - 0.015, muzzle.z * 0.55), Vector3(0.026, 0.026, 0.07), 0.005)
		b.raw(Color(1.0, 0.05, 0.03), 0.2, 0.0, 0.6)
		b.sphere(Vector3(0.032, muzzle.y - 0.015, muzzle.z * 0.55 - 0.037), 0.006, 6, 4)
	if "mag" in fitted and g in ["rifle", "smg", "lmg"]:
		b.raw(Color(0.11, 0.11, 0.1), 0.5, 0.3)
		b.push_at(Vector3(0, -0.17, -0.13), Basis(Vector3.RIGHT, 0.3))
		b.bbox(Vector3.ZERO, Vector3(0.034, 0.14, 0.075), 0.008)
		b.pop()
	return out


# ---------------------------------------------------------------- mines, sensors, lamps, flares
static func mine() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.5
	b.raw(Color(0.2, 0.22, 0.12), 0.8, 0.1)
	b.lathe(PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.21, 0.05), Vector2(0.17, 0.08), Vector2(0, 0.085)]), 18)
	b.raw(Color(0.1, 0.1, 0.09), 0.6, 0.3)
	b.cyl(Vector3(0, 0.08, 0), Vector3(0, 0.11, 0), 0.07, 14)
	for i in 4:
		var a := TAU * i / 4.0
		b.cyl(Vector3(cos(a) * 0.12, 0.08, sin(a) * 0.12), Vector3(cos(a) * 0.15, 0.13, sin(a) * 0.15), 0.006, 5)
	var n := _node(b, "Mine")
	_lamp(n, Vector3(0, 0.12, 0), Color(1.0, 0.2, 0.05), 0.014)
	return n


static func sensor() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.2
	b.raw(Color(0.14, 0.15, 0.14), 0.6, 0.5)
	for i in 3:
		var a := TAU * i / 3.0
		b.cyl(Vector3(0, 0.5, 0), Vector3(cos(a) * 0.22, 0, sin(a) * 0.22), 0.013, 6)
	b.raw(Color(0.24, 0.27, 0.2), 0.6, 0.2)
	b.bbox(Vector3(0, 0.6, 0), Vector3(0.2, 0.18, 0.14), 0.02)
	b.raw(Color(0.03, 0.03, 0.04), 0.1, 0.4)
	for s: float in [-1.0, 1.0]:
		b.sphere(Vector3(0, 0.61, s * 0.06), 0.055, 10, 6)
	b.raw(Color(0.1, 0.1, 0.1), 0.5, 0.5)
	b.cyl(Vector3(0.07, 0.68, 0), Vector3(0.07, 0.92, 0), 0.005, 5)
	var n := _node(b, "Sensor")
	_lamp(n, Vector3(0, 0.72, 0), Color(0.3, 1.0, 0.4), 0.02)
	return n


static func lamp() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.2
	b.raw(Color(0.16, 0.16, 0.15), 0.6, 0.5)
	for i in 3:
		var a := TAU * i / 3.0
		b.cyl(Vector3(0, 1.0, 0), Vector3(cos(a) * 0.36, 0, sin(a) * 0.36), 0.017, 6)
	b.cyl(Vector3(0, 0.9, 0), Vector3(0, 1.55, 0), 0.02, 8)
	b.raw(Color(0.65, 0.5, 0.1), 0.5, 0.2)
	b.bbox(Vector3(0, 1.65, 0.02), Vector3(0.42, 0.28, 0.12), 0.02)
	b.raw(Color(1.0, 0.95, 0.8), 0.3, 0.0, 0.8)
	b.box(Vector3(0, 1.65, -0.045), Vector3(0.36, 0.22, 0.01))
	var n := _node(b, "Lamp")
	var l := SpotLight3D.new()
	l.name = "Light"
	l.light_color = Color(1.0, 0.92, 0.75)
	l.light_energy = 7.0
	l.spot_range = 24.0
	l.spot_angle = 48.0
	l.light_volumetric_fog_energy = 2.5
	l.shadow_enabled = true
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.position = Vector3(0, 1.65, -0.1)
	l.rotation.x = -0.12
	n.add_child(l)
	return n


static func flare() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.65, 0.12, 0.08), 0.7)
	b.cyl(Vector3(0, 0.03, -0.12), Vector3(0, 0.03, 0.1), 0.017, 8)
	b.raw(Color(1.0, 0.35, 0.2), 0.2, 0.0, 1.0)
	b.sphere(Vector3(0, 0.03, 0.12), 0.024, 8, 5)
	var n := _node(b, "Flare")
	var l := OmniLight3D.new()
	l.name = "Light"
	l.light_color = Color(1.0, 0.22, 0.12)
	l.light_energy = 5.0
	l.omni_range = 15.0
	l.light_volumetric_fog_energy = 3.5
	l.position = Vector3(0, 0.35, 0.12)
	n.add_child(l)
	return n


static func lantern() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.15, 0.14, 0.12), 0.5, 0.6)
	b.cyl(Vector3(0, -0.12, 0), Vector3(0, -0.09, 0), 0.06, 10)
	b.cyl(Vector3(0, 0.08, 0), Vector3(0, 0.11, 0), 0.06, 10, true, 0.03)
	for i in 4:
		var a := TAU * i / 4.0
		b.cyl(Vector3(cos(a) * 0.05, -0.1, sin(a) * 0.05), Vector3(cos(a) * 0.05, 0.1, sin(a) * 0.05), 0.005, 4)
	b.raw(Color(1.0, 0.7, 0.25), 0.3, 0.0, 0.8)
	b.sphere(Vector3(0, 0, 0), 0.04, 8, 5, Vector3(0.8, 1.3, 0.8))
	var n := _node(b, "Lantern")
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.68, 0.3)
	l.light_energy = 2.2
	l.omni_range = 8.0
	l.light_volumetric_fog_energy = 3.0
	n.add_child(l)
	return n
