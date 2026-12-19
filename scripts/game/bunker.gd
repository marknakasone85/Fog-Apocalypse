extends Node3D
## The bunker: two windows, one door, guns downstairs, food and water upstairs. Origin = the middle of the ground
## floor; the door faces +z. This file only builds it and moves the door and shutters; the rules are in game.gd.

const GD := preload("res://scripts/data/game_data.gd")
const Kit := preload("res://scripts/game/kit.gd")
const Soldier := preload("res://scripts/battle/models_soldier.gd")
const Props := preload("res://scripts/game/props.gd")

const HX := 5.0                 # half the inside width
const HZ := 4.0                 # half the inside depth
const T := 0.5                  # wall thickness
const H1 := 3.0                 # ceiling of the ground floor
const F2 := 3.2                 # the upstairs floor
const H2 := 5.8                 # ceiling upstairs
const DOOR_W := 1.7
const DOOR_H := 2.3
const DOOR_POS := Vector3(0, 1.15, 4.25)
const WIN_Y := Vector2(1.05, 1.95)
const STAIR_Z := -3.2             # the stairs run along the back wall
const STAIR_W := 1.6              # wide enough for a raider (path-finding needs 1.5)
const CONCRETE := Color(0.5, 0.5, 0.46)
const PANTRY := Vector3(3.6, 3.2, 0.6)        # where raiders go

var kit: Kit
var door: Node3D
var door_shape: CollisionShape3D
var shutters: Array = []        # [node, collision shape, closed (0..1)]
var fog_mat: FogMaterial
var lamps: Array = []
var alarm_lamp: OmniLight3D
var door_lamp: OmniLight3D
var beacon: SpotLight3D
var beacon_lamp: OmniLight3D
var food_cans: MultiMeshInstance3D
var water_jugs: MultiMeshInstance3D
var masks_shown: Array = []
var medikits_shown: Array = []
var intel_shown: Array = []
var walls := {}                 # gun id -> the one on the wall
var blackout := 0.0             # seconds the lamps stay dead
var uses: Array = []            # things you can press E on: {kind, pos, n}
var _open := 0.0
var _broken := 0.0
var _t := 0.0


## Is this point inside the bunker's rooms?
static func inside(p: Vector3) -> bool:
	return absf(p.x) < HX + 0.1 and absf(p.z) < HZ + 0.1 and p.y > -0.5 and p.y < H2 + 0.3


func build() -> void:
	name = "Bunker"
	kit = Kit.new(self, "Shell")
	_shell()
	_stairs()
	_ground_floor()
	_upstairs()
	_outside()
	kit.done()
	_door()
	_shutter(Vector3(-3.0, 0, HZ + 0.36), false)
	_shutter(Vector3(HX + 0.36, 0, 1.1), true)
	_lights()
	_fog_box()


