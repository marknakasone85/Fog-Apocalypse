extends Node3D
## The world outside: the ground, the road, twelve abandoned buildings with things in their cupboards, dead trees,
## wrecked cars, the light and the fog. Everybody builds exactly the same world from the same seed.

const GD := preload("res://scripts/data/game_data.gd")
const Kit := preload("res://scripts/game/kit.gd")
const Bunker := preload("res://scripts/game/bunker.gd")
const Cave := preload("res://scripts/game/cave.gd")
const Vehicles := preload("res://scripts/data/vehicles.gd")
const Gore := preload("res://scripts/game/gore.gd")
const ROAD_Z := 19.0
const H := 3.0                  # room height

var bunker: Bunker
var cave: Cave
var clear := 0.0                # the ending: 1 = the fog has lifted
var cycle := false              # after the ending: days and nights under the clear sky (the ending itself is always noon)
var _sky_mat: ProceduralSkyMaterial
var _nav_src: NavigationMeshSourceGeometryData3D
var _regions := {}              # square -> its NavigationRegion3D
var _new_kits: Array = []       # things built later that the paths must go round (see add_to_paths)
var poles: Array = []           # the top of every power pole along the roads (street lamps go on them: rebuild.gd)
var _ground_mat: ShaderMaterial
var _leaves: Array = []         # MultiMeshInstance3D: the leaves the trees grow once the fog has gone
var _grass_green: Mesh
var _grass_mms: Array = []      # every MultiMesh of grass made so far
var _life := Vector2(-1, -1)    # what set_life() was last given
var containers: Array = []      # {kind, pos, place, fixed}: things to search, index = id
var kits: Array = []
var env: Environment
var sun: DirectionalLight3D
var nav_ready := false
var _baked := false
var _tiles_left := 0
var rng := RandomNumberGenerator.new()
var lightning := 0.0
var _noise := FastNoiseLite.new()
var _far_place := false
var _paper_in := true
var _grass_mesh: Mesh
var _grass_cells := {}          # squares of grass that exist so far (made as you get near them)
var _ranged: Array = []         # things that aren't drawn far away (the fog hides them), until the ending
var pumps := Vector3.ZERO       # the petrol pumps


func build(sd: int, with_nav: bool) -> void:
	rng.seed = sd
	_environment()
	_ground()
	bunker = Bunker.new()
	add_child(bunker)
	bunker.build()
	for p: Dictionary in GD.PLACES:
		_place(p)
	cave = Cave.new()
	add_child(cave)
	cave.build()
	_cars()
	_poles()
	_trees()
	_grass()
	_the_dead()
	if with_nav:
		_bake()


# ---------------------------------------------------------------- light and fog
func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.5, 0.52, 0.36)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.ssao_enabled = Settings.quality >= 1
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.2
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	if Settings.quality >= 1:
		env.volumetric_fog_enabled = true
		env.volumetric_fog_length = 72.0
		env.volumetric_fog_detail_spread = 1.6
		env.volumetric_fog_anisotropy = 0.35
		env.volumetric_fog_ambient_inject = 0.4
		env.volumetric_fog_sky_affect = 1.0
		env.volumetric_fog_gi_inject = 0.0
		env.volumetric_fog_temporal_reprojection_enabled = true
	else:
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 8.0
		env.fog_depth_end = 46.0
		env.fog_depth_curve = 0.7
		env.fog_sky_affect = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 34.0      # (you can't see a shadow further off in the fog)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 2.5
	sun.light_angular_distance = 3.0
	add_child(sun)


## How bright the day is: 0 = night, 1 = full day, with a slow dawn and dusk.
static func daylight(hour: float) -> float:
	return smoothstep(5.2, 7.2, hour) * (1.0 - smoothstep(18.8, 20.6, hour))


## room: how much fog is in the room you're in. hour 0..24; vision 0 eyes, 1 night vision, 2 thermal; sees = how far the scope sees; far = extra thick (map edge)
func show_time(hour: float, vision: int, sees: float, edge: float, _delta: float, room := 0.0) -> float:
	if clear > 0.0:
		return _clear_sky(hour if cycle else 12.0, vision)
	var d := daylight(hour)
	var low := d * (1.0 - smoothstep(0.0, 1.0, clampf((minf(absf(hour - 6.3), absf(hour - 19.5))) / 1.6, 0.0, 1.0)))   # sunrise and sunset glow
	var fogc := Color(0.06, 0.085, 0.08).lerp(Color(0.62, 0.64, 0.42), d).lerp(Color(0.75, 0.42, 0.2), low * 0.6)
	var density := lerpf(0.085, 0.05, d) + 0.35 * edge
	var amb := lerpf(0.1, 0.5, d)
	sun.rotation = Vector3(deg_to_rad(-lerpf(48.0, 22.0, low)), deg_to_rad(lerpf(-40.0, 60.0, clampf((hour - 6.0) / 14.0, 0.0, 1.0))), 0)
	sun.light_color = Color(0.45, 0.6, 0.75).lerp(Color(1.0, 0.93, 0.72), d).lerp(Color(1.0, 0.55, 0.25), low)
	sun.light_energy = lerpf(0.05, 0.95, d) + lightning * 2.0
	sun.light_volumetric_fog_energy = lerpf(0.6, 1.0, d)
	var ambc := Color(0.35, 0.5, 0.55).lerp(Color(0.8, 0.8, 0.62), d)
	if vision == 1:                              # amplified light: brighter, and a bit further into the fog
		amb += 0.35
		density = minf(density, 2.4 / maxf(sees, 10.0))
		fogc = fogc.lerp(Color(0.16, 0.2, 0.17), 1.0 - d)
	elif vision == 2:
		amb = 0.25
		density = 0.05
		fogc = Color(0.05, 0.05, 0.05)
	env.background_color = fogc * 0.8
	env.ambient_light_color = ambc
	env.ambient_light_energy = amb + lightning * 0.6
	if env.volumetric_fog_enabled:
		env.volumetric_fog_density = density
		env.volumetric_fog_albedo = fogc.lerp(Color(0.8, 0.82, 0.6), 0.35)
		env.volumetric_fog_emission = fogc
		env.volumetric_fog_emission_energy = lerpf(0.2, 0.34, d) if vision != 2 else 0.03
	else:
		env.fog_light_color = fogc * 0.7
		# (Low has no real fog in the rooms, so when it gets into the bunker this has to show it)
		env.fog_depth_begin = lerpf(8.0, 0.3, room)
		env.fog_depth_end = lerpf(clampf(2.3 / density, 12.0, 90.0), 9.0, room)
	return density


## The people who were here before you (off with Settings.gore).
func _the_dead() -> void:
	for e: Array in [["shop", Vector3(-2.2, 0, 2.3), 0.7], ["clinic", Vector3(-0.6, 0, 3.0), 2.2], ["school", Vector3(-5.0, 0, 3.6), 1.4], ["police", Vector3(-3.6, 0, -2.6), 1.2],
			["farm", Vector3(-1.6, 0, 2.9), 4.0], ["market", Vector3(1.0, 0, 3.6), 0.2], ["redhouse", Vector3(-1.8, 0, 2.6), 1.0]]:
		for i in GD.PLACES.size():
			if GD.PLACES[i]["id"] == e[0]:
				var k: Kit = kits.filter(func(q: Kit) -> bool: return q.root.name == e[0])[0]
				Gore.old_body(k.root, (e[1] as Vector3) + Vector3(0, 0.03, 0), e[2], 40 + i)
	Gore.old_body(self, Vector3(-30.5, 0.02, 23.4), 0.8, 71)
	Gore.old_body(self, Vector3(-66.5, 0.02, -63.0), 2.6, 72)
	Gore.old_body(cave, Vector3(-84, 0.02, -86.5), 1.0, 73)
	Gore.old_body(cave, Vector3(-92, 0.02, -93.0), 2.0, 74)


