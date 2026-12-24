extends Node3D
## After the fog: what the survivors build (GD.projects()), the signs where you build it, the people who move in and
## the lamps they light. Every computer makes its own from game.st["built"]; only the host's paths go round the wall.

const GD := preload("res://scripts/data/game_data.gd")
const Kit := preload("res://scripts/game/kit.gd")
const People := preload("res://scripts/game/people.gd")
const World := preload("res://scripts/game/world.gd")
const SIGN := Color(1.0, 0.88, 0.2)
const WOOD := Color(0.36, 0.25, 0.14)

var game: Node
var _shown := {}                # project -> what's there now: -1 nothing, 0 a sign (it can be built), 1 built
var _nodes := {}                # project -> the Node3D with all of it
var _signs := {}                # project -> [Label3D, the number it says]
var _lamps: Array = []          # [light, how bright at night, project]
var _folk: Array = []           # [model, project, which way they face when nobody's near]
var _blink: Array = []          # things on the mast that flash: [node]
var _walkers: Array = []        # people out on the main road by day: [model, which way (1 or -1), lane]
var _bulbs: Node3D              # the street lamps' bulbs (lit at night)
var _street: Array = []         # a few real lights, moved to the street lamps nearest you
var _street_t := 0.0
var _bury_t := 0.0
var _t := 0.0


func _process(delta: float) -> void:
	if game == null or not game.st["after"]:
		return
	_t += delta
	var st: Dictionary = game.st
	for pr: Dictionary in GD.projects():
		var id: String = pr["id"]
		var stage := 1 if game.built(id) else (0 if not pr.has("needs") or game.built(pr["needs"]) else -1)
		if int(_shown.get(id, -2)) != stage:
			_show(pr, stage)
		if stage == 0 and _signs.has(id):
			var n := int(st["built"].get(id, 0))
			if n != int(_signs[id][1]):
				_signs[id][1] = n
				(_signs[id][0] as Label3D).text = "%s\n%d of %d scrap" % [str(pr["do"]).to_upper(), n, int(pr["cost"])]
	var dark := 1.0 - World.daylight(st["hour"])
	for e: Array in _lamps:
		(e[0] as OmniLight3D).light_energy = float(e[1]) * dark
		(e[0] as OmniLight3D).visible = dark > 0.03
	for n: Node3D in _blink:
		if is_instance_valid(n):
			n.visible = fmod(_t, 1.6) < 0.5
	_people(delta, dark)
	_bury_t -= delta
	if _bury_t <= 0.0:                       # once people are back, the old dead get a grave: nobody's left lying about
		_bury_t = 2.0
		if game.mended() > 0.2:
			for n: Node in get_tree().get_nodes_in_group("old_dead"):
				(n as Node3D).visible = false
	_road(delta, dark)
	_lamps_near(delta, dark)


## The settlers: outside by day, looking at whoever comes near; indoors at night.
func _people(delta: float, dark: float) -> void:
	var eyes: Vector3 = game.me.global_position if game.me else Vector3.ZERO
	for e: Array in _folk:
		var m: Node3D = e[0]
		m.visible = dark < 0.6
		if not m.visible or m.global_position.distance_to(eyes) > 70.0:
			continue
		var want: float = e[2]
		var to := eyes - m.global_position
		if to.length() < 9.0:
			want = atan2(-to.x, -to.z)
		m.rotation.y = lerp_angle(m.rotation.y, want, minf(1.0, delta * 3.0))
		People.animate(m, {"speed": 0.0, "move": Vector2(0, 1), "weapon": "rifle", "aim_pitch": -0.5}, delta)


