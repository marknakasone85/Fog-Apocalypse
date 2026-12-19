extends Node3D
## The monsters' cave: a hill in the north-west corner with tunnels, two nests and the Mother's chamber at the end.
## The whole thing is two height maps: the rock over your head and the hill outside. The way in is grown shut until
## somebody blows it open (open_up()).

const Kit := preload("res://scripts/game/kit.gd")
const LO := -130.0
const HI := -70.0
const BACK := -150.0              # where the hill ends on the far side
const MOUTH := Vector2(-75, -75)
const OUT := Vector2(0.7071, 0.7071)
const DEN := Vector3(-110, 0, -110)         # the middle of the chamber
const THRONE := Vector3(-115.5, 0, -115.5)   # where she sits
const HEART := Color(0.9, 0.16, 0.06)
## Tunnels and rooms: from, to, half width, height
const DUG := [
	[Vector2(-70, -70), Vector2(-85, -82), 2.9, 4.0],
	[Vector2(-85, -82), Vector2(-83, -95), 2.7, 3.7],
	[Vector2(-80, -102), Vector2(-81, -102), 5.4, 4.8],
	[Vector2(-83, -95), Vector2(-96, -93), 2.8, 3.8],
	[Vector2(-96, -93), Vector2(-98, -83), 2.5, 3.6],
	[Vector2(-99, -81), Vector2(-100, -80), 4.8, 4.6],
	[Vector2(-96, -93), Vector2(-104, -103), 3.3, 4.6],
	[Vector2(-110, -110), Vector2(-112, -112), 14.0, 10.5],
	[Vector2(-116, -101), Vector2(-120, -90), 2.6, 4.0],          # behind the curtain: the lab
	[Vector2(-119.5, -87), Vector2(-120.5, -87), 6.6, 5.6],
]
const LAB := Vector3(-120, 0, -87)
const SOURCE := Vector3(-122.6, 0, -84.8)
const LOG := Vector3(-116.2, 1.2, -84.6)       # the recorder
const CRATE := Vector3(-116.4, 0.6, -89.4)     # blast charges, left by whoever tried before you
const EGGS := [Vector3(-79, 0, -104), Vector3(-76.8, 0, -101), Vector3(-82.5, 0, -105), Vector3(-101.5, 0, -78.5), Vector3(-98, 0, -78.5), Vector3(-102.4, 0, -82),
	Vector3(-103, 0, -113), Vector3(-101.6, 0, -109.5), Vector3(-113, 0, -102), Vector3(-109, 0, -100.6), Vector3(-105, 0, -117.5), Vector3(-118, 0, -105)]
const GUARDS := [Vector3(-84, 0, -88), Vector3(-81, 0, -100), Vector3(-90, 0, -94), Vector3(-99, 0, -82), Vector3(-101, 0, -99)]

var plug: Node3D
var curtain: Node3D             # hides the lab until the Mother is dead
var source: Node3D
var fog_mat: FogMaterial
var lamps: Array = []
var noise := FastNoiseLite.new()
var faces := PackedVector3Array()
var _t := 0.0


## Is this point in the cave (not just near the hill)?
static func inside(p: Vector3) -> bool:
	return p.x < -74.0 and p.z < -74.0 and p.x > LO and p.z > LO and Vector2(p.x, p.z).distance_to(MOUTH) > 0.5 and (Vector2(p.x, p.z) - MOUTH).dot(OUT) < 0.0


## Is this point under, on or right by the hill (so nothing else gets built there)?
static func near(p: Vector2, gap := 0.0) -> bool:
	return p.x < HI + gap and p.y < HI + gap and p.x > BACK - gap and p.y > BACK - gap