## The fog has lifted: blue sky, sunshine, and you can see for miles.
func _clear_sky(hour := 12.0, vision := 0) -> float:
	var c := smoothstep(0.0, 1.0, clear)
	if env.background_mode != Environment.BG_SKY:
		var sky := Sky.new()
		_sky_mat = ProceduralSkyMaterial.new()
		_sky_mat.sun_angle_max = 20.0
		sky.sky_material = _sky_mat
		env.sky = sky
		env.background_mode = Environment.BG_SKY
		sun.directional_shadow_max_distance = 130.0
		for g: GeometryInstance3D in _ranged:
			g.visibility_range_end = 0.0
	var d := daylight(hour)                # 1 = day, 0 = night (a moon, and stars you have to imagine)
	var low := d * (1.0 - smoothstep(0.0, 1.0, clampf((minf(absf(hour - 6.3), absf(hour - 19.5))) / 1.6, 0.0, 1.0)))
	_sky_mat.sky_top_color = Color(0.012, 0.02, 0.05).lerp(Color(0.16, 0.36, 0.72), d)
	_sky_mat.sky_horizon_color = Color(0.04, 0.06, 0.1).lerp(Color(0.72, 0.78, 0.8), d).lerp(Color(0.95, 0.55, 0.3), low * 0.7)
	_sky_mat.ground_horizon_color = Color(0.03, 0.04, 0.06).lerp(Color(0.6, 0.6, 0.5), d).lerp(Color(0.8, 0.5, 0.3), low * 0.6)
	_sky_mat.ground_bottom_color = Color(0.01, 0.012, 0.015).lerp(Color(0.2, 0.18, 0.12), d)
	if cycle:
		sun.rotation = Vector3(deg_to_rad(-lerpf(lerpf(55.0, 48.0, d), 16.0, low)), deg_to_rad(lerpf(-40.0, 60.0, clampf((hour - 6.0) / 14.0, 0.0, 1.0)) if d > 0.02 else 140.0), 0)
	else:
		sun.rotation = Vector3(deg_to_rad(-26.0), deg_to_rad(-35.0), 0)
	sun.light_color = Color(0.5, 0.62, 0.85).lerp(Color(1.0, 0.9, 0.72), d).lerp(Color(1.0, 0.6, 0.3), low)
	sun.light_energy = lerpf(0.6, lerpf(0.22, 2.1, d), c) + lightning * 2.0
	env.ambient_light_color = Color(0.3, 0.4, 0.62).lerp(Color(0.62, 0.74, 0.9), d)
	env.ambient_light_energy = lerpf(0.4, lerpf(0.16, 0.75, d), c) + (0.45 * (1.0 - d) if vision == 1 else 0.0)
	var density := lerpf(0.05, 0.0022, c)
	if env.volumetric_fog_enabled:
		env.volumetric_fog_density = density
		env.volumetric_fog_albedo = Color(0.9, 0.9, 0.85)
		env.volumetric_fog_emission = Color(0.1, 0.13, 0.2).lerp(Color(0.6, 0.65, 0.6), d)
		env.volumetric_fog_emission_energy = lerpf(0.34, lerpf(0.05, 0.25, d), c)
		env.volumetric_fog_length = lerpf(72.0, 200.0, c)
	else:
		env.fog_light_color = Color(0.06, 0.08, 0.12).lerp(Color(0.7, 0.75, 0.75), d)
		env.fog_depth_begin = lerpf(8.0, 70.0, c)
		env.fog_depth_end = lerpf(46.0, 400.0, c)
	return density


# ---------------------------------------------------------------- the ground
func _ground() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * (GD.HALF * 2.0 + 160.0)
	pm.subdivide_width = 16
	pm.subdivide_depth = 16
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ground.gdshader")
	var segs := PackedVector4Array()
	for r: Array in GD.ROADS:
		segs.append(Vector4(r[0].x, r[0].y, r[1].x, r[1].y))
	m.set_shader_parameter("roads", segs)
	m.set_shader_parameter("road_count", segs.size())
	_ground_mat = m
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var sb := StaticBody3D.new()
	sb.name = "GroundBody"
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(GD.HALF * 2.0 + 160.0, 2, GD.HALF * 2.0 + 160.0)
	cs.shape = bx
	cs.position.y = -1.0
	sb.add_child(cs)
	# nothing on wheels fits in the bunker's doorway (so nobody can park the door shut)
	var gate := StaticBody3D.new()
	gate.name = "NoParking"
	gate.collision_layer = 32
	gate.collision_mask = 0
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(4.6, 4.0, 4.4)
	gs.shape = gb
	gs.position = Vector3(0, 2.0, 6.6)
	gate.add_child(gs)
	add_child(gate)
	var paint := StandardMaterial3D.new()          # ... and yellow lines on the ground to say so
	paint.albedo_color = Color(0.62, 0.52, 0.12)
	paint.roughness = 0.95
	for e: Array in [[0.0, 4.45, 4.6, 0.14, 0.0], [0.0, 8.75, 4.6, 0.14, 0.0], [-2.23, 6.6, 0.14, 4.3, 0.0], [2.23, 6.6, 0.14, 4.3, 0.0],
			[-1.1, 6.6, 0.14, 5.0, 0.6], [0.0, 6.6, 0.14, 5.0, 0.6], [1.1, 6.6, 0.14, 5.0, 0.6]]:
		var line := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(e[2], 0.02, e[3])
		line.mesh = bm
		line.material_override = paint
		line.position = Vector3(e[0], 0.012, e[1])
		line.rotation.y = e[4]
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(line)
	# the edge of the world: nobody gets out of the fog
	for s: float in [-1.0, 1.0]:
		for ax in 2:
			var w := CollisionShape3D.new()
			var ws := BoxShape3D.new()
			ws.size = Vector3(1, 12, GD.HALF * 2.0 + 4.0) if ax == 0 else Vector3(GD.HALF * 2.0 + 4.0, 12, 1)
			w.shape = ws
			w.position = Vector3(s * GD.HALF, 6, 0) if ax == 0 else Vector3(0, 6, s * GD.HALF)
			sb.add_child(w)
	add_child(sb)


# ---------------------------------------------------------------- buildings
func _place(p: Dictionary) -> void:
	var pos := Vector3(p["pos"].x, 0, p["pos"].y)
	var k := Kit.new(self, str(p["id"]), pos, float(p["face"]) * PI * 0.5)
	k.b.dirt_top = 1.6
	var w: float = p["size"].x
	var d: float = p["size"].y
	var kind: String = p["kind"]
	var hx := w * 0.5
	var hz := d * 0.5
	var col: Color = p["col"]
	var high := 4.2 if kind in ["market", "barn", "garage"] else H
	var t := 0.24
	# the floor
	k.mat(Color(0.3, 0.29, 0.26) if kind != "house" else Color(0.3, 0.21, 0.13), "planks" if kind in ["house", "barn"] else "tiles", 0.85, 0.0, 0.8)
	k.look(Vector3(0, 0.0, 0), Vector3(w, 0.05, d))
	# walls: the door is at the front (+z); windows along the front and the sides
	var big_door := kind in ["garage", "barn"]
	var dw := 3.4 if big_door else 1.8
	var front: Array = [[hx - dw * 0.5, hx + dw * 0.5, 0.0, 3.0 if big_door else 2.3]]
	var side: Array = []
	var back: Array = []
	var glass := kind in ["shop", "market", "gas"]
	var ww := 2.2 if glass else 1.3
	var sill := 0.6 if glass else 1.0
	var x := 1.0
	while x + ww < w - 0.8:
		if x + ww < hx - dw * 0.5 - 0.4 or x > hx + dw * 0.5 + 0.4:
			front.append([x, x + ww, sill, 2.3])
		if not kind in ["market", "garage", "barn", "police"]:
			back.append([x + 0.6, x + 0.6 + ww * 0.6, 1.1, 2.1])
		x += ww + 1.5
	if not kind in ["market", "barn"]:
		side.append([d * 0.5 - 0.6, d * 0.5 + 0.6, 1.1, 2.2])
	# a second way out at the back, so nobody gets trapped
	if w >= 10.0 and not big_door:
		back = back.filter(func(h: Array) -> bool: return h[1] < w - 3.4)
		back.append([w - 3.0, w - 1.3, 0.0, 2.2])
	k.mat(col, p["tex"], 0.9, 0.35 if p["tex"] == "metal" else 0.0)
	k.wall(Vector2(-hx, hz - t * 0.5), Vector2(hx, hz - t * 0.5), 0.0, high, t, front)
	k.wall(Vector2(-hx, -hz + t * 0.5), Vector2(hx, -hz + t * 0.5), 0.0, high, t, back)
	k.wall(Vector2(-hx + t * 0.5, -hz), Vector2(-hx + t * 0.5, hz), 0.0, high, t, side)
	k.wall(Vector2(hx - t * 0.5, -hz), Vector2(hx - t * 0.5, hz), 0.0, high, t, side)
	_window_bits(k, front, -hx, hz, true)
	_window_bits(k, back, -hx, -hz, false)
	_roof(k, kind, w, d, high, col)
	_far_place = (p["pos"] as Vector2).length() > GD.FAR
	_paper_in = false
	_inside(k, p, kind, hx - t, hz - t)
	_far_place = false
	_paper_in = true
	_sign(k, p, hz, high, dw)
	_extras(k, p, w, d, high)
	_far(k.done())
	kits.append(k)
	# rooms are darker than outside
	var probe := ReflectionProbe.new()
	probe.position = Vector3(0, high * 0.5, 0)
	probe.size = Vector3(w, high + 0.1, d)
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.5, 0.52, 0.42)
	probe.ambient_color_energy = 0.12
	probe.intensity = 0.3
	k.root.add_child(probe)
	probe.add_to_group("rooms")