## Once people are back there's somebody on the road: one walker for every two places lived in or open, six at most.
func _road(delta: float, dark: float) -> void:
	var lived := 0
	for id: String in _shown:
		if int(_shown[id]) == 1 and GD.project(id).has("place"):
			lived += 1
	var want := mini(6, lived / 2)
	while _walkers.size() < want:
		var n := _walkers.size()
		var m := People.build("assault", n % 4, "woodland")
		People.set_mask(m, false)
		add_child(m)
		m.position = Vector3(-70.0 + 31.0 * n, 0.02, World.ROAD_Z + 4.5 + 0.9 * (n % 2))
		_walkers.append([m, 1.0 if n % 2 == 0 else -1.0])
	var eyes: Vector3 = game.me.global_position if game.me else Vector3.ZERO
	for e: Array in _walkers:
		var m: Node3D = e[0]
		m.visible = dark < 0.6
		if not m.visible:
			continue
		m.position.x += float(e[1]) * 1.25 * delta
		if m.position.x > 96.0:
			e[1] = -1.0
		elif m.position.x < -76.0:
			e[1] = 1.0
		m.rotation.y = lerp_angle(m.rotation.y, -PI * 0.5 * float(e[1]), minf(1.0, delta * 4.0))
		if m.global_position.distance_to(eyes) < 80.0:
			People.animate(m, {"speed": 1.25, "move": Vector2(0, 1), "weapon": "rifle", "aim_pitch": -0.5}, delta)


## The street lamps: the bulbs glow on every pole at night; the few real lights go to the poles nearest you.
func _lamps_near(delta: float, dark: float) -> void:
	if _bulbs == null:
		return
	_bulbs.visible = dark > 0.25
	for l: OmniLight3D in _street:
		l.visible = dark > 0.25
		l.light_energy = 2.6 * dark
	_street_t -= delta
	if _street_t > 0.0 or dark <= 0.25 or game.me == null:
		return
	_street_t = 0.6
	var eyes: Vector3 = game.me.global_position
	var near: Array = game.world.poles.duplicate()
	near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(eyes) < b.distance_squared_to(eyes))
	for i in mini(_street.size(), near.size()):
		(_street[i] as OmniLight3D).position = _lamp_at(near[i]) + Vector3(0, -0.4, 0)


## Where the lamp on this pole hangs: out towards the road it stands by.
func _lamp_at(top: Vector3) -> Vector3:
	var p := Vector2(top.x, top.z)
	var best := Vector2(top.x, World.ROAD_Z)
	for r: Array in GD.ROADS:
		var q := Geometry2D.get_closest_point_to_segment(p, r[0], r[1])
		if q.distance_to(p) < best.distance_to(p):
			best = q
	var d := (best - p).normalized() * 1.7
	return top + Vector3(d.x, -0.7, d.y)


## What you can press E on: [kind, project, where].
func targets() -> Array:
	var out: Array = []
	for id: String in _shown:
		if int(_shown[id]) == 0:
			out.append(["build", id, (GD.site(GD.project(id))[0] as Vector3) + Vector3(0, 1.35, 0)])
	return out


## The nearest thing that can be built now (for the yellow marker): [project, where], or [].
func next_site(from: Vector3) -> Array:
	var best: Array = []
	var near := 1e9
	for pr: Dictionary in GD.projects():
		if int(_shown.get(pr["id"], -1)) != 0:
			continue
		var at: Vector3 = GD.site(pr)[0]
		# things by the bunker first, then the mast, then the houses: the order it makes sense to do them in
		var d := from.distance_to(at) + (0.0 if at.length() < 40.0 and pr["id"] != "wall" else 400.0) + (25.0 if pr.has("place") else 0.0)
		if d < near:
			near = d
			best = [pr, at]
	return best


func _show(pr: Dictionary, stage: int) -> void:
	var id: String = pr["id"]
	if _nodes.has(id):
		remove_child(_nodes[id])               # (out at once, so the new one can have its name)
		(_nodes[id] as Node3D).queue_free()
		_nodes.erase(id)
	_signs.erase(id)
	_lamps = _lamps.filter(func(e: Array) -> bool: return e[2] != id)
	_folk = _folk.filter(func(e: Array) -> bool: return e[1] != id)
	_shown[id] = stage
	if stage < 0:
		return
	var hold := Node3D.new()
	hold.name = id
	add_child(hold)
	_nodes[id] = hold
	var site := GD.site(pr)
	if stage == 0:
		_sign(hold, pr, site[0])
		return
	match id:
		"garden": _garden(hold)
		"well": _well(hold)
		"radio": _radio(hold)
		"wall": _wall(hold)
		"power": _power(hold)
		_:
			if id.begins_with("home_"):
				_home(hold, pr, site)
			else:
				_reopen(hold, pr, site)