func _shell() -> void:
	var k := kit
	k.mat(CONCRETE, "concrete", 0.9)
	var ox := HX + T
	var oz := HZ + T
	var top := H2 + 0.35
	var m := T * 0.5
	var w := WIN_Y
	# front (door and a window), back, left, right (a window)
	k.wall(Vector2(-ox, HZ + m), Vector2(ox, HZ + m), 0.0, top, T, [[ox - 3.9, ox - 2.1, w.x, w.y], [ox - DOOR_W * 0.5, ox + DOOR_W * 0.5, 0.0, DOOR_H]])
	k.wall(Vector2(-ox, -HZ - m), Vector2(ox, -HZ - m), 0.0, top, T)
	k.wall(Vector2(-HX - m, -HZ), Vector2(-HX - m, HZ), 0.0, top, T)
	k.wall(Vector2(HX + m, -HZ), Vector2(HX + m, HZ), 0.0, top, T, [[HZ + 0.2, HZ + 2.0, w.x, w.y]])
	# roof with a low wall round it
	k.solid(Vector3(0, H2 + 0.175, 0), Vector3(ox * 2, 0.35, oz * 2))
	for s: float in [-1.0, 1.0]:
		k.look(Vector3(0, top + 0.25, s * (oz - 0.15)), Vector3(ox * 2, 0.5, 0.3))
		k.look(Vector3(s * (ox - 0.15), top + 0.25, 0), Vector3(0.3, 0.5, oz * 2 - 0.6))
	# the upstairs floor, with a hole for the stairs
	k.mat(Color(0.42, 0.42, 0.4), "concrete", 0.85, 0.0, 0.0)
	var y := (H1 + F2) * 0.5
	var th := F2 - H1
	k.solid(Vector3(0, y, 0.8), Vector3(HX * 2, th, 6.4))
	k.solid(Vector3(2.65, y, STAIR_Z), Vector3(4.7, th, STAIR_W))
	k.solid(Vector3(-4.15, y, STAIR_Z), Vector3(1.7, th, STAIR_W))
	# the ground floor (only to look at: the ground is the collider)
	k.mat(Color(0.36, 0.37, 0.35), "tiles", 0.6, 0.0, 0.0)
	k.look(Vector3(0, 0.0, 0), Vector3(HX * 2, 0.05, HZ * 2))
	k.look(Vector3(0, 0.0, HZ + 0.25), Vector3(DOOR_W, 0.05, T))
	# painted band round the walls, and steel frames
	k.mat(Color(0.2, 0.27, 0.2), "plain", 0.7, 0.0, 0.0)
	k.look(Vector3(0, 0.5, -HZ + 0.008), Vector3(HX * 2, 1.0, 0.016))
	k.look(Vector3(-HX + 0.008, 0.5, 0), Vector3(0.016, 1.0, HZ * 2))
	k.look(Vector3(HX - 0.008, 0.5, 0), Vector3(0.016, 1.0, HZ * 2))
	k.look(Vector3(-2.925, 0.5, HZ - 0.008), Vector3(4.15, 1.0, 0.016))
	k.look(Vector3(2.925, 0.5, HZ - 0.008), Vector3(4.15, 1.0, 0.016))
	k.mat(Color(0.22, 0.23, 0.22), "plain", 0.5, 0.6, 0.0)
	for s: float in [-1.0, 1.0]:
		k.look(Vector3(s * (DOOR_W * 0.5 + 0.05), DOOR_H * 0.5, 4.25), Vector3(0.1, DOOR_H, 0.56))
		k.look(Vector3(-3.0 + s * 0.94, 1.5, 4.25), Vector3(0.1, 1.0, 0.56))
		k.look(Vector3(5.25, 1.5, 1.1 + s * 0.94), Vector3(0.56, 1.0, 0.1))
	k.look(Vector3(0, DOOR_H + 0.05, 4.25), Vector3(DOOR_W + 0.2, 0.1, 0.56))
	for yy: float in [WIN_Y.x - 0.03, WIN_Y.y + 0.03]:
		k.look(Vector3(-3.0, yy, 4.25), Vector3(1.9, 0.07, 0.56))
		k.look(Vector3(5.25, yy, 1.1), Vector3(0.56, 0.07, 1.9))


func _stairs() -> void:
	var k := kit
	var x0 := 1.6
	var x1 := -3.3
	var n := 16
	k.mat(Color(0.33, 0.34, 0.33), "concrete", 0.8, 0.0, 0.0)
	for i in n:
		var a := lerpf(x0, x1, float(i) / n)
		var e := lerpf(x0, x1, float(i + 1) / n)
		var hy := F2 * float(i + 1) / n
		k.look(Vector3((a + e) * 0.5, hy * 0.5, STAIR_Z), Vector3(absf(e - a), hy, STAIR_W))
	k.mat(Color(0.7, 0.6, 0.15), "plain", 0.7, 0.0, 0.0)
	for i in n:
		k.look(Vector3(lerpf(x0, x1, float(i) / n) - 0.03, F2 * float(i + 1) / n + 0.003, STAIR_Z), Vector3(0.05, 0.008, STAIR_W - 0.02))
	# the ramp you really walk on, and solid blocks under it
	var run := x0 - x1
	var ang := atan2(F2, run)
	var length := sqrt(run * run + F2 * F2)
	var basis := Basis(Vector3.BACK, -ang)
	var mid := Vector3((x0 + x1) * 0.5, F2 * 0.5, STAIR_Z)
	k.collide(mid + basis * Vector3(0, -0.1, 0), Vector3(length, 0.2, STAIR_W), basis)
	for i in range(1, 8):
		var a := lerpf(x0, x1, i / 8.0)
		var e := lerpf(x0, x1, (i + 1) / 8.0)
		var hy := F2 * i / 8.0 - 0.12
		k.collide(Vector3((a + e) * 0.5, hy * 0.5, STAIR_Z), Vector3(absf(e - a), hy, STAIR_W))
	# rails
	k.mat(Color(0.55, 0.47, 0.12), "plain", 0.5, 0.4, 0.0)
	k.solid(Vector3(-1.5, F2 + 0.95, -2.37), Vector3(3.6, 0.06, 0.05))
	k.solid(Vector3(0.32, F2 + 0.95, STAIR_Z), Vector3(0.05, 0.06, STAIR_W))
	k.collide(Vector3(-1.5, F2 + 0.5, -2.37), Vector3(3.6, 1.0, 0.05))
	k.collide(Vector3(0.32, F2 + 0.5, STAIR_Z), Vector3(0.05, 1.0, STAIR_W))
	k.look(Vector3(-1.5, F2 + 0.5, -2.37), Vector3(3.6, 0.04, 0.04))
	for x: float in [-3.3, -2.4, -1.5, -0.6, 0.3]:
		k.look(Vector3(x, F2 + 0.48, -2.37), Vector3(0.05, 0.96, 0.05))