## Frames, and boards nailed over some of the windows.
func _window_bits(k: Kit, holes: Array, x0: float, z: float, front: bool) -> void:
	var s := 1.0 if front else -1.0
	for h: Array in holes:
		var cx: float = x0 + (h[0] + h[1]) * 0.5
		var ww: float = h[1] - h[0]
		if h[2] < 0.1:
			k.mat(Color(0.24, 0.2, 0.15), "planks", 0.9)
			for e: float in [-1.0, 1.0]:
				k.look(Vector3(cx + e * (ww * 0.5 + 0.06), h[3] * 0.5, z - s * 0.12), Vector3(0.12, h[3], 0.32))
			k.look(Vector3(cx, h[3] + 0.06, z - s * 0.12), Vector3(ww + 0.24, 0.12, 0.32))
			continue
		k.mat(Color(0.5, 0.48, 0.42), "plain", 0.8)
		k.look(Vector3(cx, h[2] - 0.03, z), Vector3(ww + 0.16, 0.07, 0.36))
		k.look(Vector3(cx, (h[2] + h[3]) * 0.5, z - s * 0.1), Vector3(0.05, h[3] - h[2], 0.05))
		if rng.randf() < 0.55:
			k.mat(Color(0.34, 0.26, 0.17), "planks", 0.95)
			for i in rng.randi_range(2, 3):
				var y: float = lerpf(h[2] + 0.15, h[3] - 0.15, i / 2.0)
				k.look(Vector3(cx, y, z + s * 0.03), Vector3(ww + 0.3, 0.17, 0.04), Basis(Vector3.BACK, rng.randf_range(-0.14, 0.14)))


func _roof(k: Kit, kind: String, w: float, d: float, high: float, col: Color) -> void:
	if kind in ["house", "barn"]:
		# a ceiling, then a pitched roof
		k.mat(Color(0.4, 0.38, 0.33), "plain", 0.95)
		k.solid(Vector3(0, high + 0.05, 0), Vector3(w, 0.1, d))
		var rise := 1.9 if kind == "house" else 2.8
		k.mat(Color(0.2, 0.17, 0.15), "metal" if kind == "barn" else "planks", 0.9)
		var half := d * 0.5 + 0.5
		var ang := atan2(rise, half)
		var l := sqrt(half * half + rise * rise)
		for s: float in [-1.0, 1.0]:
			k.look(Vector3(0, high + 0.1 + rise * 0.5, s * half * 0.5), Vector3(w + 0.8, 0.12, l), Basis(Vector3.RIGHT, s * ang))
		k.mat(col, "siding", 0.9)
		for s: float in [-1.0, 1.0]:
			var a := Vector3(s * (w * 0.5 - 0.1), high + 0.1, -half + 0.4)
			var e := Vector3(s * (w * 0.5 - 0.1), high + 0.1, half - 0.4)
			var tip := Vector3(s * (w * 0.5 - 0.1), high + 0.1 + rise * (1.0 - 0.4 / half), 0)
			k.b.tri(a, e, tip, Vector3(s, 0, 0))
		if kind == "house":
			k.mat(Color(0.4, 0.22, 0.17), "brick", 0.95)
			k.look(Vector3(w * 0.28, high + 1.8, -d * 0.2), Vector3(0.7, 2.2, 0.7))
	else:
		k.mat(Color(0.33, 0.33, 0.31), "concrete", 0.95)
		k.solid(Vector3(0, high + 0.15, 0), Vector3(w + 0.3, 0.3, d + 0.3))
		k.mat(col * 0.85, "plain", 0.9)
		for s: float in [-1.0, 1.0]:
			k.look(Vector3(0, high + 0.5, s * (d * 0.5 + 0.05)), Vector3(w + 0.3, 0.45, 0.2))
			k.look(Vector3(s * (w * 0.5 + 0.05), high + 0.5, 0), Vector3(0.2, 0.45, d))
	if kind == "gas":
		pumps = k.spot(Vector3(0, 1.1, d * 0.5 + 6.2))
		k.mat(Color(0.55, 0.18, 0.12), "metal", 0.6, 0.3)
		k.solid(Vector3(0, 4.2, d * 0.5 + 5.5), Vector3(11, 0.4, 6))
		for x: float in [-4.2, 4.2]:
			k.mat(Color(0.6, 0.6, 0.57), "plain", 0.6, 0.3)
			k.solid(Vector3(x, 2.1, d * 0.5 + 5.5), Vector3(0.3, 4.2, 0.3))
			k.mat(Color(0.6, 0.15, 0.1), "plain", 0.5, 0.3)
			k.solid(Vector3(x * 0.45, 0.8, d * 0.5 + 5.5), Vector3(0.6, 1.6, 0.5))
			k.mat(Color(0.1, 0.1, 0.1), "plain", 0.3)
			k.look(Vector3(x * 0.45, 1.25, d * 0.5 + 5.77), Vector3(0.4, 0.3, 0.03))


func _sign(k: Kit, p: Dictionary, hz: float, high: float, _dw: float) -> void:
	if p["kind"] in ["house", "barn"]:
		return
	k.mat(Color(0.13, 0.13, 0.12), "plain", 0.8)
	var s := str(p["name"]).to_upper()
	var w := 0.42 * s.length() + 0.6
	k.look(Vector3(0, high - 0.32, hz + 0.1), Vector3(w, 0.62, 0.12))
	var l := Label3D.new()
	l.text = s
	l.font_size = 64
	l.pixel_size = 0.0078
	l.outline_size = 0
	l.modulate = Color(0.78, 0.74, 0.6) if p["kind"] != "clinic" else Color(0.85, 0.3, 0.24)
	l.shaded = true
	l.double_sided = false
	l.position = Vector3(0, high - 0.32, hz + 0.17)
	k.root.add_child(l)