func _sign(hold: Node3D, pr: Dictionary, at: Vector3) -> void:
	var k := Kit.new(hold, "Sign", at)
	k.mat(WOOD, "planks", 0.9)
	k.look(Vector3(0, 0.75, 0), Vector3(0.09, 1.5, 0.09))
	k.mat(Color(0.5, 0.4, 0.2), "planks", 0.85)
	k.look(Vector3(0, 1.35, 0), Vector3(0.95, 0.5, 0.05))
	# a few pegs and a string on the ground: this is where it goes
	k.mat(SIGN * 0.8, "plain", 0.7)
	for i in 4:
		var a := TAU * i / 4.0 + 0.6
		k.look(Vector3(cos(a) * 0.9, 0.15, sin(a) * 0.9), Vector3(0.05, 0.3, 0.05))
	k.done(false)
	var l := Label3D.new()
	l.text = "%s\n0 of %d scrap" % [str(pr["do"]).to_upper(), int(pr["cost"])]
	l.font_size = 56
	l.pixel_size = 0.0045
	l.position = at + Vector3(0, 2.1, 0)
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.modulate = SIGN
	l.outline_size = 14
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.shaded = false
	hold.add_child(l)
	_signs[pr["id"]] = [l, 0]


func _lamp(hold: Node3D, id: String, at: Vector3, bright: float, far: float, col := Color(1.0, 0.72, 0.38)) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.omni_range = far
	l.light_energy = 0.0
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 2.0
	hold.add_child(l)
	_lamps.append([l, bright, id])


