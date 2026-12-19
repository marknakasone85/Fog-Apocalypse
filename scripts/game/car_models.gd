extends RefCounted
## What the vehicles look like. The Humvee and the armoured truck are War Front's jeep and 8x8 (models_ground.gd); the
## golf cart, quad bike and old car are built here. Everything bolted on at the workbench is added on top.
## All of them: forward is -z, wheels are "Wheel0".. (front axle first), an optional "Turret" > "Gun" > "Muzzle1".

const V := preload("res://scripts/data/vehicles.gd")
const K := preload("res://scripts/battle/models_mats.gd")
const G := preload("res://scripts/battle/models_ground.gd")
const PAINT := {"golf": "winter", "atv": "black", "car": "goat", "humvee": "desert", "truck": "grey"}
const RUST := Color(0.34, 0.17, 0.08)
const IRON := Color(0.2, 0.19, 0.18)

static var _cache := {}


static func build(kind: String, ups: Array) -> Node3D:
	var root: Node3D
	match kind:
		"humvee": root = G.jeep({"wheels": _wheels(0.95, 0.45, [-1.6, 1.6]), "wheel_r": 0.45, "turret_pos": Vector3(0, 1.95, 0.3), "gun_pos": Vector3(0, 0.25, -0.2), "gun_len": 1.6})
		"truck": root = G.apc({"wheels": _wheels(1.25, 0.6, [-2.7, -1.35, 1.35, 2.7]), "wheel_r": 0.6, "turret_pos": Vector3(0, 2.25, 0.4), "gun_pos": Vector3(0, 0.3, -0.3), "gun_len": 1.7})
		"golf": root = _golf()
		"atv": root = _atv()
		_: root = _car("seal" in ups)
	_add_ups(root, kind, ups)
	_dress(root, PAINT[kind])
	return root


static func _wheels(x: float, y: float, zs: Array) -> Array:
	var out: Array = []
	for z: float in zs:
		out.append(Vector3(-x, y, z))
		out.append(Vector3(x, y, z))
	return out


static func _dress(n: Node, camo: String) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		var kinds: PackedStringArray = mi.mesh.get_meta("kinds", PackedStringArray())
		for i in kinds.size():
			mi.set_surface_override_material(i, K.for_kind(kinds[i], camo, -1, "ground"))
	for c in n.get_children():
		_dress(c, camo)


static func _put_wheels(root: Node3D, half_w: float, r: float, w: float, zs: Array, lugs: int) -> void:
	var i := 0
	for z: float in zs:
		for s: float in [-1.0, 1.0]:
			var b := K.MB.new()
			G.tyre(b, r, w, r * 0.55, s < 0.0, lugs)
			var n := K.node(root, "Wheel%d" % i, Vector3(s * half_w, r, z))
			K.mesh_node(n, "Tyre", b.commit("tyre"))
			i += 1


static func _tube(b, pts: Array, r: float) -> void:
	for i in pts.size() - 1:
		b.cyl(pts[i], pts[i + 1], r, 7)
		b.sphere(pts[i + 1], r, 6, 4)