# ---------------------------------------------------------------- inside the buildings
func _inside(k: Kit, p: Dictionary, kind: String, x: float, z: float) -> void:
	var id: String = p["name"]
	match kind:
		"house":
			# a wall across, with a gap; kitchen on the left, bedroom on the right
			k.mat(Color(0.5, 0.48, 0.4), "plain", 0.95)
			k.wall(Vector2(0.9, -z), Vector2(0.9, z), 0.0, H, 0.14, [[z - 0.1, z + 1.6, 0.0, 2.2]])
			_fridge(k, Vector3(-x + 0.42, 0, -z + 0.45), 0.0, id)
			_cupboard(k, Vector3(-x + 1.9, 0, -z + 0.3), 0.0, id)
			_table(k, Vector3(-x * 0.55, 0, 0.6))
			_sofa(k, Vector3(-x + 0.5, 0, z - 1.6), PI * 0.5)
			_bed(k, Vector3(x - 1.1, 0, -z + 1.2))
			_cupboard(k, Vector3(x - 0.3, 0, z - 1.1), -PI * 0.5, id)
			if p["id"] == "oldhouse":
				_locker(k, Vector3(2.0, 0, -z + 0.3), 0.0, id, {"mask": 2, "scrap": 2})
			else:
				_crate(k, Vector3(1.55, 0, z - 0.5), id)
		"shop":
			for i in 3:
				_shelf(k, Vector3(-x + 2.4 + i * 2.9, 0, -0.9), PI * 0.5, id, i != 1)
			_counter(k, Vector3(x - 1.6, 0, z - 1.6), 2.2)
			_fridge(k, Vector3(-x + 0.42, 0, -z + 0.45), 0.0, id)
			_crate(k, Vector3(-x + 1.5, 0, -z + 0.5), id)
		"gas":
			_shelf(k, Vector3(-1.6, 0, -0.6), PI * 0.5, id, true)
			_fridge(k, Vector3(-x + 0.42, 0, -z + 0.45), 0.0, id)
			_toolbox(k, Vector3(x - 0.5, 0, -0.4), id)
			_counter(k, Vector3(x - 1.4, 0, z - 1.4), 1.8)
		"clinic":
			k.mat(Color(0.6, 0.63, 0.6), "plain", 0.9)
			k.wall(Vector2(-x, 0.2), Vector2(x, 0.2), 0.0, H, 0.14, [[2.0, 3.8, 0.0, 2.2], [2 * x - 3.8, 2 * x - 2.0, 0.0, 2.2]])
			_medbox(k, Vector3(-x + 0.2, 0, -z + 1.6), PI * 0.5, id)
			_medbox(k, Vector3(x - 0.2, 0, -z + 1.6), -PI * 0.5, id)
			_medbox(k, Vector3(-x + 0.2, 0, z - 1.4), PI * 0.5, id)
			for i in 3:
				_bed(k, Vector3(-3.2 + i * 2.6, 0, -z + 1.2))
			_counter(k, Vector3(2.0, 0, 1.9), 3.0)
			_locker(k, Vector3(x - 0.35, 0, z - 1.4), -PI * 0.5, id)
		"garage":
			_car(k, Vector3(-1.4, 0, -0.6), 0.1, Color(0.3, 0.1, 0.08), "")
			_toolbox(k, Vector3(x - 0.5, 0, -z + 1.2), id)
			_toolbox(k, Vector3(x - 0.5, 0, 1.2), id)
			_crate(k, Vector3(-x + 0.6, 0, -z + 0.6), id)
			_shelf(k, Vector3(x - 0.3, 0, -0.9), PI * 0.5, id, true)
		"barn":
			k.mat(Color(0.5, 0.4, 0.18), "planks", 0.98)
			for q: Array in [[-3.4, -5.0, 0.0], [-2.2, -5.2, 0.0], [-2.9, -5.1, 0.8], [3.9, 1.5, 0.0], [3.8, 2.8, 0.0]]:
				k.solid(Vector3(q[0], 0.4 + q[2], q[1]), Vector3(1.15, 0.8, 0.85))
			_crate(k, Vector3(x - 0.7, 0, -z + 0.7), id)
			_crate(k, Vector3(-x + 0.7, 0, z - 2.2), id)
			_toolbox(k, Vector3(x - 0.5, 0, -1.5), id)
			_cupboard(k, Vector3(-x + 0.3, 0, -1.0), PI * 0.5, id)
		"school":
			k.mat(Color(0.55, 0.53, 0.42), "plain", 0.95)
			k.wall(Vector2(-x, 1.6), Vector2(x, 1.6), 0.0, H, 0.16, [[3.0, 4.8, 0.0, 2.2], [x - 0.9, x + 0.9, 0.0, 2.2], [2 * x - 4.8, 2 * x - 3.0, 0.0, 2.2]])
			for s: float in [-3.6, 3.6]:
				k.wall(Vector2(s, -z), Vector2(s, 1.6), 0.0, H, 0.16)
			for i in 3:
				for j in 2:
					_desk(k, Vector3(-x + 1.6 + i * 1.8, 0, -3.6 + j * 1.9))
			_locker(k, Vector3(-x + 0.35, 0, 3.6), PI * 0.5, id)
			_locker(k, Vector3(x - 0.35, 0, 3.6), -PI * 0.5, id)
			_fridge(k, Vector3(x - 0.5, 0, -z + 0.45), 0.0, id)
			_cupboard(k, Vector3(x - 2.2, 0, -z + 0.3), 0.0, id)
			_shelf(k, Vector3(6.2, 0, -2.0), PI * 0.5, id, true)
			_medbox(k, Vector3(-3.3, 0, -3.0), PI * 0.5, id)
			_cupboard(k, Vector3(0, 0, -z + 0.3), 0.0, id)
		"police":
			k.mat(Color(0.14, 0.15, 0.15), "plain", 0.4, 0.8)
			for i in 14:                                  # the cell
				k.b.cyl(Vector3(-x + 0.2 + i * 0.28, 0, -0.6), Vector3(-x + 0.2 + i * 0.28, H, -0.6), 0.025, 6)
			k.collide(Vector3(-x + 2.0, 1.5, -0.6), Vector3(4.0, 3.0, 0.08))
			_bed(k, Vector3(-x + 1.0, 0, -z + 1.2))
			for i in 3:
				_locker(k, Vector3(x - 0.35, 0, -z + 1.2 + i * 1.5), -PI * 0.5, id)
			_desk(k, Vector3(0.4, 0, 1.6))
			_desk(k, Vector3(2.6, 0, 1.6))
			_medbox(k, Vector3(x - 1.8, 0, -z + 0.12), 0.0, id)
			_crate(k, Vector3(1.2, 0, -z + 0.6), id)
		"market":
			for i in 5:
				_shelf(k, Vector3(-x + 3.2 + i * 3.4, 0, -1.2), PI * 0.5, id, i != 2, 5.0)
			for i in 2:
				_fridge(k, Vector3(-x + 0.42 + i * 1.1, 0, -z + 0.45), 0.0, id)
			_counter(k, Vector3(-5.6, 0, z - 2.0), 2.4)
			_counter(k, Vector3(5.6, 0, z - 2.0), 2.4)
			_crate(k, Vector3(x - 0.8, 0, 0.5), id)


func _add(k: Kit, kind: String, local: Vector3, place: String, fixed := {}) -> void:
	# far-off places are worth the trip: twice the loot, and the first cupboard in each has a piece of intel
	containers.append({"kind": kind, "pos": k.spot(local), "place": place, "fixed": fixed, "far": _far_place, "paper": _far_place and not _paper_in})
	_paper_in = true


func _rot(k: Kit, at: Vector3, yaw: float) -> void:
	k.b.push_at(at, Basis(Vector3.UP, yaw))


func _fridge(k: Kit, at: Vector3, yaw: float, place: String) -> void:
	_rot(k, at, yaw)
	k.mat(Color(0.68, 0.68, 0.63), "plain", 0.4, 0.2)
	k.b.bbox(Vector3(0, 0.95, 0), Vector3(0.75, 1.9, 0.7), 0.03)
	k.mat(Color(0.2, 0.2, 0.2), "plain", 0.5, 0.5)
	k.look(Vector3(0, 1.25, 0.352), Vector3(0.74, 0.015, 0.01))
	k.look(Vector3(0.3, 1.0, 0.37), Vector3(0.03, 0.3, 0.03))
	k.b.pop()
	k.collide(at + Vector3(0, 0.95, 0), Vector3(0.75, 1.9, 0.75))
	_add(k, "fridge", at + Basis(Vector3.UP, yaw) * Vector3(0, 1.1, 0.4), place)