## Beds of vegetables on the east side of the bunker, and a scarecrow to watch them.
func _garden(hold: Node3D) -> void:
	var k := Kit.new(hold, "Garden", Vector3(9.5, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 3:
		var x := -1.7 + i * 1.7
		k.mat(Color(0.2, 0.13, 0.08), "plain", 1.0)
		k.look(Vector3(x, 0.09, 0), Vector3(1.2, 0.18, 6.4))
		k.mat(WOOD, "planks", 0.9)
		for s: float in [-1.0, 1.0]:
			k.look(Vector3(x + s * 0.63, 0.12, 0), Vector3(0.06, 0.24, 6.5))
		for j in 9:
			var z := -2.8 + j * 0.7
			var kind := (i + j / 3) % 3
			k.mat([Color(0.2, 0.5, 0.14), Color(0.32, 0.55, 0.16), Color(0.16, 0.4, 0.12)][kind], "plain", 0.9, 0.0, 0.3)
			for n in 2:
				var px := x + (n - 0.5) * 0.5 + rng.randf_range(-0.06, 0.06)
				var high := rng.randf_range(0.25, 0.5) + 0.25 * kind
				k.b.sphere(Vector3(px, 0.18 + high * 0.5, z + rng.randf_range(-0.08, 0.08)), 0.2, 7, 4, Vector3(1.0, high / 0.4, 1.0))
				if kind == 2:                       # tomatoes
					k.mat(Color(0.75, 0.12, 0.08), "plain", 0.5, 0.0, 0.0)
					k.b.sphere(Vector3(px + 0.12, 0.3 + high * 0.5, z + 0.1), 0.05, 6, 4)
					k.mat(Color(0.16, 0.4, 0.12), "plain", 0.9, 0.0, 0.3)
	# the scarecrow, in somebody's old gas mask
	k.mat(WOOD, "planks", 0.9)
	k.look(Vector3(2.2, 0.95, -3.4), Vector3(0.08, 1.9, 0.08))
	k.look(Vector3(2.2, 1.45, -3.4), Vector3(1.3, 0.07, 0.07))
	k.mat(Color(0.5, 0.4, 0.2), "plain", 0.95)
	k.look(Vector3(2.2, 1.25, -3.4), Vector3(0.5, 0.6, 0.2))
	k.b.sphere(Vector3(2.2, 1.9, -3.4), 0.17, 9, 6)
	k.mat(Color(0.1, 0.1, 0.1), "plain", 0.6)
	k.b.cyl(Vector3(2.2, 1.86, -3.3), Vector3(2.2, 1.82, -3.16), 0.06, 8)
	k.b.cyl(Vector3(2.2, 2.04, -3.4), Vector3(2.2, 2.08, -3.4), 0.3, 10)
	# a water butt and a spade
	k.mat(Color(0.16, 0.26, 0.36), "metal", 0.6, 0.3)
	k.b.cyl(Vector3(-2.6, 0, 3.4), Vector3(-2.6, 0.9, 3.4), 0.32, 12)
	k.done()


## A well on the west side: stone ring, a little roof, a bucket on a rope.
func _well(hold: Node3D) -> void:
	var k := Kit.new(hold, "Well", Vector3(-9.5, 0, 0.4))
	k.mat(Color(0.48, 0.47, 0.43), "concrete", 0.95)
	k.b.cyl(Vector3(0, 0, 0), Vector3(0, 0.85, 0), 0.95, 14)
	k.mat(Color(0.03, 0.06, 0.08), "plain", 0.15, 0.4, 0.0)
	k.b.cyl(Vector3(0, 0.86, 0), Vector3(0, 0.87, 0), 0.72, 14)
	k.mat(WOOD, "planks", 0.9)
	for s: float in [-1.0, 1.0]:
		k.look(Vector3(s * 0.85, 1.2, 0), Vector3(0.12, 2.4, 0.12))
		k.look(Vector3(0, 2.55, s * 0.42), Vector3(2.3, 0.06, 0.95), Basis(Vector3.RIGHT, s * 0.5))
	k.b.cyl(Vector3(-0.85, 1.9, 0), Vector3(0.85, 1.9, 0), 0.06, 8)
	k.b.cyl(Vector3(0.85, 1.9, 0), Vector3(1.15, 1.9, 0), 0.02, 6)
	k.look(Vector3(1.15, 1.75, 0), Vector3(0.04, 0.34, 0.04))
	k.mat(Color(0.7, 0.66, 0.5), "plain", 0.9)
	k.b.cyl(Vector3(0.2, 1.9, 0), Vector3(0.2, 1.25, 0), 0.012, 5)
	k.mat(Color(0.4, 0.42, 0.44), "metal", 0.5, 0.6)
	k.b.cyl(Vector3(0.2, 1.0, 0), Vector3(0.2, 1.25, 0), 0.13, 10, true, 0.16)
	k.collide(Vector3(0, 0.6, 0), Vector3(1.9, 1.2, 1.9))
	k.done()
	if game.host:
		game.world.add_to_paths(k)


## The mast is on the air again: a generator at its foot, a red light at the top.
func _radio(hold: Node3D) -> void:
	var foot := Vector3(-108.0, 0, -214.0)
	var k := Kit.new(hold, "Radio", foot)
	k.mat(Color(0.2, 0.32, 0.2), "metal", 0.6, 0.4)
	k.look(Vector3(0, 0.5, 2.2), Vector3(1.5, 1.0, 0.9))
	k.mat(Color(0.12, 0.12, 0.12), "plain", 0.6, 0.4)
	k.b.cyl(Vector3(0.5, 1.0, 2.2), Vector3(0.5, 1.5, 2.2), 0.05, 8)
	k.b.cyl(Vector3(-0.4, 0.3, 1.75), Vector3(-0.2, 2.6, 0.9), 0.025, 6)
	k.glow(Color(0.2, 1.0, 0.3), 0.9)
	k.b.sphere(Vector3(-0.45, 0.8, 2.67), 0.05, 8, 5)
	k.mat(Color(0.75, 0.75, 0.72), "plain", 0.5, 0.3)             # a dish half way up
	k.b.lathe_on(Vector3(0, 17.0, 0.9), Vector3(0, 0.25, 1.0).normalized(), PackedVector2Array([Vector2(0.05, 0), Vector2(0.9, 0.3), Vector2(0.92, 0.3)]), 12)
	k.done(false)
	var top := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.64
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.12, 0.08)
	sm.material = mat
	top.mesh = sm
	top.position = foot + Vector3(0, 34.2, 0)
	hold.add_child(top)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.15, 0.1)
	l.omni_range = 26.0
	l.light_energy = 3.0
	top.add_child(l)
	_blink.append(top)
	_lamp(hold, "radio", foot + Vector3(-0.4, 1.4, 3.0), 1.4, 7.0, Color(0.5, 1.0, 0.6))