# ---------------------------------------------------------------- the improvised ones
static func _golf() -> Node3D:
	var root := Node3D.new()
	var b := K.MB.new()
	b.paint(1.0, 0.5)
	b.bbox(Vector3(0, 0.36, 0.05), Vector3(1.16, 0.14, 2.3), 0.04)
	b.loft([G.sec6(-1.22, 0.34, 0.5, 0.62, 0.42, 0.36), G.sec6(-0.95, 0.34, 0.6, 0.86, 0.54, 0.46), G.sec6(-0.72, 0.34, 0.62, 0.98, 0.56, 0.5)])
	b.bbox(Vector3(0, 0.5, 0.35), Vector3(1.12, 0.26, 0.72), 0.04)
	b.raw(Color(0.5, 0.44, 0.33), 0.9)
	b.bbox(Vector3(0, 0.67, 0.02), Vector3(1.08, 0.12, 0.46), 0.04)
	b.bbox(Vector3(0, 0.95, 0.27), Vector3(1.08, 0.46, 0.1), 0.04)
	b.bbox(Vector3(0, 0.67, 0.66), Vector3(1.08, 0.12, 0.42), 0.04)
	b.raw(IRON, 0.6, 0.5)
	b.box(Vector3(0, 0.28, 1.12), Vector3(1.0, 0.04, 0.4))
	for s: float in [-1.0, 1.0]:
		_tube(b, [Vector3(s * 0.5, 0.9, -0.74), Vector3(s * 0.52, 1.74, -0.5), Vector3(s * 0.52, 1.74, 0.84), Vector3(s * 0.52, 0.44, 0.96)], 0.02)
	b.raw(Color(0.46, 0.45, 0.38), 0.95)
	b.bbox(Vector3(0, 1.77, 0.16), Vector3(1.2, 0.05, 1.6), 0.02)
	b.raw(RUST, 0.9, 0.2)          # patched with whatever was lying about
	b.box(Vector3(0.22, 1.8, 0.3), Vector3(0.5, 0.012, 0.6))
	b.box(Vector3(-0.585, 0.5, 0.35), Vector3(0.012, 0.22, 0.5))
	b.dark(0.06)
	b.lathe_on(Vector3(-0.28, 0.98, -0.56), Vector3(0, 0.8, 0.6), PackedVector2Array([Vector2(0.15, -0.012), Vector2(0.165, 0.0), Vector2(0.15, 0.012), Vector2(0.14, 0.0)]), 16)
	b.cyl(Vector3(-0.28, 0.98, -0.56), Vector3(-0.28, 0.66, -0.8), 0.016, 6)
	for s: float in [-0.3, 0.3]:
		b.lamp(G.LENS, 0.08)
		b.cyl(Vector3(s, 0.66, -1.14), Vector3(s, 0.66, -1.2), 0.07, 10)
	K.mesh_node(root, "Hull", b.commit("golf"))
	_put_wheels(root, 0.54, 0.24, 0.18, [-0.82, 0.82], 10)
	return root


static func _atv() -> Node3D:
	var root := Node3D.new()
	var b := K.MB.new()
	b.paint(1.0, 0.5)
	b.loft([G.sec6(-0.95, 0.42, 0.55, 0.66, 0.2, 0.16), G.sec6(-0.55, 0.36, 0.6, 0.86, 0.26, 0.2), G.sec6(-0.1, 0.36, 0.6, 0.8, 0.22, 0.16), G.sec6(0.8, 0.42, 0.6, 0.72, 0.24, 0.2)])
	for s: float in [-1.0, 1.0]:                # mudguards
		for z: float in [-0.66, 0.62]:
			b.push_at(Vector3(s * 0.42, 0.7, z), Basis(Vector3.BACK, -s * 0.12))
			b.bbox(Vector3.ZERO, Vector3(0.36, 0.05, 0.66), 0.02)
			b.pop()
	b.raw(Color(0.07, 0.07, 0.07), 0.9)
	b.bbox(Vector3(0, 0.82, 0.28), Vector3(0.3, 0.13, 0.95), 0.05)
	b.raw(IRON, 0.6, 0.5)
	for z: Array in [[-0.95, -0.45], [0.75, 1.08]]:
		for x in 4:
			b.cyl(Vector3(-0.3 + x * 0.2, 0.84, z[0]), Vector3(-0.3 + x * 0.2, 0.84, z[1]), 0.012, 6)
		b.cyl(Vector3(-0.32, 0.84, z[0]), Vector3(0.32, 0.84, z[0]), 0.014, 6)
		b.cyl(Vector3(-0.32, 0.84, z[1]), Vector3(0.32, 0.84, z[1]), 0.014, 6)
	_tube(b, [Vector3(-0.36, 1.06, -0.26), Vector3(-0.12, 1.04, -0.42), Vector3(0.12, 1.04, -0.42), Vector3(0.36, 1.06, -0.26)], 0.016)
	b.cyl(Vector3(0, 1.04, -0.42), Vector3(0, 0.7, -0.56), 0.03, 8)
	b.raw(RUST, 0.9, 0.2)
	b.bbox(Vector3(0.24, 0.5, 0.2), Vector3(0.08, 0.16, 0.6), 0.02)
	b.cyl(Vector3(0.26, 0.52, 0.5), Vector3(0.28, 0.6, 1.05), 0.035, 8)
	for s: float in [-0.12, 0.12]:
		b.lamp(G.LENS, 0.08)
		b.cyl(Vector3(s, 0.66, -0.95), Vector3(s, 0.66, -1.0), 0.06, 10)
	K.mesh_node(root, "Hull", b.commit("atv"))
	_put_wheels(root, 0.46, 0.3, 0.26, [-0.64, 0.64], 12)
	return root