func _cupboard(k: Kit, at: Vector3, yaw: float, place: String) -> void:
	_rot(k, at, yaw)
	k.mat(Color(0.36, 0.27, 0.18), "planks", 0.85)
	k.look(Vector3(0, 0.45, 0), Vector3(1.3, 0.9, 0.5))
	k.look(Vector3(0, 1.75, -0.08), Vector3(1.3, 0.7, 0.34))
	k.mat(Color(0.5, 0.48, 0.42), "plain", 0.7)
	k.look(Vector3(0, 0.92, 0.02), Vector3(1.36, 0.05, 0.56))
	k.mat(Color(0.12, 0.11, 0.1), "plain", 0.5, 0.5)
	for s: float in [-1.0, 1.0]:
		k.look(Vector3(s * 0.08, 0.6, 0.26), Vector3(0.02, 0.12, 0.02))
		k.look(Vector3(s * 0.08, 1.55, 0.1), Vector3(0.02, 0.12, 0.02))
	k.b.pop()
	var b := Basis(Vector3.UP, yaw)
	k.collide(at + Vector3(0, 0.46, 0), Vector3(1.3, 0.95, 0.52), b)
	_add(k, "cupboard", at + b * Vector3(0, 1.1, 0.25), place)


func _shelf(k: Kit, at: Vector3, yaw: float, place: String, has: bool, length := 3.0) -> void:
	_rot(k, at, yaw)
	k.mat(Color(0.3, 0.31, 0.3), "plain", 0.5, 0.5)
	for i in 4:
		k.look(Vector3(0, 0.15 + i * 0.5, 0), Vector3(length, 0.04, 0.6))
	for s: float in [-1.0, 0.0, 1.0]:
		k.look(Vector3(s * length * 0.5, 0.9, 0), Vector3(0.05, 1.8, 0.6))
	k.look(Vector3(0, 0.95, 0), Vector3(length, 1.5, 0.02))
	for i in int(length * 4):               # a few old boxes and tins
		k.mat([Color(0.5, 0.2, 0.14), Color(0.2, 0.3, 0.38), Color(0.52, 0.45, 0.25), Color(0.35, 0.36, 0.33)][rng.randi() % 4], "plain", 0.8)
		var h := rng.randf_range(0.1, 0.28)
		k.look(Vector3(rng.randf_range(-0.46, 0.46) * length, 0.17 + 0.5 * rng.randi_range(0, 3) + h * 0.5, rng.randf_range(0.1, 0.2) * (1.0 if rng.randf() < 0.5 else -1.0)),
			Vector3(rng.randf_range(0.08, 0.2), h, 0.14))
	k.b.pop()
	var b := Basis(Vector3.UP, yaw)
	k.collide(at + Vector3(0, 0.9, 0), Vector3(length, 1.8, 0.6), b)
	if has:
		_add(k, "shelf", at + b * Vector3(0, 1.1, 0.3), place)


func _crate(k: Kit, at: Vector3, place: String) -> void:
	_rot(k, at, rng.randf_range(-0.2, 0.2))
	k.mat(Color(0.4, 0.3, 0.18), "planks", 0.95)
	k.look(Vector3(0, 0.35, 0), Vector3(0.8, 0.7, 0.7))
	k.mat(Color(0.28, 0.2, 0.12), "plain", 0.95)
	for s: float in [-1.0, 1.0]:
		k.look(Vector3(0, 0.35 + s * 0.31, 0), Vector3(0.86, 0.08, 0.76))
	k.b.pop()
	k.collide(at + Vector3(0, 0.35, 0), Vector3(0.85, 0.75, 0.8))
	_add(k, "crate", at + Vector3(0, 0.75, 0), place)


func _toolbox(k: Kit, at: Vector3, place: String) -> void:
	k.mat(Color(0.34, 0.25, 0.15), "planks", 0.9)
	k.solid(at + Vector3(0, 0.42, 0), Vector3(0.7, 0.84, 1.5))
	k.mat(Color(0.62, 0.12, 0.08), "plain", 0.45, 0.4)
	k.b.bbox(at + Vector3(0, 1.0, 0), Vector3(0.36, 0.28, 0.62), 0.03)
	k.mat(Color(0.5, 0.5, 0.5), "plain", 0.4, 0.8)
	k.look(at + Vector3(0, 1.17, 0), Vector3(0.04, 0.05, 0.3))
	_add(k, "toolbox", at + Vector3(0, 1.1, 0), place)


func _medbox(k: Kit, at: Vector3, yaw: float, place: String) -> void:
	_rot(k, at, yaw)
	k.mat(Color(0.82, 0.82, 0.78), "plain", 0.5, 0.1, 0.2)
	k.b.bbox(Vector3(0, 1.45, 0), Vector3(0.6, 0.6, 0.2), 0.02)
	k.mat(Color(0.75, 0.08, 0.06), "plain", 0.5, 0.0, 0.0)
	k.look(Vector3(0, 1.45, 0.103), Vector3(0.3, 0.09, 0.006))
	k.look(Vector3(0, 1.45, 0.103), Vector3(0.09, 0.3, 0.0062))
	k.b.pop()
	_add(k, "medbox", at + Basis(Vector3.UP, yaw) * Vector3(0, 1.45, 0.15), place)


func _locker(k: Kit, at: Vector3, yaw: float, place: String, fixed := {}) -> void:
	_rot(k, at, yaw)
	k.mat(Color(0.3, 0.38, 0.4), "plain", 0.5, 0.4)
	k.look(Vector3(0, 0.95, 0), Vector3(1.2, 1.9, 0.5))
	k.mat(Color(0.1, 0.12, 0.12), "plain", 0.6, 0.3)
	for s: float in [-0.3, 0.3]:
		k.look(Vector3(s + 0.2, 1.0, 0.255), Vector3(0.03, 0.12, 0.02))
		for i in 3:
			k.look(Vector3(s, 1.55 + i * 0.07, 0.252), Vector3(0.3, 0.02, 0.005))
	k.look(Vector3(0, 0.95, 0.251), Vector3(0.012, 1.86, 0.005))
	k.b.pop()
	var b := Basis(Vector3.UP, yaw)
	k.collide(at + Vector3(0, 0.95, 0), Vector3(1.2, 1.9, 0.5), b)
	_add(k, "locker", at + b * Vector3(0, 1.2, 0.3), place, fixed)


func _table(k: Kit, at: Vector3) -> void:
	k.mat(Color(0.38, 0.28, 0.18), "planks", 0.85)
	k.solid(at + Vector3(0, 0.74, 0), Vector3(1.5, 0.06, 0.9))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.look(at + Vector3(sx * 0.66, 0.36, sz * 0.36), Vector3(0.07, 0.72, 0.07))
	k.collide(at + Vector3(0, 0.36, 0), Vector3(1.4, 0.7, 0.8))
	k.look(at + Vector3(0.9, 0.25, 0.8), Vector3(0.42, 0.06, 0.42), Basis(Vector3.BACK, 1.4))     # a chair knocked over


func _desk(k: Kit, at: Vector3) -> void:
	k.mat(Color(0.42, 0.33, 0.2), "planks", 0.8)
	k.solid(at + Vector3(0, 0.72, 0), Vector3(1.1, 0.05, 0.6))
	k.mat(Color(0.2, 0.2, 0.2), "plain", 0.5, 0.5)
	for s: float in [-1.0, 1.0]:
		k.look(at + Vector3(s * 0.5, 0.35, 0), Vector3(0.05, 0.7, 0.5))
	k.collide(at + Vector3(0, 0.35, 0), Vector3(1.0, 0.68, 0.5))


func _counter(k: Kit, at: Vector3, w: float) -> void:
	k.mat(Color(0.42, 0.38, 0.3), "planks", 0.85)
	k.solid(at + Vector3(0, 0.5, 0), Vector3(w, 1.0, 0.7))
	k.mat(Color(0.14, 0.14, 0.14), "plain", 0.5, 0.3)
	k.look(at + Vector3(w * 0.25, 1.14, 0), Vector3(0.4, 0.28, 0.4))


func _sofa(k: Kit, at: Vector3, yaw: float) -> void:
	_rot(k, at, yaw)
	k.mat(Color(0.3, 0.22, 0.2), "plain", 0.98)
	k.b.bbox(Vector3(0, 0.25, 0), Vector3(1.9, 0.45, 0.8), 0.08)
	k.b.bbox(Vector3(0, 0.6, -0.32), Vector3(1.9, 0.7, 0.24), 0.08)
	k.b.pop()
	k.collide(at + Vector3(0, 0.3, 0), Vector3(1.9, 0.6, 0.8), Basis(Vector3.UP, yaw))