## Sheet metal and posts right round the yard, and a gate in the front that the road runs up to.
func _wall(hold: Node3D) -> void:
	var k := Kit.new(hold, "Wall")
	var r := GD.YARD
	var high := 2.6
	var cols := [Color(0.34, 0.36, 0.38), Color(0.4, 0.3, 0.22), Color(0.28, 0.33, 0.3), Color(0.42, 0.4, 0.34), Color(0.3, 0.24, 0.2)]
	var g := GD.GATE_W * 0.5
	var runs: Array = [[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y)],
		[Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y)], [Vector2(r.position.x, r.end.y), Vector2(-g, r.end.y)], [Vector2(g, r.end.y), Vector2(r.end.x, r.end.y)]]
	var n := 0
	for run: Array in runs:
		var a: Vector2 = run[0]
		var e: Vector2 = run[1]
		var along_x := absf(e.x - a.x) > absf(e.y - a.y)
		var length := a.distance_to(e)
		var parts := maxi(1, int(round(length / 3.2)))
		for i in parts:
			var m := a.lerp(e, (i + 0.5) / parts)
			var wide := length / parts
			var top: float = high + [0.0, 0.18, -0.12, 0.1][(n + i) % 4]
			k.mat(cols[(n * 2 + i) % cols.size()], "metal", 0.7, 0.45, 1.3)
			k.look(Vector3(m.x, top * 0.5, m.y), Vector3(wide - 0.04, top, 0.1) if along_x else Vector3(0.1, top, wide - 0.04))
		for i in parts + 1:
			var q := a.lerp(e, float(i) / parts)
			k.mat(WOOD, "planks", 0.9)
			k.look(Vector3(q.x, (high + 0.3) * 0.5, q.y), Vector3(0.22, high + 0.3, 0.22))
		k.collide(Vector3((a.x + e.x) * 0.5, high * 0.5, (a.y + e.y) * 0.5), Vector3(length + 0.3, high, 0.4) if along_x else Vector3(0.4, high, length + 0.3))
		n += 1
	# the gate: two tall posts, a beam, the leaves standing open, a lamp on each post
	for s: float in [-1.0, 1.0]:
		k.mat(Color(0.3, 0.3, 0.3), "metal", 0.6, 0.5)
		k.solid(Vector3(s * (g + 0.2), 1.75, r.end.y), Vector3(0.4, 3.5, 0.4))
		k.mat(Color(0.3, 0.33, 0.3), "metal", 0.7, 0.45, 1.2)
		k.look(Vector3(s * (g + 0.55), 1.2, r.end.y + 1.5), Vector3(0.08, 2.2, 2.8), Basis(Vector3.UP, -s * 0.22))
		k.glow(Color(1.0, 0.8, 0.5), 0.8)
		k.b.sphere(Vector3(s * (g + 0.2), 3.62, r.end.y), 0.14, 8, 5)
		_lamp(hold, "wall", Vector3(s * (g + 0.2), 3.3, r.end.y + 0.5), 2.2, 13.0)
	k.mat(WOOD, "planks", 0.9)
	k.look(Vector3(0, 3.35, r.end.y), Vector3(GD.GATE_W + 0.8, 0.22, 0.26))
	k.done()
	var l := Label3D.new()
	l.text = "HOME"
	l.font_size = 96
	l.pixel_size = 0.006
	l.position = Vector3(0, 3.85, r.end.y + 0.02)
	l.modulate = Color(0.9, 0.86, 0.7)
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.7)
	hold.add_child(l)
	if game.host:
		game.world.add_to_paths(k)