## An old estate car: no glass left, bars welded over the holes.
static func _car(sealed: bool) -> Node3D:
	var root := Node3D.new()
	var b := K.MB.new()
	b.paint(1.0, 0.6, 0.2)
	b.bbox(Vector3(0, 0.36, 0), Vector3(1.66, 0.16, 4.1), 0.04)                                          # floor
	b.loft([G.sec6(-2.12, 0.34, 0.62, 0.78, 0.82, 0.72), G.sec6(-1.95, 0.32, 0.66, 0.9, 0.87, 0.8), G.sec6(-0.82, 0.32, 0.68, 0.98, 0.87, 0.82)])     # bonnet
	for s: float in [-1.0, 1.0]:                                                                           # sides
		b.bbox(Vector3(s * 0.83, 0.68, 0.64), Vector3(0.09, 0.62, 2.94), 0.03)
		for z: Array in [[-0.8, -0.42], [0.42, 0.42], [1.28, 1.28], [2.06, 1.92]]:                            # pillars
			b.cyl(Vector3(s * 0.82, 0.96, z[0]), Vector3(s * 0.7, 1.43, z[1]), 0.032, 7)
	b.bbox(Vector3(0, 0.68, 2.08), Vector3(1.66, 0.62, 0.09), 0.03)
	b.bbox(Vector3(0, 1.46, 0.75), Vector3(1.46, 0.06, 2.42), 0.03)                                         # roof
	b.bbox(Vector3(0, 0.86, -0.72), Vector3(1.58, 0.22, 0.24), 0.04)                                        # dashboard
	b.raw(Color(0.24, 0.18, 0.13), 0.95)
	for z: float in [0.08, 0.92]:
		for x: float in [-0.38, 0.38]:
			b.bbox(Vector3(x, 0.54, z), Vector3(0.56, 0.16, 0.5), 0.05)
			b.bbox(Vector3(x, 0.86, z + 0.28), Vector3(0.54, 0.56, 0.12), 0.05)
	b.dark(0.06)
	b.lathe_on(Vector3(-0.38, 0.98, -0.5), Vector3(0, 0.35, 0.94), PackedVector2Array([Vector2(0.16, -0.012), Vector2(0.176, 0.0), Vector2(0.16, 0.012), Vector2(0.15, 0.0)]), 16)
	b.raw(RUST, 0.9, 0.3)                                                                                  # a different car's door, a patched bonnet
	b.box(Vector3(0.885, 0.7, 0.0), Vector3(0.012, 0.5, 0.82))
	b.box(Vector3(-0.2, 0.975, -1.3), Vector3(0.6, 0.012, 0.6))
	b.raw(IRON, 0.5, 0.6)
	for i in 4:
		b.cyl(Vector3(-0.6 + i * 0.4, 0.97, -0.78), Vector3(-0.52 + i * 0.35, 1.42, -0.46), 0.012, 5)          # bars over the windscreen
	b.bbox(Vector3(0, 0.46, -2.16), Vector3(1.66, 0.16, 0.1), 0.03)
	b.bbox(Vector3(0, 0.46, 2.16), Vector3(1.66, 0.16, 0.1), 0.03)
	_tube(b, [Vector3(-0.66, 1.52, 0.0), Vector3(0.66, 1.52, 0.0), Vector3(0.66, 1.52, 1.7), Vector3(-0.66, 1.52, 1.7), Vector3(-0.66, 1.52, 0.0)], 0.018)      # roof rack
	for s: float in [-0.62, 0.62]:
		b.lamp(G.LENS, 0.08)
		b.cyl(Vector3(s, 0.66, -2.08), Vector3(s, 0.66, -2.14), 0.09, 12)
		b.lamp(G.RED_LAMP, 0.12)
		b.box(Vector3(s, 0.72, 2.13), Vector3(0.18, 0.1, 0.02))
	if sealed:                                                                                             # sheet plastic and tape
		b.raw(Color(0.5, 0.52, 0.46), 0.25, 0.1)
		for s: float in [-1.0, 1.0]:
			b.push_at(Vector3(s * 0.765, 1.19, 0.72), Basis(Vector3.BACK, s * 0.25))
			b.box(Vector3.ZERO, Vector3(0.01, 0.46, 2.3))
			b.pop()
		b.raw(IRON, 0.6, 0.4)
		b.cyl(Vector3(0.5, 1.5, 0.3), Vector3(0.5, 1.72, 0.3), 0.12, 12)
	K.mesh_node(root, "Hull", b.commit("car"))
	_put_wheels(root, 0.76, 0.33, 0.2, [-1.36, 1.36], 16)
	return root