func _ground_floor() -> void:
	var k := kit
	# the gun wall
	k.mat(Color(0.3, 0.22, 0.13), "planks", 0.85, 0.0, 0.0)
	k.look(Vector3(-HX + 0.04, 1.65, 0.95), Vector3(0.06, 1.6, 4.9))
	for i in GD.GUN_ORDER.size():
		var id: String = GD.GUN_ORDER[i]
		var z := 2.95 - i * 0.92 if i < 5 else 2.95 - (i - 5) * 0.98
		var y := 2.02 if i < 5 else 1.38
		var m := gun_mesh(GD.GUNS[id]["model"])
		m.name = "Wall_" + id
		add_child(m)
		m.position = Vector3(-HX + 0.13, y, z + 0.1)
		walls[id] = m
		k.mat(Color(0.14, 0.14, 0.14), "plain", 0.5, 0.5, 0.0)
		for dz: float in [-0.16, 0.16]:
			k.look(Vector3(-HX + 0.1, y - 0.06, z + dz), Vector3(0.1, 0.03, 0.03))
		_label(GD.GUNS[id]["name"], Vector3(-HX + 0.085, y - 0.27, z), PI * 0.5, 0.0024)
		uses.append({"kind": "gun", "arg": id, "pos": Vector3(-HX + 0.2, y, z)})
	# ammo crates
	k.mat(Color(0.2, 0.24, 0.13), "plain", 0.8, 0.1, 0.0)
	k.solid(Vector3(-4.55, 0.25, 2.2), Vector3(0.7, 0.5, 1.1))
	k.solid(Vector3(-4.55, 0.22, 1.0), Vector3(0.65, 0.44, 0.9))
	k.look(Vector3(-4.6, 0.62, 2.3), Vector3(0.45, 0.24, 0.7))
	k.mat(Color(0.75, 0.6, 0.2), "plain", 0.35, 0.8, 0.0)
	for i in 7:
		k.b.cyl(Vector3(-4.7 + 0.07 * (i % 3), 0.44, 0.75 + 0.08 * i), Vector3(-4.7 + 0.07 * (i % 3), 0.56, 0.75 + 0.08 * i), 0.018, 6)
	_label("AMMO", Vector3(-4.19, 0.3, 2.2), PI * 0.5, 0.006)
	uses.append({"kind": "ammo", "pos": Vector3(-4.4, 0.6, 1.7)})
	# the armour stand
	k.mat(Color(0.12, 0.12, 0.12), "plain", 0.6, 0.4, 0.0)
	k.b.cyl(Vector3(-4.4, 0.0, -1.75), Vector3(-4.4, 1.5, -1.75), 0.03, 8)
	k.b.cyl(Vector3(-4.4, 0.0, -1.75), Vector3(-4.4, 0.04, -1.75), 0.24, 14)
	k.mat(Color(0.2, 0.24, 0.16), "plain", 0.9, 0.0, 0.0)
	k.b.bbox(Vector3(-4.4, 1.2, -1.75), Vector3(0.28, 0.56, 0.46), 0.05)
	k.b.bbox(Vector3(-4.24, 1.2, -1.75), Vector3(0.07, 0.36, 0.34), 0.02)
	k.b.sphere(Vector3(-4.4, 1.66, -1.75), 0.15, 12, 6, Vector3(1.1, 0.9, 0.95))
	k.collide(Vector3(-4.4, 0.8, -1.75), Vector3(0.4, 1.6, 0.5))
	uses.append({"kind": "armor", "pos": Vector3(-4.35, 1.25, -1.75)})
	# the workbench
	k.mat(Color(0.34, 0.25, 0.15), "planks", 0.85, 0.0, 0.0)
	k.solid(Vector3(4.5, 0.86, -1.5), Vector3(1.0, 0.1, 2.4))
	k.mat(Color(0.2, 0.2, 0.2), "plain", 0.5, 0.5, 0.0)
	for zz: float in [-2.6, -0.4]:
		k.solid(Vector3(4.5, 0.4, zz), Vector3(0.9, 0.8, 0.12))
	k.look(Vector3(4.96, 1.6, -1.5), Vector3(0.05, 0.8, 2.2))
	k.mat(Color(0.6, 0.12, 0.1), "plain", 0.5, 0.2, 0.0)
	k.look(Vector3(4.6, 1.02, -2.3), Vector3(0.45, 0.22, 0.3))
	k.mat(Color(0.5, 0.5, 0.5), "plain", 0.35, 0.8, 0.0)
	for i in 6:
		k.look(Vector3(4.92, 1.5 + 0.06 * (i % 2), -2.3 + i * 0.3), Vector3(0.03, 0.34, 0.05))
		k.b.cyl(Vector3(4.35, 0.92, -1.9 + i * 0.22), Vector3(4.35, 0.97 + 0.02 * (i % 3), -1.9 + i * 0.22), 0.04, 8)
	_label("WORKBENCH", Vector3(4.93, 2.12, -1.5), -PI * 0.5, 0.004)
	uses.append({"kind": "bench", "pos": Vector3(4.35, 1.1, -1.5)})
	# the medikit cupboard
	k.mat(Color(0.8, 0.8, 0.76), "plain", 0.5, 0.1, 0.0)
	k.look(Vector3(3.4, 1.55, -3.92), Vector3(0.9, 0.8, 0.14))
	k.mat(Color(0.75, 0.08, 0.06), "plain", 0.5, 0.0, 0.0)
	k.look(Vector3(3.4, 2.13, -3.93), Vector3(0.26, 0.08, 0.03))
	k.look(Vector3(3.4, 2.13, -3.93), Vector3(0.08, 0.26, 0.032))
	for i in 6:
		var mk := Props.medikit()
		mk.position = Vector3(3.12 + 0.28 * (i % 3), 1.36 + 0.36 * (i / 3), -3.8)
		add_child(mk)
		medikits_shown.append(mk)
	uses.append({"kind": "medikits", "pos": Vector3(3.4, 1.5, -3.8)})
	# gas mask hooks by the door
	k.mat(Color(0.3, 0.22, 0.13), "planks", 0.85, 0.0, 0.0)
	k.look(Vector3(2.2, 1.75, HZ - 0.03), Vector3(1.5, 0.16, 0.05))
	for i in 4:
		var gm := Props.gas_mask()
		gm.position = Vector3(1.65 + i * 0.36, 1.58, HZ - 0.12)
		gm.rotation.y = 0.0
		add_child(gm)
		masks_shown.append(gm)
	_label("GAS MASKS", Vector3(2.2, 1.98, HZ - 0.02), PI, 0.003)
	uses.append({"kind": "masks", "pos": Vector3(2.2, 1.6, HZ - 0.1)})
	# a radio on a small table, and a rug
	k.mat(Color(0.3, 0.24, 0.16), "planks", 0.85, 0.0, 0.0)
	k.solid(Vector3(4.45, 0.4, 3.35), Vector3(0.9, 0.8, 1.0))
	k.mat(Color(0.16, 0.2, 0.14), "plain", 0.6, 0.3, 0.0)
	k.look(Vector3(4.55, 0.98, 3.35), Vector3(0.35, 0.34, 0.6))
	k.glow(Color(1.0, 0.65, 0.2), 0.25)
	k.look(Vector3(4.37, 1.02, 3.28), Vector3(0.01, 0.1, 0.28))
	k.mat(Color(0.28, 0.1, 0.08), "plain", 0.98, 0.0, 0.0)
	k.look(Vector3(0.2, 0.03, 0.3), Vector3(3.2, 0.012, 2.2))
	# the intel board: a map, photos, red string
	k.mat(Color(0.36, 0.26, 0.15), "planks", 0.9, 0.0, 0.0)
	k.look(Vector3(4.02, 1.85, HZ - 0.03), Vector3(1.5, 1.0, 0.05))
	k.mat(Color(0.55, 0.43, 0.28), "plain", 0.98, 0.0, 0.0)
	k.look(Vector3(4.02, 1.85, HZ - 0.062), Vector3(1.4, 0.9, 0.02))
	k.mat(Color(0.72, 0.69, 0.55), "plain", 0.95, 0.0, 0.0)
	k.look(Vector3(4.25, 1.88, HZ - 0.075), Vector3(0.66, 0.6, 0.008))
	k.mat(Color(0.3, 0.33, 0.2), "plain", 0.95, 0.0, 0.0)
	k.look(Vector3(4.3, 1.93, HZ - 0.081), Vector3(0.3, 0.2, 0.006), Basis(Vector3.BACK, 0.4))
	for i in 9:
		var page := Kit.new(self, "Page%d" % i, Vector3(3.48 + 0.21 * (i % 3), 2.12 - 0.25 * (i / 3), HZ - 0.085))
		page.mat([Color(0.8, 0.78, 0.7), Color(0.12, 0.12, 0.12), Color(0.7, 0.62, 0.4)][i % 3], "plain", 0.8, 0.0, 0.0)
		page.look(Vector3.ZERO, Vector3(0.15, 0.18, 0.006), Basis(Vector3.BACK, 0.12 * sin(i * 2.3)))
		page.mat(Color(0.7, 0.05, 0.04), "plain", 0.5, 0.0, 0.0)
		page.b.sphere(Vector3(0, 0.07, -0.008), 0.012, 6, 4)
		page.b.cyl(Vector3(0, 0.07, -0.01), Vector3(0.8 - 0.21 * (i % 3), -0.2 + 0.25 * (i / 3), -0.012), 0.003, 4)
		page.done(false)
		page.root.visible = false
		intel_shown.append(page.root)
	_label("INTEL", Vector3(4.02, 2.43, HZ - 0.02), PI, 0.0035)
	uses.append({"kind": "radio", "pos": Vector3(4.4, 1.0, 3.3)})
	uses.append({"kind": "intel", "pos": Vector3(4.02, 1.8, HZ - 0.1)})
	uses.append({"kind": "door", "pos": DOOR_POS})
	uses.append({"kind": "shutter", "arg": 0, "pos": Vector3(-3.0, 1.5, 4.0)})
	uses.append({"kind": "shutter", "arg": 1, "pos": Vector3(5.0, 1.5, 1.1)})