## Somebody lives here now: a lamp by the door, light in the windows, washing on a line, and the family outside by day.
func _home(hold: Node3D, pr: Dictionary, site: Array) -> void:
	var q := {}
	for e: Dictionary in GD.PLACES:
		if e["id"] == pr["place"]:
			q = e
	var hz: float = q["size"].y * 0.5
	var hx: float = q["size"].x * 0.5
	var k := Kit.new(hold, "Home", Vector3(q["pos"].x, 0, q["pos"].y), site[2])
	# the washing line, beside the house
	var wx := -hx - 4.6
	k.mat(WOOD, "planks", 0.9)
	for x: float in [wx, wx + 3.8]:
		k.look(Vector3(x, 1.0, hz - 1.0), Vector3(0.08, 2.0, 0.08))
	k.mat(Color(0.8, 0.78, 0.7), "plain", 0.9)
	k.b.cyl(Vector3(wx, 1.9, hz - 1.0), Vector3(wx + 3.8, 1.9, hz - 1.0), 0.012, 5)
	var cloth := [Color(0.7, 0.2, 0.18), Color(0.85, 0.85, 0.8), Color(0.2, 0.35, 0.6), Color(0.8, 0.65, 0.2), Color(0.3, 0.5, 0.3)]
	for i in 5:
		k.mat(cloth[i], "plain", 0.95, 0.0, 0.0)
		k.look(Vector3(wx + 0.5 + i * 0.7, 1.55 - 0.08 * (i % 2), hz - 1.0), Vector3(0.5, 0.7 + 0.16 * (i % 2), 0.03))
	# a bench by the door, a lamp over it
	k.mat(WOOD, "planks", 0.9)
	k.look(Vector3(-2.2, 0.42, hz + 0.5), Vector3(1.5, 0.08, 0.4))
	for x: float in [-2.85, -1.55]:
		k.look(Vector3(x, 0.2, hz + 0.5), Vector3(0.08, 0.4, 0.36))
	k.mat(Color(0.15, 0.14, 0.12), "plain", 0.5, 0.6)
	k.look(Vector3(1.3, 2.35, hz + 0.12), Vector3(0.08, 0.08, 0.3))
	k.glow(Color(1.0, 0.75, 0.4), 0.9)
	k.b.sphere(Vector3(1.3, 2.2, hz + 0.24), 0.1, 8, 5)
	k.done()
	var t := k.root.transform
	_lamp(hold, pr["id"], t * Vector3(1.3, 2.1, hz + 0.6), 1.8, 9.0)
	_lamp(hold, pr["id"], t * Vector3(0, 2.0, 0), 2.4, maxf(hx, hz) + 5.0)
	var who := GD.projects().find(pr)
	for i in 3:
		var m := People.build("assault", (who + i) % 4, "woodland")
		People.set_mask(m, false)
		hold.add_child(m)
		m.position = t * [Vector3(-1.7, 0.02, hz + 2.4), Vector3(0.9, 0.02, hz + 3.3), Vector3(-0.5, 0.02, hz + 4.0)][i]
		var face: float = site[2] + PI + [0.3, -0.4, 0.0][i]          # (looking out from the house)
		m.rotation.y = face
		if i == 2:
			m.scale = Vector3.ONE * 0.62               # the little one
		_folk.append([m, pr["id"], face])


## A place that's open again: a green OPEN board over the door, a flag, crates of goods, a lamp, and people.
func _reopen(hold: Node3D, pr: Dictionary, site: Array) -> void:
	var q := {}
	for e: Dictionary in GD.PLACES:
		if e["id"] == pr["place"]:
			q = e
	var hz: float = q["size"].y * 0.5
	var hx: float = q["size"].x * 0.5
	var who := GD.projects().find(pr)
	var k := Kit.new(hold, "Open", Vector3(q["pos"].x, 0, q["pos"].y), site[2])
	var side := minf(hx - 0.6, 3.6)
	k.glow(Color(0.25, 0.95, 0.35), 0.75)
	k.look(Vector3(0, 2.66, hz + 0.1), Vector3(1.25, 0.36, 0.06))
	k.mat(Color(0.75, 0.75, 0.72), "metal", 0.5, 0.5)                    # the flag
	k.b.cyl(Vector3(side, 0, hz + 1.0), Vector3(side, 4.6, hz + 1.0), 0.04, 8)
	k.mat([Color(0.75, 0.18, 0.14), Color(0.16, 0.36, 0.7), Color(0.85, 0.7, 0.15), Color(0.2, 0.55, 0.3)][who % 4], "plain", 0.9, 0.0, 0.0)
	k.look(Vector3(side + 0.62, 4.2, hz + 1.0), Vector3(1.2, 0.7, 0.025))
	k.mat(WOOD, "planks", 0.9)                                           # things on their way in
	for i in 3:
		k.look(Vector3(-side + 0.3 + 0.75 * (i % 2), 0.3 + 0.6 * (i / 2), hz + 0.9), Vector3(0.62, 0.6, 0.62))
	k.mat(Color(0.15, 0.14, 0.12), "plain", 0.5, 0.6)
	k.look(Vector3(1.4, 2.35, hz + 0.12), Vector3(0.08, 0.08, 0.3))
	k.glow(Color(1.0, 0.8, 0.5), 0.9)
	k.b.sphere(Vector3(1.4, 2.2, hz + 0.24), 0.1, 8, 5)
	k.done()
	var t := k.root.transform
	var l := Label3D.new()
	l.text = "OPEN"
	l.font_size = 64
	l.pixel_size = 0.0042
	l.position = t * Vector3(0, 2.66, hz + 0.14)
	l.rotation.y = site[2]
	l.modulate = Color(0.02, 0.1, 0.03)
	l.outline_size = 0
	hold.add_child(l)
	_lamp(hold, pr["id"], t * Vector3(1.4, 2.1, hz + 0.6), 1.9, 10.0)
	_lamp(hold, pr["id"], t * Vector3(0, 2.2, 0), 2.6, maxf(hx, hz) + 5.0, Color(1.0, 0.9, 0.7))
	for i in 2:
		var m := People.build("assault", (who + i) % 4, "woodland")
		People.set_mask(m, false)
		hold.add_child(m)
		m.position = t * [Vector3(-1.5, 0.02, hz + 2.7), Vector3(1.9, 0.02, hz + 3.2)][i]
		var face: float = site[2] + PI + [0.35, -0.3][i]
		m.rotation.y = face
		_folk.append([m, pr["id"], face])