# ---------------------------------------------------------------- what's bolted on
static func _add_ups(root: Node3D, kind: String, ups: Array) -> void:
	var d: Dictionary = V.ALL[kind]
	var hw: float = (d["half"] as Vector2).x
	var hl: float = (d["half"] as Vector2).y
	var top: float = d["tall"]
	var b := K.MB.new()
	if "ram" in ups:
		var y := 0.55 if kind != "truck" else 0.95
		b.raw(IRON, 0.5, 0.6)
		for s: float in [-1.0, 1.0]:
			b.push_at(Vector3(s * hw * 0.5, y, -hl - 0.3), Basis(Vector3.UP, s * 0.5))
			b.bbox(Vector3.ZERO, Vector3(hw * 1.15, 0.5, 0.07), 0.02)
			b.pop()
			b.cyl(Vector3(s * hw * 0.5, y, -hl - 0.25), Vector3(s * hw * 0.5, y, -hl + 0.3), 0.04, 7)
		b.raw(RUST, 0.8, 0.4)
		for i in 7:
			var x := (i - 3) * hw * 0.3
			b.cyl(Vector3(x, y - 0.12 + 0.2 * (i % 2), -hl - 0.5 + absf(x) * 0.5), Vector3(x * 1.1, y - 0.12 + 0.2 * (i % 2), -hl - 0.86 + absf(x) * 0.5), 0.035, 6, true, 0.003)
	if "plates" in ups:
		b.raw(RUST, 0.85, 0.4)
		for s: float in [-1.0, 1.0]:
			for i in 3:
				b.bbox(Vector3(s * (hw + 0.05), 0.78 + 0.05 * (i % 2) + (0.5 if kind == "truck" else 0.0), -hl * 0.45 + i * hl * 0.5), Vector3(0.035, 0.62, hl * 0.44), 0.01)
		b.bbox(Vector3(0, 0.8 + (0.5 if kind == "truck" else 0.0), hl + 0.05), Vector3(hw * 1.7, 0.6, 0.035), 0.01)
	if "lights" in ups:
		b.raw(IRON, 0.5, 0.5)
		var z := -0.42 if kind == "car" else (-0.5 if kind != "truck" else -2.3)
		var y := top + 0.1 if kind != "atv" else 1.16
		b.cyl(Vector3(-hw * 0.7, y, z), Vector3(hw * 0.7, y, z), 0.025, 7)
		for i in 4:
			var x := (i - 1.5) * hw * 0.42
			b.raw(Color(0.1, 0.1, 0.1), 0.5, 0.4)
			b.cyl(Vector3(x, y + 0.09, z + 0.06), Vector3(x, y + 0.09, z - 0.05), 0.085, 12)
			b.lamp(G.LENS, 0.3)
			b.cyl(Vector3(x, y + 0.09, z - 0.05), Vector3(x, y + 0.09, z - 0.056), 0.072, 12)
	if "tank" in ups:
		b.raw(Color(0.5, 0.12, 0.08), 0.6, 0.3)
		for s: float in [-1.0, 1.0]:
			b.bbox(Vector3(s * hw * 0.45, top * 0.55, hl + 0.14), Vector3(0.34, 0.46, 0.17), 0.03)
	if "engine" in ups:
		b.raw(Color(0.3, 0.3, 0.31), 0.35, 0.8)
		if kind != "truck":
			b.cyl(Vector3(hw * 0.8, 0.5, hl * 0.4), Vector3(hw * 0.95, 0.75, hl + 0.1), 0.05, 9)
			b.cyl(Vector3(hw * 0.6, 0.5, hl * 0.4), Vector3(hw * 0.75, 0.75, hl + 0.1), 0.05, 9)
		else:
			for s: float in [-1.0, 1.0]:
				b.cyl(Vector3(s * 1.3, 1.9, 2.6), Vector3(s * 1.3, 3.0, 2.9), 0.09, 10)
	if b.tris > 0:
		K.mesh_node(root, "Extras", b.commit("extras"))
	# a gun where there wasn't one, or a grenade launcher instead of the machine gun
	var turret := root.get_node_or_null("Turret") as Node3D
	if "mount" in ups and turret == null:
		turret = K.node(root, "Turret", d["mount"])
		var t := K.MB.new()
		t.raw(IRON, 0.5, 0.5)
		t.cyl(Vector3(0, -0.04, 0), Vector3(0, 0.05, 0), 0.28, 16)
		t.cyl(Vector3(0, 0.05, 0), Vector3(0, 0.2, 0), 0.04, 8)
		t.raw(RUST, 0.85, 0.3)
		t.push_at(Vector3(0, 0.3, -0.34), Basis(Vector3.RIGHT, 0.1))
		for s: float in [-1.0, 1.0]:
			t.bbox(Vector3(s * 0.24, 0.02, 0), Vector3(0.3, 0.34, 0.02), 0.006)
		t.pop()
		K.mesh_node(turret, "TurretMesh", t.commit("mount"))
		var gun := K.node(turret, "Gun", Vector3(0, 0.26, -0.05))
		var g := K.MB.new()
		G.mg(g, Vector3.ZERO, 1.35, true)
		K.mesh_node(gun, "GunMesh", g.commit("mountgun"))
		K.marker(gun, "Muzzle1", Vector3(0, 0.01, -1.35))
	if "nade" in ups and turret:
		var gun := turret.get_node("Gun") as Node3D
		for c in gun.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).visible = false
		var g := K.MB.new()
		g.raw(Color(0.12, 0.13, 0.1), 0.5, 0.5)
		g.bbox(Vector3(0, 0, 0.1), Vector3(0.2, 0.2, 0.6), 0.02)
		g.cyl(Vector3(0, 0.02, -0.2), Vector3(0, 0.02, -0.95), 0.06, 12)
		g.cyl(Vector3(0, 0.02, -0.85), Vector3(0, 0.02, -0.97), 0.078, 12)
		g.raw(G.OLIVE, 0.8)
		g.cyl(Vector3(-0.2, -0.05, -0.02), Vector3(-0.2, -0.05, 0.24), 0.17, 14)
		K.mesh_node(gun, "Nade", g.commit("nade"))
		(gun.get_node("Muzzle1") as Node3D).position = Vector3(0, 0.02, -0.97)