func _upstairs() -> void:
	var k := kit
	# food on the right-hand wall, water on the back wall
	k.mat(Color(0.32, 0.33, 0.32), "plain", 0.5, 0.5, 0.0)
	for s: float in [0.0, 1.0, 2.0, 3.0]:
		k.look(Vector3(4.68, F2 + 0.3 + s * 0.52, 0.6), Vector3(0.6, 0.04, 4.0))
		k.look(Vector3(2.9, F2 + 0.3 + s * 0.52, -3.68), Vector3(3.6, 0.04, 0.6))
	for z: float in [-1.4, 2.6]:
		k.look(Vector3(4.68, F2 + 1.0, z), Vector3(0.6, 2.0, 0.05))
	for x: float in [1.1, 4.7]:
		k.look(Vector3(x, F2 + 1.0, -3.68), Vector3(0.05, 2.0, 0.6))
	k.collide(Vector3(4.68, F2 + 1.0, 0.6), Vector3(0.6, 2.0, 4.05))
	k.collide(Vector3(2.9, F2 + 1.0, -3.68), Vector3(3.65, 2.0, 0.6))
	_label("FOOD", Vector3(4.35, F2 + 2.15, 0.6), -PI * 0.5, 0.006)
	_label("WATER", Vector3(2.9, F2 + 2.15, -3.36), 0.0, 0.006)
	food_cans = _stock(Props.can_mesh(), Vector3(4.6, F2 + 0.32, -1.2), Vector3(0, 0, 0.19), Vector3(0.22, 0, 0), 20)
	water_jugs = _stock(Props.bottle_mesh(), Vector3(1.3, F2 + 0.32, -3.6), Vector3(0.175, 0, 0), Vector3(0, 0, -0.2), 20)
	uses.append({"kind": "food", "pos": Vector3(4.4, F2 + 1.2, 0.6)})
	uses.append({"kind": "water", "pos": Vector3(2.9, F2 + 1.2, -3.4)})
	# the table
	k.mat(Color(0.36, 0.27, 0.17), "planks", 0.8, 0.0, 0.0)
	k.solid(Vector3(0.6, F2 + 0.74, 1.0), Vector3(1.9, 0.07, 1.0))
	for x: float in [-0.25, 1.45]:
		for z: float in [0.6, 1.4]:
			k.look(Vector3(x, F2 + 0.36, z), Vector3(0.08, 0.72, 0.08))
	k.collide(Vector3(0.6, F2 + 0.36, 1.0), Vector3(1.8, 0.7, 0.9))
	for z: float in [0.0, 2.0]:
		k.mat(Color(0.3, 0.22, 0.14), "planks", 0.8, 0.0, 0.0)
		k.solid(Vector3(0.6, F2 + 0.42, z), Vector3(1.7, 0.06, 0.34))
		for x: float in [-0.1, 1.3]:
			k.look(Vector3(x, F2 + 0.2, z), Vector3(0.06, 0.4, 0.3))
	k.mat(Color(0.75, 0.74, 0.7), "plain", 0.3, 0.0, 0.0)
	for x: float in [0.1, 1.1]:
		k.b.cyl(Vector3(x, F2 + 0.775, 0.8), Vector3(x, F2 + 0.79, 0.8), 0.12, 14)
		k.b.cyl(Vector3(x + 0.2, F2 + 0.775, 0.9), Vector3(x + 0.2, F2 + 0.87, 0.9), 0.035, 10)
	uses.append({"kind": "table", "pos": Vector3(0.6, F2 + 0.85, 1.0)})
	# bunk beds
	for i in 2:
		var z := 2.9 - i * 2.35          # (leaves room to walk off the stairs)
		for y: float in [0.35, 1.45]:
			k.mat(Color(0.25, 0.26, 0.25), "plain", 0.5, 0.5, 0.0)
			k.solid(Vector3(-4.45, F2 + y, z), Vector3(1.0, 0.08, 2.0))
			k.mat(Color(0.45, 0.44, 0.38), "plain", 0.95, 0.0, 0.0)
			k.b.bbox(Vector3(-4.45, F2 + y + 0.12, z), Vector3(0.94, 0.16, 1.92), 0.05)
			k.mat(Color(0.24, 0.3, 0.22) if i == 0 else Color(0.3, 0.2, 0.16), "plain", 0.98, 0.0, 0.0)
			k.b.bbox(Vector3(-4.45, F2 + y + 0.17, z - 0.35), Vector3(0.98, 0.12, 1.2), 0.04)
			k.mat(Color(0.7, 0.69, 0.64), "plain", 0.95, 0.0, 0.0)
			k.b.bbox(Vector3(-4.5, F2 + y + 0.24, z + 0.72), Vector3(0.6, 0.12, 0.36), 0.05)
		k.mat(Color(0.25, 0.26, 0.25), "plain", 0.5, 0.5, 0.0)
		for dx: float in [-0.48, 0.48]:
			for dz: float in [-0.98, 0.98]:
				k.look(Vector3(-4.45 + dx, F2 + 0.95, z + dz), Vector3(0.05, 1.9, 0.05))
		k.collide(Vector3(-4.45, F2 + 0.7, z), Vector3(1.0, 1.4, 2.0))