func roof(x: float, z: float) -> float:
	var q := Vector2(x, z)
	if (q - MOUTH).dot(OUT) > 0.6:
		return 0.0
	q += Vector2(noise.get_noise_2d(x * 5.0, z * 5.0), noise.get_noise_2d(x * 5.0 + 90.0, z * 5.0)) * 1.3
	var h := 0.0
	for d: Array in DUG:
		var c := Geometry2D.get_closest_point_to_segment(q, d[0], d[1])
		var k: float = q.distance_to(c) / d[2]
		if k < 1.0:
			h = maxf(h, d[3] * pow(1.0 - k * k * k, 0.45))
	return h + (noise.get_noise_2d(x * 9.0, z * 9.0) * 0.9 if h > 1.0 else 0.0)


func hill(x: float, z: float) -> float:
	var e := minf(minf(HI - x, HI - z), minf(x - BACK, z - BACK))
	var h := 16.0 * smoothstep(-0.5, 15.0, e) + noise.get_noise_2d(x * 2.2, z * 2.2) * 4.5 * smoothstep(0.0, 6.0, e) - 0.15
	return maxf(h, roof(x, z) + 1.1) if roof(x, z) > 0.3 else h


func build() -> void:
	name = "Cave"
	noise.seed = 12
	noise.frequency = 0.05
	_land()
	_bits()
	_lab()
	_air()


## The two height maps as one mesh, with its collider.
func _land() -> void:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	var n := int(HI - BACK)
	var r := {}
	var h := {}
	for i in n + 1:
		for j in n + 1:
			var x := BACK + i
			var z := BACK + j
			r[Vector2i(i, j)] = roof(x, z)
			h[Vector2i(i, j)] = hill(x, z)
	for i in n:
		for j in n:
			var c: Array = [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]
			var mid := Vector2(BACK + i + 0.5, BACK + j + 0.5)
			var hole := (mid - MOUTH).dot(OUT) > -0.4 and absf((mid - MOUTH).dot(OUT.orthogonal())) < 4.6
			var up: Array = []
			var dn: Array = []
			var any := false
			var cut := false                # at the mouth the roof just stops, so you can walk in
			for q: Vector2i in c:
				up.append(Vector3(BACK + q.x, h[q], BACK + q.y))
				dn.append(Vector3(BACK + q.x, maxf(r[q], -0.25) if r[q] > 0.0 else -0.25, BACK + q.y))
				any = any or r[q] > 0.0
				cut = cut or (Vector2(BACK + q.x, BACK + q.y) - MOUTH).dot(OUT) > 0.6
			if not hole:
				var top: float = (up[0].y + up[2].y) * 0.5
				b.raw(Color(0.24, 0.23, 0.19).lerp(Color(0.2, 0.19, 0.11), clampf(1.0 - top / 9.0, 0.0, 1.0)), 0.95)
				b.col.a = 0.8
				_quad(b, up, Vector3.UP)
			if any and not cut:
				# deeper in, the rock is grown over with something alive
				var deep := clampf(1.2 - mid.distance_to(Vector2(DEN.x, DEN.z)) / 34.0, 0.0, 1.0)
				deep = clampf(deep + noise.get_noise_2d(mid.x * 6.0, mid.y * 6.0) * 0.5, 0.0, 1.0)
				b.raw(Color(0.2, 0.18, 0.15).lerp(Color(0.2, 0.05, 0.045), deep), lerpf(0.9, 0.45, deep))
				b.col.a = 0.8 if deep < 0.45 else 0.9
				_quad(b, dn, Vector3.DOWN)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit("cave")
	mi.mesh.surface_set_material(0, Kit.material())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(mi)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)


func _quad(b, q: Array, look: Vector3) -> void:
	for t: Array in [[0, 1, 2], [0, 2, 3]]:
		b.tri(q[t[0]], q[t[1]], q[t[2]], look)
		var n: Vector3 = (q[t[1]] - q[t[0]]).cross(q[t[2]] - q[t[0]])
		# Godot's front faces are clockwise
		if n.dot(look) > 0.0:
			faces.append_array([q[t[0]], q[t[2]], q[t[1]]])
		else:
			faces.append_array([q[t[0]], q[t[1]], q[t[2]]])