func _bed(k: Kit, at: Vector3) -> void:
	k.mat(Color(0.3, 0.3, 0.3), "plain", 0.5, 0.5)
	k.solid(at + Vector3(0, 0.3, 0), Vector3(1.0, 0.1, 2.0))
	k.mat(Color(0.55, 0.53, 0.45), "plain", 0.98)
	k.b.bbox(at + Vector3(0, 0.42, 0), Vector3(0.96, 0.18, 1.94), 0.05)
	k.mat(Color(0.7, 0.68, 0.6), "plain", 0.98)
	k.b.bbox(at + Vector3(0, 0.55, -0.7), Vector3(0.6, 0.12, 0.36), 0.05)


# ---------------------------------------------------------------- outdoors
func _car(k: Kit, at: Vector3, yaw: float, col: Color, place: String) -> void:
	var b := Basis(Vector3.UP, yaw)
	k.b.push_at(at, b)
	k.mat(col, "metal", 0.6, 0.4)
	k.b.bbox(Vector3(0, 0.62, 0), Vector3(1.75, 0.55, 4.2), 0.12)
	k.b.bbox(Vector3(0, 1.1, 0.25), Vector3(1.5, 0.55, 2.1), 0.18)
	k.mat(Color(0.03, 0.035, 0.035), "plain", 0.15, 0.4)
	k.look(Vector3(0, 1.12, 0.25), Vector3(1.53, 0.32, 1.7))
	k.look(Vector3(0, 1.12, 0.25), Vector3(1.2, 0.32, 2.13))
	k.mat(Color(0.04, 0.04, 0.04), "plain", 0.95)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.3, 1.35]:
			k.b.cyl(Vector3(sx * 0.7, 0.3, sz), Vector3(sx * 0.92, 0.3, sz), 0.32, 14)
	k.mat(Color(0.5, 0.48, 0.4), "plain", 0.3, 0.5)
	for sx: float in [-0.6, 0.6]:
		k.look(Vector3(sx, 0.7, -2.1), Vector3(0.3, 0.16, 0.04))
	k.b.pop()
	k.collide(at + Vector3(0, 0.6, 0), Vector3(1.8, 1.2, 4.2), b)
	if place != "":
		_add(k, "trunk", at + b * Vector3(0, 0.95, 2.1), place)


## Wrecked cars along the roads, with things in their boots.
func _cars() -> void:
	var cols := [Color(0.25, 0.3, 0.34), Color(0.36, 0.33, 0.28), Color(0.3, 0.12, 0.09), Color(0.2, 0.26, 0.2), Color(0.42, 0.4, 0.36), Color(0.16, 0.16, 0.18), Color(0.4, 0.34, 0.12)]
	var at := [Vector3(13, 0, 17.4), Vector3(-34, 0, 21), Vector3(46, 0, 18), Vector3(-78, 0, 17.8), Vector3(88, 0, 20.6), Vector3(-9, 0, 62), Vector3(30, 0, -28),
		Vector3(152, 0, -14), Vector3(148.4, 0, -118), Vector3(120, 0, -176), Vector3(8, 0, -188), Vector3(-92, 0, -190), Vector3(-208, 0, -120), Vector3(-214, 0, -20), Vector3(-161, 0, 70),
		Vector3(-110, 0, 169.4), Vector3(10, 0, 166), Vector3(140, 0, 170), Vector3(181.6, 0, 60), Vector3(212, 0, 108), Vector3(214, 0, 102), Vector3(207, 0, 84), Vector3(215, 0, 92), Vector3(196, 0, 108)]
	for i in at.size():
		var k := Kit.new(self, "Wreck%d" % i)
		_car(k, at[i], rng.randf_range(0.0, TAU), cols[i % cols.size()], "wrecked car")
		_far(k.done())
		kits.append(k)


## Not drawn from far away: the fog hides it.
func _far(g: GeometryInstance3D, dist := 115.0) -> void:
	g.visibility_range_end = dist
	_ranged.append(g)


func _poles() -> void:
	for e: Array in [[Vector3(-252, 0, ROAD_Z + 6.2), Vector3(28, 0, 0), 19, Vector3(0, 0, 1)], [Vector3(156.2, 0, -10), Vector3(0, 0, -28), 8, Vector3(1, 0, 0)], [Vector3(-166.2, 0, 34), Vector3(0, 0, 28), 5, Vector3(1, 0, 0)]]:
		var last := Vector3.ZERO
		var across: Vector3 = e[3]
		for i in int(e[2]):
			var k := Kit.new(self, "Pole")
			var p: Vector3 = e[0] + e[1] * i
			var lean := rng.randf_range(-0.06, 0.06)
			var off := across.cross(Vector3.UP) * lean
			k.mat(Color(0.26, 0.21, 0.15), "planks", 0.95)
			k.b.cyl(p, p + off * 8.0 + Vector3(0, 8, 0), 0.13, 8)
			k.collide(p + Vector3(0, 2, 0), Vector3(0.3, 4, 0.3))
			var top := p + off * 7.4 + Vector3(0, 7.45, 0)
			poles.append(top)
			k.look(top, Vector3(0.12, 0.12, 0.12) + across * 2.1)
			if i > 0 and i % 5 != 0:
				k.mat(Color(0.03, 0.03, 0.03), "plain", 0.8)
				for s: float in [-0.9, 0.9]:
					var prev := last + across * s
					for j in 8:
						var t := (j + 1) / 8.0
						var q := last.lerp(top, t) + Vector3(0, -4.8 * t * (1.0 - t), 0) + across * s
						k.b.cyl(prev, q, 0.012, 4, false)
						prev = q
			last = top
			_far(k.done())
			kits.append(k)


## What makes a place look like itself from the outside.
func _extras(k: Kit, p: Dictionary, w: float, d: float, high: float) -> void:
	match p["id"]:
		"church":
			k.mat(Color(0.6, 0.6, 0.56), "siding", 0.9)
			k.look(Vector3(0, high + 3.6, d * 0.5 - 1.6), Vector3(3.0, 4.4, 3.0))
			k.mat(Color(0.2, 0.18, 0.17), "planks", 0.9)
			k.b.lathe_on(Vector3(0, high + 5.8, d * 0.5 - 1.6), Vector3.UP, PackedVector2Array([Vector2(2.3, 0), Vector2(0.05, 5.0)]), 4, false)
			k.mat(Color(0.5, 0.48, 0.4), "plain", 0.6)
			k.look(Vector3(0, high + 11.5, d * 0.5 - 1.6), Vector3(0.12, 1.6, 0.12))
			k.look(Vector3(0, high + 11.8, d * 0.5 - 1.6), Vector3(0.8, 0.12, 0.12))
		"mast":
			k.mat(Color(0.5, 0.16, 0.12), "plain", 0.6, 0.4)
			for i in 13:
				var y := i * 2.6
				var r := 1.5 - i * 0.09
				for a in 4:
					var u := Vector3(cos(a * PI * 0.5 + 0.78), 0, sin(a * PI * 0.5 + 0.78))
					var v := Vector3(cos(a * PI * 0.5 + 2.35), 0, sin(a * PI * 0.5 + 2.35))
					var o := Vector3(w * 0.5 + 4.0, 0, 0)
					k.b.cyl(o + u * r + Vector3(0, y, 0), o + u * (r - 0.09) + Vector3(0, y + 2.6, 0), 0.06, 5, false)
					k.b.cyl(o + u * r + Vector3(0, y, 0), o + v * (r - 0.09) + Vector3(0, y + 2.6, 0), 0.03, 4, false)
			k.collide(Vector3(w * 0.5 + 4.0, 2, 0), Vector3(2.6, 4, 2.6))
		"checkpoint", "depot":
			for i in 4:                                    # concrete blocks and wire by the road
				k.mat(Color(0.5, 0.5, 0.46), "concrete", 0.95)
				k.solid(Vector3(-w * 0.5 - 1.5 + i * 3.4 - (i % 2) * 0.4, 0.45, d * 0.5 + 4.0 + (i % 2) * 0.8), Vector3(2.0, 0.9, 0.6))
			k.mat(Color(0.3, 0.34, 0.22), "plain", 0.95)
			k.look(Vector3(-w * 0.5 + 1.0, 3.0 + high * 0.4, d * 0.5 + 0.8), Vector3(0.08, 2.4, 0.08))
		"golf":
			for i in 3:
				k.mat(Color(0.75, 0.74, 0.7), "plain", 0.8)
				k.b.cyl(Vector3(-10.0 - i * 7.0, 0, 3.0 + i * 4.0), Vector3(-10.0 - i * 7.0, 2.2, 3.0 + i * 4.0), 0.02, 5)
				k.mat(Color(0.6, 0.1, 0.08), "plain", 0.9)
				k.look(Vector3(-9.8 - i * 7.0, 2.0, 3.0 + i * 4.0), Vector3(0.45, 0.3, 0.02))
		"station":
			for s: float in [-0.75, 0.75]:
				k.mat(Color(0.3, 0.24, 0.2), "plain", 0.5, 0.7)
				k.look(Vector3(0, 0.12, -d * 0.5 - 5.0 + s), Vector3(90, 0.12, 0.08))
			for i in 60:
				k.mat(Color(0.2, 0.16, 0.12), "planks", 0.95)
				k.look(Vector3(-44 + i * 1.5, 0.04, -d * 0.5 - 5.0), Vector3(0.24, 0.1, 2.4))