func _outside() -> void:
	var k := kit
	# sandbags by the door and under the front window
	k.mat(Color(0.4, 0.35, 0.24), "plain", 0.98)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for row in 3:
		for i in 5 - row:
			for s: float in [-1.0, 1.0]:
				k.b.push_at(Vector3(s * (2.3 + 0.28 * row + i * 0.56), 0.13 + row * 0.2, 6.6 + rng.randf_range(-0.05, 0.05)), Basis(Vector3.UP, rng.randf_range(-0.15, 0.15)))
				k.b.bbox(Vector3.ZERO, Vector3(0.58, 0.22, 0.36), 0.08)
				k.b.pop()
	for s: float in [-1.0, 1.0]:
		k.collide(Vector3(s * 3.4, 0.32, 6.6), Vector3(2.8, 0.64, 0.4))
	# roof: a vent, an aerial and the red beacon
	var top := H2 + 0.35
	k.mat(Color(0.34, 0.36, 0.34), "metal", 0.6, 0.5)
	k.look(Vector3(-3.4, top + 0.5, -2.2), Vector3(1.2, 1.0, 1.2))
	k.b.cyl(Vector3(2.8, top, -2.6), Vector3(2.8, top + 5.0, -2.6), 0.05, 8)
	k.b.cyl(Vector3(2.0, top + 4.2, -2.6), Vector3(3.6, top + 4.2, -2.6), 0.025, 6)
	k.b.cyl(Vector3(2.3, top + 3.5, -2.6), Vector3(3.3, top + 3.5, -2.6), 0.025, 6)
	k.mat(Color(0.2, 0.2, 0.2), "plain", 0.5, 0.5)
	k.b.cyl(Vector3(0, top, 0), Vector3(0, top + 1.2, 0), 0.09, 10)
	k.glow(Color(1.0, 0.1, 0.06), 0.8)
	k.b.sphere(Vector3(0, top + 1.36, 0), 0.17, 12, 8)
	# the warning sign over the door, and its lamp
	k.mat(Color(0.75, 0.62, 0.1), "plain", 0.7, 0.2, 0.4)
	k.look(Vector3(1.55, 1.7, HZ + T + 0.02), Vector3(0.6, 0.6, 0.03))
	_label("DANGER\nFALLOUT", Vector3(1.55, 1.7, HZ + T + 0.045), 0.0, 0.0042, Color(0.06, 0.05, 0.03))
	k.mat(Color(0.15, 0.15, 0.15), "plain", 0.5, 0.5)
	k.look(Vector3(0, 2.75, HZ + T + 0.16), Vector3(0.36, 0.1, 0.32))
	k.glow(Color(1.0, 0.85, 0.55), 0.7)
	k.look(Vector3(0, 2.69, HZ + T + 0.18), Vector3(0.24, 0.04, 0.2))