## Boulders round the mouth, bones on the floor, roots of flesh, and the plug.
func _bits() -> void:
	var k := Kit.new(self, "Bits")
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var side := Vector3(OUT.y, 0, -OUT.x)
	var m := Vector3(MOUTH.x, 0, MOUTH.y)
	var out := Vector3(OUT.x, 0, OUT.y)
	for s: float in [-1.0, 1.0]:
		for i in 7:
			var at := m + side * s * rng.randf_range(3.7, 6.0) + out * (i * 0.9 - 1.0) + Vector3(0, rng.randf_range(-0.2, 2.6) * (1.0 - i / 8.0), 0)
			var r := rng.randf_range(0.8, 1.7)
			k.mat(Color(0.25, 0.24, 0.2), "plain", 0.95)
			k.b.col.a = 0.8
			k.b.sphere(at, r, 9, 6, Vector3(1.0, rng.randf_range(0.7, 1.1), rng.randf_range(0.8, 1.2)))
			k.collide(at, Vector3.ONE * r * 1.3)
	for i in 5:
		var at := m + side * (i - 2) * 1.5 + Vector3(0, 4.6 + rng.randf_range(-0.3, 0.5), 0) - out * 0.4
		k.mat(Color(0.23, 0.22, 0.19), "plain", 0.95)
		k.b.col.a = 0.8
		k.b.sphere(at, rng.randf_range(0.9, 1.5), 9, 6)
	# bones
	for i in 60:
		var d: Array = DUG[rng.randi() % DUG.size()]
		var p: Vector2 = (d[0] as Vector2).lerp(d[1], rng.randf()) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * d[2] * 0.7
		if (p - MOUTH).dot(OUT) > -1.0:
			continue
		var at := Vector3(p.x, 0.03, p.y)
		k.mat(Color(0.62, 0.57, 0.44), "plain", 0.7, 0.0, 0.3)
		var a := rng.randf() * TAU
		if i % 4 == 0:
			k.b.sphere(at + Vector3(0, 0.07, 0), 0.1, 10, 6, Vector3(0.85, 0.95, 1.15))
			k.mat(Color(0.05, 0.03, 0.03), "plain", 0.9, 0.0, 0.0)
			for s: float in [-0.04, 0.04]:
				k.b.sphere(at + Vector3(cos(a) * 0.09 - sin(a) * s, 0.08, sin(a) * 0.09 + cos(a) * s), 0.024, 6, 4)
		else:
			var e := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.12, 0.24)
			k.b.cyl(at - e, at + e, 0.018, 6)
			k.b.sphere(at - e, 0.03, 6, 4)
			k.b.sphere(at + e, 0.03, 6, 4)
	# pillars of grown flesh in the chamber: something to hide behind
	for e: Array in [[Vector3(-104.5, 0, -106), 0.8], [Vector3(-111.5, 0, -103.8), 0.9], [Vector3(-103.6, 0, -112.2), 0.7], [Vector3(-117.5, 0, -108.2), 0.75]]:
		k.mat(Color(0.24, 0.07, 0.06), "plain", 0.5)
		k.b.col.a = 0.9
		var at: Vector3 = e[0]
		var r: float = e[1]
		k.b.lathe_on(at - Vector3(0, 0.1, 0), Vector3.UP, PackedVector2Array([Vector2(r * 1.8, 0), Vector2(r * 1.1, 0.7), Vector2(r * 0.8, 2.4), Vector2(r * 0.75, 4.5), Vector2(r * 1.2, 7.0), Vector2(r * 2.4, 9.5)]), 11)
		k.collide(at + Vector3(0, 1.6, 0), Vector3(r * 1.9, 3.2, r * 1.9))
	k.done()
	for e: Array in k.boxes:
		var bm := BoxMesh.new()
		bm.size = e[1]
		for f in bm.get_faces():
			faces.append((e[0] as Transform3D) * f)
	# the way in, grown shut
	var pk := Kit.new(self, "Plug", m - out * 0.9, atan2(OUT.x, OUT.y))
	plug = pk.root
	for i in 26:
		pk.mat(Color(0.27, 0.08, 0.06) if i % 3 else Color(0.5, 0.44, 0.33), "plain", 0.5)
		pk.b.col.a = 0.9 if i % 3 else 0.8
		pk.b.sphere(Vector3(rng.randf_range(-2.6, 2.6), rng.randf_range(0.0, 3.9), rng.randf_range(-0.3, 0.3)), rng.randf_range(0.6, 1.05), 9, 6, Vector3(1.0, rng.randf_range(0.7, 1.3), 0.7))
	pk.collide(Vector3(0, 2, 0), Vector3(6.6, 4.6, 1.2), Basis.IDENTITY, false)
	pk.done()