## The power's back: a transformer by the road, and a lamp on every pole in the valley.
func _power(hold: Node3D) -> void:
	var k := Kit.new(hold, "Power", Vector3(31.0, 0, 10.4))
	k.mat(Color(0.42, 0.45, 0.44), "metal", 0.6, 0.5)
	k.look(Vector3(0, 0.95, 0), Vector3(1.7, 1.5, 1.2))
	k.mat(Color(0.3, 0.32, 0.32), "metal", 0.6, 0.5)
	for i in 6:
		k.look(Vector3(-0.7 + 0.28 * i, 0.95, 0.66), Vector3(0.06, 1.2, 0.14))
	k.mat(Color(0.5, 0.5, 0.46), "concrete", 0.95)
	k.look(Vector3(0, 0.1, 0), Vector3(2.3, 0.2, 1.8))
	k.mat(Color(0.55, 0.3, 0.2), "plain", 0.4)
	for x: float in [-0.5, 0.0, 0.5]:
		k.b.cyl(Vector3(x, 1.7, 0), Vector3(x, 2.15, 0), 0.07, 8)
	k.mat(Color(0.75, 0.62, 0.1), "plain", 0.7, 0.2, 0.3)
	k.look(Vector3(0, 1.1, -0.61), Vector3(0.4, 0.4, 0.02))
	k.glow(Color(0.2, 1.0, 0.3), 0.9)
	k.b.sphere(Vector3(0.7, 1.5, -0.61), 0.05, 8, 5)
	k.collide(Vector3(0, 1.0, 0), Vector3(2.3, 2.0, 1.8))
	k.done()
	if game.host:
		game.world.add_to_paths(k)
	# a lamp on every pole: the arms and heads are always there, the bulbs light up at night
	var arms := Kit.new(hold, "Lamps")
	var glow := Kit.new(hold, "Bulbs")
	for top: Vector3 in game.world.poles:
		var at := _lamp_at(top)
		arms.mat(Color(0.3, 0.3, 0.3), "metal", 0.6, 0.5)
		arms.b.cyl(top + Vector3(0, -0.9, 0), at + Vector3(0, 0.12, 0), 0.04, 6)
		arms.look(at, Vector3(0.5, 0.14, 0.5))
		glow.glow(Color(1.0, 0.86, 0.6), 1.0)
		glow.look(at + Vector3(0, -0.09, 0), Vector3(0.36, 0.05, 0.36))
	arms.done(false)
	glow.done(false)
	_bulbs = glow.root
	_bulbs.visible = false
	for i in 6:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.85, 0.6)
		l.omni_range = 17.0
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = 1.5
		l.visible = false
		hold.add_child(l)
		_street.append(l)