func _door() -> void:
	var dk := Kit.new(self, "Door", Vector3(0, 0, 4.25))
	door = dk.root
	dk.mat(Color(0.3, 0.32, 0.28), "plain", 0.55, 0.65, 0.5)
	dk.look(Vector3(0, 1.16, 0), Vector3(1.84, 2.32, 0.14))
	dk.mat(Color(0.22, 0.24, 0.21), "plain", 0.5, 0.7, 0.4)
	for y: float in [0.2, 1.16, 2.12]:
		dk.look(Vector3(0, y, 0), Vector3(1.8, 0.14, 0.2))
	for x: float in [-0.8, 0.8]:
		dk.look(Vector3(x, 1.16, 0), Vector3(0.12, 2.3, 0.2))
	for s: float in [-1.0, 1.0]:
		dk.b.lathe_on(Vector3(0, 1.16, s * 0.12), Vector3(0, 0, s), PackedVector2Array([Vector2(0.24, 0.0), Vector2(0.27, 0.03), Vector2(0.24, 0.06), Vector2(0.21, 0.03), Vector2(0.24, 0.0)]), 20)
		dk.look(Vector3(0, 1.16, s * 0.14), Vector3(0.46, 0.05, 0.03))
		dk.look(Vector3(0, 1.16, s * 0.14), Vector3(0.05, 0.46, 0.03))
	dk.done()
	door_shape = CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(DOOR_W + 0.1, DOOR_H + 0.1, 0.2)
	door_shape.shape = sh
	door_shape.position = Vector3(0, 1.16, 0)
	dk.body.add_child(door_shape)