## Station 9: what's left of the lab where it began. The tank, the drums, the recorder.
func _lab() -> void:
	var k := Kit.new(self, "Lab")
	k.b.dirt_top = 1.0
	k.mat(Color(0.36, 0.38, 0.37), "tiles", 0.5)
	k.look(LAB + Vector3(0, 0.0, 0), Vector3(10.5, 0.05, 10.5))
	# the tank: steel, split open, with the thing growing out of it
	var at := SOURCE
	k.mat(Color(0.34, 0.37, 0.38), "metal", 0.4, 0.7)
	k.b.lathe_on(at, Vector3.UP, PackedVector2Array([Vector2(1.7, 0.0), Vector2(1.75, 0.25), Vector2(1.35, 0.4), Vector2(1.35, 1.5), Vector2(1.2, 1.7)]), 18)
	k.mat(Color(0.6, 0.5, 0.1), "plain", 0.6, 0.3)
	k.b.lathe_on(at, Vector3.UP, PackedVector2Array([Vector2(1.37, 0.9), Vector2(1.39, 1.0), Vector2(1.37, 1.1)]), 18)
	for i in 5:
		var a := TAU * i / 5.0 + 0.4
		k.mat(Color(0.3, 0.32, 0.33), "metal", 0.4, 0.7)
		k.b.push_at(at + Vector3(cos(a) * 1.35, 1.7, sin(a) * 1.35), Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.45 - 0.15 * (i % 3)))
		k.b.box(Vector3(0, 0.6, 0), Vector3(0.07, 1.3, 1.1))
		k.b.pop()
	k.collide(at + Vector3(0, 1.0, 0), Vector3(2.6, 2.0, 2.6))
	# drums of Compound K, burst
	for i in 11:
		var p := LAB + Vector3(-1.5 + (i % 4) * 0.75, 0.0, -4.2 + (i / 4) * 0.72)
		k.mat(Color(0.12, 0.3, 0.2) if i % 3 else Color(0.6, 0.5, 0.1), "metal", 0.5, 0.4)
		if i in [6, 9, 10]:
			k.b.cyl(p + Vector3(0.5, 0.3, 0.7), p + Vector3(1.3, 0.3, 1.1), 0.29, 14)
		else:
			k.b.cyl(p, p + Vector3(0, 0.88, 0), 0.29, 14)
	k.collide(LAB + Vector3(-0.4, 0.5, -3.6), Vector3(3.0, 1.0, 1.9))
	k.glow(Color(0.35, 0.9, 0.2), 0.12)
	k.b.cyl(LAB + Vector3(0.9, 0.028, -1.6), LAB + Vector3(0.9, 0.034, -1.6), 1.0, 14)
	k.b.cyl(LAB + Vector3(-0.2, 0.028, -2.0), LAB + Vector3(-0.2, 0.033, -2.0), 0.7, 12)
	# desk and recorder
	k.mat(Color(0.4, 0.42, 0.4), "plain", 0.5, 0.4)
	k.solid(Vector3(LOG.x + 0.1, 0.45, LOG.z), Vector3(0.8, 0.9, 1.8))
	k.mat(Color(0.14, 0.15, 0.14), "plain", 0.5, 0.4, 0.0)
	k.look(Vector3(LOG.x + 0.1, 1.08, LOG.z), Vector3(0.5, 0.36, 0.7))
	k.glow(Color(0.4, 1.0, 0.45), 0.35)
	k.look(Vector3(LOG.x - 0.16, 1.1, LOG.z), Vector3(0.012, 0.24, 0.42))
	# a crate of charges
	k.mat(Color(0.2, 0.24, 0.13), "plain", 0.8, 0.1)
	k.solid(Vector3(CRATE.x, 0.28, CRATE.z), Vector3(0.9, 0.56, 1.3))
	k.mat(Color(0.65, 0.12, 0.08), "plain", 0.6)
	for i in 4:
		k.b.cyl(Vector3(CRATE.x - 0.2, 0.62, CRATE.z - 0.4 + i * 0.26), Vector3(CRATE.x + 0.2, 0.62, CRATE.z - 0.4 + i * 0.26), 0.05, 8)
	# steel ribs: this was built, not grown
	for i in 3:
		var z := LAB.z - 3.2 + i * 3.2
		k.mat(Color(0.28, 0.29, 0.28), "metal", 0.5, 0.6)
		for s: float in [-1.0, 1.0]:
			k.look(Vector3(LAB.x + s * 4.9, 1.6, z), Vector3(0.22, 3.2, 0.3), Basis(Vector3.BACK, s * 0.16))
	k.done()
	for e: Array in k.boxes:
		var bm := BoxMesh.new()
		bm.size = e[1]
		for f in bm.get_faces():
			faces.append((e[0] as Transform3D) * f)
	var sign_ := Label3D.new()
	sign_.text = "STATION 9\nLOWER LEVEL\nBIOLOGICAL SAMPLES"
	sign_.font_size = 48
	sign_.pixel_size = 0.005
	sign_.modulate = Color(0.75, 0.7, 0.5)
	sign_.shaded = true
	sign_.position = Vector3(LAB.x + 4.5, 2.3, LAB.z + 0.4)
	sign_.rotation.y = -PI * 0.5
	add_child(sign_)
	# the source
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	for i in 22:
		b.raw(Color(0.45, 0.8, 0.12).lerp(Color(0.8, 0.75, 0.15), rng.randf()), 0.2, 0.0, rng.randf_range(0.04, 0.2))
		b.col.a = 0.7
		var y := rng.randf_range(0.0, 2.4)
		var r := (1.0 - y / 3.4) * 1.0
		var a := rng.randf() * TAU
		b.sphere(Vector3(cos(a) * r * 0.7, y, sin(a) * r * 0.7), rng.randf_range(0.28, 0.62), 10, 6, Vector3(1.0, rng.randf_range(0.9, 1.5), 1.0))
	for i in 12:                                             # roots, over the edge and into the rock
		var a := TAU * i / 12.0 + rng.randf_range(-0.2, 0.2)
		b.raw(Color(0.3, 0.42, 0.08), 0.35, 0.0, 0.03)
		b.col.a = 0.7
		var q := Vector3(cos(a) * 1.0, 0.5, sin(a) * 1.0)
		var l := Vector3(cos(a) * 1.75, -0.4, sin(a) * 1.75)
		var m := Vector3(cos(a + 0.2) * 3.2, -1.3, sin(a + 0.2) * 3.2)
		b.cyl(q, l, 0.16, 7, false, 0.12)
		b.cyl(l, m, 0.12, 7, false, 0.05)
	source = Node3D.new()
	source.position = SOURCE + Vector3(0, 1.45, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit("source")
	mi.mesh.surface_set_material(0, Kit.creature_material())
	source.add_child(mi)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.6, 1.0, 0.2)
	glow.light_energy = 3.0
	glow.omni_range = 11.0
	glow.position = Vector3(0.8, 1.6, 0)
	glow.light_volumetric_fog_energy = 2.5
	source.add_child(glow)
	source.set_meta("glow", glow)
	add_child(source)
	# the curtain of flesh across the passage
	var dir := Vector2(-4, 11).normalized()
	var ck := Kit.new(self, "Curtain", Vector3(-117.9, 0, -95.6), atan2(dir.x, dir.y))
	curtain = ck.root
	for i in 22:
		ck.mat(Color(0.26, 0.06, 0.05), "plain", 0.4)
		ck.b.col.a = 0.9
		ck.b.sphere(Vector3(rng.randf_range(-2.3, 2.3), rng.randf_range(0.0, 3.8), rng.randf_range(-0.2, 0.2)), rng.randf_range(0.6, 1.0), 9, 6, Vector3(1.0, 1.3, 0.5))
	ck.collide(Vector3(0, 2, 0), Vector3(6.4, 4.6, 1.0), Basis.IDENTITY, false)
	ck.done()