## Is there room here (no building, road, path or bunker)?
func _free(p: Vector2, gap: float) -> bool:
	if Cave.near(p, 4.0):
		return false
	for r: Array in GD.ROADS:
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, r[0], r[1])) < 5.0 + gap * 0.3:
			return false
	if (absf(p.x) < 8.5 + gap and absf(p.y) < 8.0 + gap) or (absf(p.x) < 4.0 and p.y > 0.0 and p.y < ROAD_Z):
		return false
	for r: Rect2 in GD.KEEP_CLEAR:                               # what gets built there after the fog
		if r.grow(gap * 0.4).has_point(p):
			return false
	for q: Dictionary in GD.PLACES:
		var c: Vector2 = q["pos"]
		var s: Vector2 = q["size"]
		var r := (Vector2(s.y, s.x) if int(q["face"]) % 2 == 1 else s) * 0.5
		if absf(p.x - c.x) < r.x + gap and absf(p.y - c.y) < r.y + gap:
			return false
	if p.distance_to(Vector2(64, 27)) < 9.0:                    # the petrol pumps
		return false
	for c: Array in Vehicles.FOUND:                              # and where the vehicles are parked
		if p.distance_to(c[1]) < 6.0 + gap:
			return false
	return true


func _trees() -> void:
	_noise.seed = rng.randi()
	_noise.frequency = 0.02
	var k := Kit.new(self, "TreeBodies")
	var spots: Array = [[], [], [], []]
	var tries := 0
	var n := 0
	while n < 520 and tries < 9000:
		tries += 1
		var p := Vector2(rng.randf_range(-GD.HALF, GD.HALF), rng.randf_range(-GD.HALF, GD.HALF))
		if not _free(p, 3.4) or _noise.get_noise_2dv(p) < -0.05:
			continue
		var s := rng.randf_range(0.75, 1.35)
		(spots[n % 4] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, -0.05, p.y)))
		k.collide(Vector3(p.x, 1.5, p.y), Vector3(0.36, 3.0, 0.36) * s)
		n += 1
	kits.append(k)
	for i in 4:
		var tips: Array = []
		_scatter(_tree_mesh(i, tips), spots[i], "Trees%d" % i, false)
		var before := get_child_count()
		_scatter(_leaf_mesh(i, tips), spots[i], "Leaves%d" % i, false)
		for j in range(before, get_child_count()):          # (not there until the fog has gone: see set_life)
			var lm := get_child(j) as MultiMeshInstance3D
			lm.visible = false
			_ranged.erase(lm)
			lm.visibility_range_end = 190.0
			_leaves.append(lm)
	# rocks
	var rocks: Array = []
	for i in 300:
		var p := Vector2(rng.randf_range(-GD.HALF, GD.HALF), rng.randf_range(-GD.HALF, GD.HALF))
		if _free(p, 1.5):
			rocks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rng.randf_range(0.2, 0.7), rng.randf_range(0.15, 0.4), rng.randf_range(0.2, 0.7))), Vector3(p.x, 0.0, p.y)))
	var rb := Kit.MM.MB.new()
	rb.raw(Color(0.27, 0.26, 0.23), 0.95)
	rb.col.a = 0.1
	rb.sphere(Vector3.ZERO, 1.0, 7, 5)
	_scatter(rb.commit("rock"), rocks, "Rocks", false)


func _tree_mesh(variant: int, tips: Array = []) -> Mesh:
	var r := RandomNumberGenerator.new()
	r.seed = 400 + variant
	var b := Kit.MM.MB.new()
	b.dirt_top = 0.8
	b.raw(Color(0.17, 0.15, 0.13), 0.95)
	b.col.a = 0.4
	_branch(b, r, Vector3.ZERO, Vector3(r.randf_range(-0.08, 0.08), 1, r.randf_range(-0.08, 0.08)).normalized(), r.randf_range(3.0, 4.0), 0.17, 0, tips)
	return b.commit("tree%d" % variant)


## Clumps of leaves on the ends of that tree's branches (a few big ones: there are five hundred trees).
func _leaf_mesh(variant: int, tips: Array) -> Mesh:
	var r := RandomNumberGenerator.new()
	r.seed = 900 + variant
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	var step := maxi(1, tips.size() / 9)
	for i in range(0, tips.size(), step):
		b.raw(Color(0.1, 0.26, 0.07).lerp(Color(0.2, 0.38, 0.1), r.randf()), 0.95)
		b.sphere(tips[i], r.randf_range(0.55, 0.95), 6, 4, Vector3(1.0, 0.75, 1.0))
	return b.commit("leaves%d" % variant)


func _branch(b, r: RandomNumberGenerator, at: Vector3, dir: Vector3, length: float, rad: float, deep: int, tips: Array = []) -> void:
	var p := at
	var d := dir
	var segs := 3 if deep < 2 else 2
	for i in segs:
		var q := p + d * length / segs
		var r0 := rad * (1.0 - 0.55 * i / segs)
		b.cyl(p, q, r0, [7, 4, 3, 3][deep], false, rad * (1.0 - 0.55 * (i + 1) / segs))
		p = q
		d = (d + Vector3(r.randf_range(-0.25, 0.25), r.randf_range(-0.08, 0.12), r.randf_range(-0.25, 0.25))).normalized()
		if deep < 3 and (i > 0 or deep > 0):
			for j in (2 if deep < 2 else 1):
				var side := Vector3(r.randf_range(-1, 1), r.randf_range(0.15, 0.8), r.randf_range(-1, 1)).normalized()
				_branch(b, r, p, (d * 0.5 + side).normalized(), length * r.randf_range(0.42, 0.62), rad * 0.5, deep + 1, tips)
	if deep >= 2:
		tips.append(p)


func _scatter(mesh: Mesh, at: Array, n: String, shadow: bool) -> void:
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, Kit.material())
	var cells := {}                          # in squares, so only the near ones are drawn
	for t: Transform3D in at:
		var c := Vector2i(floori(t.origin.x / 44.0), floori(t.origin.z / 44.0))
		if not cells.has(c):
			cells[c] = []
		cells[c].append(t)
	for c: Vector2i in cells:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = cells[c].size()
		var mid := Vector3(c.x * 44.0 + 22.0, 0, c.y * 44.0 + 22.0)
		for i in cells[c].size():
			var t: Transform3D = cells[c][i]
			t.origin -= mid
			mm.set_instance_transform(i, t)
		var mi := MultiMeshInstance3D.new()
		mi.name = "%s_%d_%d" % [n, c.x, c.y]
		mi.multimesh = mm
		mi.position = mid
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_far(mi, 105.0)