func _shutter(at: Vector3, side: bool) -> void:
	var sk := Kit.new(self, "Shutter%d" % shutters.size(), at + Vector3(0, WIN_Y.y + 0.5, 0), PI * 0.5 if side else 0.0)
	sk.mat(Color(0.28, 0.3, 0.27), "metal", 0.55, 0.6, 0.0)
	sk.look(Vector3.ZERO, Vector3(1.86, 0.96, 0.06))
	sk.mat(Color(0.2, 0.21, 0.2), "plain", 0.5, 0.6, 0.0)
	sk.look(Vector3(0, -0.45, 0.02), Vector3(1.86, 0.08, 0.1))
	sk.done()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.86, 0.96, 0.08)
	cs.shape = sh
	cs.disabled = true
	sk.body.add_child(cs)
	shutters.append([sk.root, cs, 0.0])


func _lights() -> void:
	for p: Vector3 in [Vector3(-1.6, 2.72, 0.4), Vector3(2.9, 2.72, -1.4), Vector3(0.6, F2 + 2.2, 0.8)]:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(1.0, 0.8, 0.55)
		l.light_energy = 1.7
		l.omni_range = 8.0
		l.omni_attenuation = 1.3
		l.shadow_enabled = lamps.size() != 1
		l.light_volumetric_fog_energy = 0.6
		add_child(l)
		lamps.append(l)
		var k := Kit.new(self, "Lamp%d" % lamps.size(), p)
		k.glow(Color(1.0, 0.85, 0.6), 0.6)
		k.b.sphere(Vector3(0, 0.06, 0), 0.07, 10, 6)
		k.mat(Color(0.12, 0.12, 0.12), "plain", 0.5, 0.5, 0.0)
		k.b.cyl(Vector3(0, 0.1, 0), Vector3(0, 0.3, 0), 0.02, 6)
		k.b.lathe_on(Vector3(0, 0.1, 0), Vector3.UP, PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.05, 0.1)]), 16)
		k.done(false)
	alarm_lamp = OmniLight3D.new()
	alarm_lamp.position = Vector3(0, 2.6, 3.4)
	alarm_lamp.light_color = Color(1.0, 0.1, 0.05)
	alarm_lamp.light_energy = 0.0
	alarm_lamp.omni_range = 8.0
	add_child(alarm_lamp)
	door_lamp = OmniLight3D.new()
	door_lamp.position = Vector3(0, 2.5, HZ + T + 0.5)
	door_lamp.light_color = Color(1.0, 0.82, 0.55)
	door_lamp.light_energy = 1.4
	door_lamp.omni_range = 9.0
	door_lamp.light_volumetric_fog_energy = 1.6
	add_child(door_lamp)
	# the red beacon turns on the roof, so you can find your way home
	beacon = SpotLight3D.new()
	beacon.position = Vector3(0, H2 + 1.75, 0)
	beacon.light_color = Color(1.0, 0.12, 0.06)
	beacon.light_energy = 14.0
	beacon.spot_range = 55.0
	beacon.spot_angle = 11.0
	beacon.light_volumetric_fog_energy = 3.0
	add_child(beacon)
	beacon_lamp = OmniLight3D.new()
	beacon_lamp.position = beacon.position
	beacon_lamp.light_color = beacon.light_color
	beacon_lamp.light_energy = 1.5
	beacon_lamp.omni_range = 12.0
	beacon_lamp.light_volumetric_fog_energy = 2.5
	add_child(beacon_lamp)
	# the daylight doesn't reach in here
	var probe := ReflectionProbe.new()
	probe.position = Vector3(0, H2 * 0.5, 0)
	probe.size = Vector3(HX * 2 + 0.3, H2 + 0.3, HZ * 2 + 0.3)
	probe.interior = true
	probe.box_projection = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.75, 0.62, 0.48)
	probe.ambient_color_energy = 0.22
	probe.intensity = 0.4
	add_child(probe)


## Takes the fog out of the rooms (a negative fog box); letting the fog in turns it round.
func _fog_box() -> void:
	var fv := FogVolume.new()
	fv.name = "Air"
	fv.position = Vector3(0, H2 * 0.5, 0)
	fv.size = Vector3(HX * 2 + 0.5, H2 + 0.5, HZ * 2 + 0.5)
	fog_mat = FogMaterial.new()
	fog_mat.density = -1.0
	fog_mat.albedo = Color(0.7, 0.75, 0.45)
	fog_mat.edge_fade = 0.02
	fv.material = fog_mat
	add_child(fv)