## She's dead: the wall of flesh behind her tears open.
func open_lab() -> void:
	if curtain:
		curtain.queue_free()
		curtain = null


func _air() -> void:
	fog_mat = FogMaterial.new()
	fog_mat.density = -0.04
	for e: Array in [[Vector3(-110, 4, -110), Vector3(32, 14, 32), 0.0], [Vector3(-80, 2, -78), Vector3(5, 5, 15), 0.88], [Vector3(-84, 2, -90), Vector3(6, 5, 18), 0.1], [Vector3(-80.5, 2, -102), Vector3(11, 6, 11), 0.0],
			[Vector3(-119.5, 2.5, -89), Vector3(14, 7, 16), 0.0], [Vector3(-90, 2, -94), Vector3(16, 5, 6), 0.0], [Vector3(-98.5, 2, -85), Vector3(9, 6, 18), 0.0], [Vector3(-100, 2, -98), Vector3(7, 5, 14), 0.68]]:
		var fv := FogVolume.new()
		fv.position = e[0]
		fv.size = e[1]
		fv.rotation.y = e[2]
		fv.material = fog_mat
		add_child(fv)
	for e: Array in [[Vector3(-84.5, 2.4, -84), 1.0, 7.0], [Vector3(-80, 2.6, -102), 1.6, 9.0], [Vector3(-90, 2.4, -94), 1.0, 7.0], [Vector3(-99.5, 2.6, -80.5), 1.6, 9.0], [Vector3(-102, 3.0, -101), 1.2, 9.0],
			[Vector3(-106, 6.5, -104), 2.2, 16.0], [Vector3(-117, 5.0, -117), 3.0, 17.0]]:
		var l := OmniLight3D.new()
		l.position = e[0]
		l.light_color = Color(1.0, 0.34, 0.16)
		l.light_energy = e[1]
		l.omni_range = e[2]
		l.light_volumetric_fog_energy = 1.4
		l.set_meta("e", e[1])
		l.distance_fade_enabled = true
		l.distance_fade_begin = 45.0
		add_child(l)
		lamps.append(l)
	var probe := ReflectionProbe.new()
	probe.position = Vector3(-101, 6, -101)
	probe.size = Vector3(52, 13, 52)
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.5, 0.2, 0.16)
	probe.ambient_color_energy = 0.12
	probe.intensity = 0.1
	add_child(probe)


func open_up() -> void:
	if plug:
		plug.queue_free()
		plug = null


func show_state(density: float, delta: float) -> void:
	_t += delta
	fog_mat.density = -density * 0.82
	if source:
		var s := 1.0 + 0.05 * sin(_t * 2.4) + 0.03 * sin(_t * 5.1)
		source.scale = Vector3(s, 2.0 - s, s)
		(source.get_meta("glow") as OmniLight3D).light_energy = 2.4 + 1.2 * sin(_t * 2.4)
	for i in lamps.size():          # it all beats, slowly, like one big heart
		(lamps[i] as OmniLight3D).light_energy = float(lamps[i].get_meta("e")) * (0.72 + 0.4 * pow(maxf(0.0, sin(_t * 2.4 - i * 0.45)), 3.0))