## Dry grass, in squares that are only made when somebody gets near them.
func _grass() -> void:
	if Settings.quality == 0:
		return
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in 12:
		b.raw(Color(0.34, 0.31, 0.16).lerp(Color(0.46, 0.42, 0.26), r.randf()), 0.98)
		var a := r.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a)) * r.randf() * 0.2
		var lean := Vector3(r.randf_range(-0.16, 0.16), r.randf_range(0.2, 0.5), r.randf_range(-0.16, 0.16))
		var side := Vector3(cos(a + 1.2), 0, sin(a + 1.2)) * 0.014
		b.tri(o - side, o + side, o + lean, Vector3(side.z, 0.2, -side.x))
		b.tri(o - side, o + side, o + lean, -Vector3(side.z, -0.2, -side.x))
	_grass_mesh = b.commit("grass")
	_grass_mesh.surface_set_material(0, Kit.material())
	# the same tufts, green: what grows once the fog has gone
	var g := Kit.MM.MB.new()
	g.dirt = 0.0
	r.seed = 77
	for i in 12:
		g.raw(Color(0.14, 0.34, 0.08).lerp(Color(0.26, 0.46, 0.12), r.randf()), 0.98)
		var a := r.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a)) * r.randf() * 0.2
		var lean := Vector3(r.randf_range(-0.16, 0.16), r.randf_range(0.2, 0.5), r.randf_range(-0.16, 0.16))
		var side := Vector3(cos(a + 1.2), 0, sin(a + 1.2)) * 0.014
		g.tri(o - side, o + side, o + lean, Vector3(side.z, 0.2, -side.x))
		g.tri(o - side, o + side, o + lean, -Vector3(side.z, -0.2, -side.x))
	_grass_green = g.commit("grass_green")
	_grass_green.surface_set_material(0, Kit.material())


## After the fog. green: how far the grass and the trees have come back (0..1, it takes days); mended: how much of
## the valley has been rebuilt (0..1: the roads get patched and painted, the walls lose their grime).
func set_life(green: float, mended: float) -> void:
	if absf(green - _life.x) < 0.01 and absf(mended - _life.y) < 0.01:
		return
	_life = Vector2(green, mended)
	_ground_mat.set_shader_parameter("green", green)
	_ground_mat.set_shader_parameter("mended", mended)
	Kit.material().set_shader_parameter("grime", lerpf(1.0, 0.3, mended))
	var lush := green > 0.5
	for mm: MultiMesh in _grass_mms:
		mm.mesh = _grass_green if lush and _grass_green else _grass_mesh
	var grown := smoothstep(0.25, 1.0, green)                  # the trees come into leaf one by one
	for lm: MultiMeshInstance3D in _leaves:
		lm.visible = grown > 0.0
		lm.multimesh.visible_instance_count = ceili(lm.multimesh.instance_count * grown)


const CELL := 22.0

## Make the squares of grass round here (a few a frame, nearest first).
func grow_grass(eye: Vector3, most := 1) -> void:
	if _grass_mesh == null:
		return
	var here := Vector2i(floori(eye.x / CELL), floori(eye.z / CELL))
	for ring in 4:
		for cx in range(here.x - ring, here.x + ring + 1):
			for cz in range(here.y - ring, here.y + ring + 1):
				if maxi(absi(cx - here.x), absi(cz - here.y)) != ring or _grass_cells.has(Vector2i(cx, cz)):
					continue
				_grass_cells[Vector2i(cx, cz)] = true
				_grass_cell(cx, cz)
				most -= 1
				if most <= 0:
					return


func _grass_cell(cx: int, cz: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = cx * 7919 + cz * 104729
	var at: Array = []
	for i in 70 if Settings.quality == 1 else 120:
		var p := Vector2((cx + r.randf()) * CELL, (cz + r.randf()) * CELL)
		if _noise.get_noise_2d(p.x * 3.0, p.y * 3.0) > -0.12 and _free(p, 0.2):
			at.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.7, 1.5)), Vector3(p.x - cx * CELL, 0, p.y - cz * CELL)))
	if at.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _grass_green if _life.x > 0.5 and _grass_green else _grass_mesh
	_grass_mms.append(mm)
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = Vector3(cx * CELL, 0, cz * CELL)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_far(mi, 70.0)


# ---------------------------------------------------------------- the paths the monsters walk (host only)
func _bake() -> void:
	var src := NavigationMeshSourceGeometryData3D.new()
	_nav_src = src
	var e := GD.HALF - 1.0
	src.add_faces(PackedVector3Array([Vector3(-e, 0, -e), Vector3(e, 0, -e), Vector3(e, 0, e), Vector3(-e, 0, -e), Vector3(e, 0, e), Vector3(-e, 0, e)]), Transform3D.IDENTITY)
	bunker.kit.nav_faces(src)
	for k: Kit in kits:
		k.nav_faces(src)
	src.add_faces(cave.faces, Transform3D.IDENTITY)
	NavigationServer3D.map_set_use_async_iterations(get_world_3d().navigation_map, false)
	NavigationServer3D.map_set_edge_connection_margin(get_world_3d().navigation_map, 0.5)
	# the world in squares, baked in the background, the one round the bunker first
	var size := 88.0
	var tiles: Array = []
	for i in range(-3, 4):
		for j in range(-3, 4):
			tiles.append(Vector2(i, j))
	tiles.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.length_squared() < q.length_squared())
	_tiles_left = tiles.size()
	for c: Vector2 in tiles:
		var nm := _tile_mesh(c, size)
		var reg := NavigationRegion3D.new()
		reg.name = "Paths_%d_%d" % [int(c.x), int(c.y)]
		add_child(reg)
		_regions[c] = reg
		NavigationServer3D.region_set_use_async_iterations(reg.get_rid(), false)      # (in the background they sometimes never arrive)
		NavigationServer3D.bake_from_source_geometry_data_async(nm, src, _tile_done.bind(reg, nm))


func _tile_mesh(c: Vector2, size := 88.0) -> NavigationMesh:
	var nm := NavigationMesh.new()
	nm.cell_size = 0.25
	nm.cell_height = 0.1            # (fine enough that the stairs never turn into a wall)
	nm.agent_radius = 0.5
	nm.agent_height = 1.8
	nm.agent_max_climb = 0.3
	nm.agent_max_slope = 42.0
	nm.region_min_size = 6.0
	nm.edge_max_length = 12.0
	nm.border_size = 2.0
	nm.filter_baking_aabb = AABB(Vector3((c.x - 0.5) * size - 2.0, -3.0, (c.y - 0.5) * size - 2.0), Vector3(size + 4.0, 26.0, size + 4.0))
	return nm


## Something solid has been built by the bunker after the world was made (a wall, a well): the paths in the middle
## square are worked out again, in the background, and swapped in. Only the host has paths.
func add_to_paths(k: Kit) -> void:
	if _nav_src == null:
		return
	_new_kits.append(k)
	set_physics_process(true)


func _tile_done(reg: NavigationRegion3D, nm: NavigationMesh) -> void:
	_tile_in.call_deferred(reg, nm)


func _tile_in(reg: NavigationRegion3D, nm: NavigationMesh) -> void:
	reg.navigation_mesh = nm
	_tiles_left -= 1
	_baked = true


## Every square done (tests wait for this)?
func all_paths() -> bool:
	return nav_ready and _tiles_left <= 0


## The paths are ready once the map really answers.
func _physics_process(_delta: float) -> void:
	if _baked and not nav_ready:
		var p := NavigationServer3D.map_get_path(get_world_3d().navigation_map, Vector3(0, 0, 8), Vector3(0, 0, 2), true)
		nav_ready = not p.is_empty() and p[-1].distance_to(Vector3(0, 0, 2)) < 1.0
	if nav_ready and _tiles_left <= 0 and not _new_kits.is_empty():      # (never while a bake is still reading the triangles)
		for k: Kit in _new_kits:
			k.nav_faces(_nav_src)
		_new_kits.clear()
		_tiles_left += 1
		var nm := _tile_mesh(Vector2.ZERO)
		NavigationServer3D.bake_from_source_geometry_data_async(nm, _nav_src, _tile_done.bind(_regions[Vector2.ZERO], nm))
	set_physics_process(not nav_ready or not _new_kits.is_empty())