## Cans and bottles on the shelves: up to 80, as many as there really are.
func _stock(mesh: Mesh, first: Vector3, step: Vector3, deep: Vector3, per_row: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = per_row * 4
	var i := 0
	for shelf in 4:
		for d in 2:
			for n in per_row / 2:
				var p := first + step * float(n) * 2.0 + deep * d + Vector3(0, shelf * 0.52, 0)
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, fmod(i * 2.4, TAU)), p))
				i += 1
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)
	return mi


func _label(text: String, at: Vector3, yaw: float, size: float, col := Color(0.85, 0.83, 0.74)) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = size
	l.position = at
	l.rotation.y = yaw
	l.modulate = col
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	add_child(l)


## A gun on its own, pointing at -z (for the wall and for your hands).
static func gun_mesh(model: String, fitted: Array = []) -> Node3D:
	var n := Node3D.new()
	var mb := Kit.MM.MB.new()
	var muzzle := Vector3(0, 0.05, -0.6)
	if model in ["shotgun", "pistol", "revolver", "crossbow", "flamer", "plasma"]:
		muzzle = (Props as GDScript).call(model, mb)
	else:
		muzzle = Soldier.weapon(mb, model)[0]
	muzzle.z -= Props.mods(mb, model, fitted, muzzle)
	var mesh := mb.commit(model)
	var mi := MeshInstance3D.new()
	mi.name = "Gun"
	mi.mesh = mesh
	var kinds: PackedStringArray = mesh.get_meta("kinds", PackedStringArray())
	for i in kinds.size():
		mi.set_surface_override_material(i, Kit.MM.for_kind(kinds[i], "grey", -1, "soldier"))
	n.add_child(mi)
	n.set_meta("muzzle", muzzle)
	return n


# ---------------------------------------------------------------- every frame: show the state (st comes from game.gd)
## st: door_open, door_hp, broken, shut [bool, bool], fog (0..1), food, water, masks, medikits, night (0..1), outside_density
func show_state(st: Dictionary, delta: float) -> void:
	_t += delta
	var want := 1.0 if st["door_open"] and not st["broken"] else 0.0
	_open = move_toward(_open, want, delta / 0.8)
	_broken = move_toward(_broken, 1.0 if st["broken"] else 0.0, delta / 0.35)
	var e := _open * _open * (3.0 - 2.0 * _open)
	door.position = Vector3(e * 1.83, _broken * 0.1, 4.25 - _broken * 0.9)
	door.rotation.x = -_broken * 1.45
	door_shape.set_deferred("disabled", _open > 0.55 or _broken > 0.2)
	for i in 2:
		var s: Array = shutters[i]
		s[2] = move_toward(s[2], 1.0 if st["shut"][i] else 0.0, delta / 0.35)
		(s[0] as Node3D).position.y = lerpf(WIN_Y.y + 0.5, (WIN_Y.x + WIN_Y.y) * 0.5, s[2])
		(s[1] as CollisionShape3D).set_deferred("disabled", s[2] < 0.6)
	blackout -= delta
	for id: String in GD.BUILT:
		(walls[id] as Node3D).visible = st.get(id, false)
	for i in intel_shown.size():
		(intel_shown[i] as Node3D).visible = i < int(st["intel"])
	var fog: float = st["fog"]
	var out: float = st["density"]
	fog_mat.density = lerpf(-out * 1.4, 0.10, fog)
	fog_mat.emission = Color(0.05, 0.06, 0.02) * fog
	alarm_lamp.light_energy = (1.6 + 1.6 * sin(_t * 7.0)) if fog > 0.05 or st["warn"] else 0.0
	var eye := get_viewport().get_camera_3d()
	var close := eye != null and eye.global_position.length() < 13.0        # lamp shadows only when you could see them
	for i in lamps.size():
		(lamps[i] as OmniLight3D).shadow_enabled = close and i != 1 and Settings.quality >= 1
		var flick := 1.0 - 0.06 * maxf(0.0, sin(_t * 31.0 + i * 2.0) * sin(_t * 3.7 + i))
		(lamps[i] as OmniLight3D).light_energy = 1.7 * flick * (1.0 - 0.5 * fog) * (0.0 if blackout > 0.0 and fmod(_t, 0.9) > 0.07 else 1.0)
	var night: float = st["night"]
	door_lamp.light_energy = lerpf(0.5, 1.8, night)
	beacon.rotation = Vector3(deg_to_rad(-3.0), _t * 1.5, 0)
	beacon.light_energy = lerpf(6.0, 14.0, night)
	food_cans.multimesh.visible_instance_count = clampi(st["food"], 0, 80)
	water_jugs.multimesh.visible_instance_count = clampi(st["water"], 0, 80)
	for i in masks_shown.size():
		(masks_shown[i] as Node3D).visible = i < int(st["masks"])
	for i in medikits_shown.size():
		(medikits_shown[i] as Node3D).visible = i < int(st["medikits"])


func door_is_open() -> bool:
	return _open > 0.55 or _broken > 0.2
