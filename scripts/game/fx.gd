extends Node3D
## Flashes, tracers, dust and sparks.

const MAX_TRACERS := 40

var _tracers: Array = []        # [node, time left]
var _flashes: Array = []        # [light, time left]
var _tr_mesh: BoxMesh
var _tr_mats := {}


func _ready() -> void:
	_tr_mesh = BoxMesh.new()
	_tr_mesh.size = Vector3(0.018, 0.018, 1.0)


func _process(delta: float) -> void:
	for i in range(_tracers.size() - 1, -1, -1):
		var e: Array = _tracers[i]
		e[1] -= delta
		if e[1] <= 0.0:
			(e[0] as Node).queue_free()
			_tracers.remove_at(i)
	for i in range(_flashes.size() - 1, -1, -1):
		var e: Array = _flashes[i]
		e[1] -= delta
		(e[0] as OmniLight3D).light_energy *= exp(-delta * 30.0)
		if e[1] <= 0.0:
			(e[0] as Node).queue_free()
			_flashes.remove_at(i)


## A shot from a to b: a flash at the muzzle and a streak of light.
func shot(a: Vector3, b: Vector3, c: Color, light := true) -> void:
	var d := b - a
	if d.length() > 1.5 and _tracers.size() < MAX_TRACERS:
		var l := minf(d.length() * 0.6, 14.0)
		var mi := MeshInstance3D.new()
		mi.mesh = _tr_mesh
		mi.material_override = _tracer_mat(c)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var mid := a + d.normalized() * (l * 0.5 + randf_range(0.5, maxf(0.6, d.length() - l)))
		mi.look_at_from_position(mid, b + Vector3(0.0001, 0, 0.0001), Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT)
		mi.scale.z = l
		_tracers.append([mi, 0.05])
	if light:
		flash(a, c, 3.5, 7.0)


func flash(at: Vector3, c: Color, energy: float, rng: float) -> void:
	if _flashes.size() > 10:
		return
	var o := OmniLight3D.new()
	o.position = at
	o.light_color = c
	o.light_energy = energy
	o.omni_range = rng
	o.light_volumetric_fog_energy = 3.0
	add_child(o)
	_flashes.append([o, 0.12])


func _tracer_mat(c: Color) -> StandardMaterial3D:
	if not _tr_mats.has(c):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(c.r * 2.0, c.g * 2.0, c.b * 2.0, 0.6)
		_tr_mats[c] = m
	return _tr_mats[c]


## Dust (or sparks, or a puff of black fog from a monster) where a bullet lands.
func impact(at: Vector3, normal: Vector3, kind: String) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 10
	p.lifetime = 0.55
	p.direction = normal
	p.spread = 40.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -3.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var q := SphereMesh.new()
	q.radius = 0.035
	q.height = 0.07
	q.radial_segments = 6
	q.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.33, 0.27)
	if kind == "foe":
		m.albedo_color = Color(0.03, 0.04, 0.03)
		p.amount = 16
		p.gravity = Vector3(0, 0.8, 0)
		p.initial_velocity_max = 2.0
		p.scale_amount_max = 2.2
		p.lifetime = 0.8
	p.mesh = q
	p.material_override = m
	add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


## The shock plate going off.
func zap(at: Vector3) -> void:
	flash(at + Vector3(0, 0.6, 0), Color(0.4, 0.7, 1.0), 12.0, 9.0)
	for i in 9:
		var a := at + Vector3(randf_range(-0.6, 0.6), 0.06, randf_range(-0.6, 0.6))
		for j in 4:
			var b := a + Vector3(randf_range(-0.3, 0.3), randf_range(0.2, 0.5), randf_range(-0.3, 0.3))
			var mi := MeshInstance3D.new()
			mi.mesh = _tr_mesh
			mi.material_override = _tracer_mat(Color(0.5, 0.8, 1.0))
			add_child(mi)
			mi.look_at_from_position((a + b) * 0.5, b + Vector3(0.0001, 0, 0.0001))
			mi.scale.z = a.distance_to(b)
			_tracers.append([mi, randf_range(0.08, 0.3)])
			a = b


# ---------------------------------------------------------------- the cave
## A red ring on the ground where the Mother is about to hit: get out of it.
func danger(at: Vector3, r: float, time: float, kind: String) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(r, r) * 2.2
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = _ring_shader()
	m.set_shader_parameter("col", Color(1.0, 0.08, 0.03) if kind == "slam" else Color(0.6, 1.0, 0.1))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = at + Vector3(0, 0.06, 0)
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("fill", v), 0.0, 1.0, time)
	tw.tween_callback(_hit_ground.bind(at, kind))
	tw.tween_callback(mi.queue_free)


## A spitter's spit, on its way: a glowing green blob in an arc.
func spit(from: Vector3, to: Vector3, time: float) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.9, 0.15)
	m.emission_enabled = true
	m.emission = Color(0.4, 0.95, 0.1)
	m.emission_energy_multiplier = 2.5
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = from
	var tw := mi.create_tween()
	tw.tween_method(_spit_fly.bind(mi, from, to), 0.0, 1.0, maxf(time, 0.05))
	tw.tween_callback(mi.queue_free)


func _spit_fly(k: float, mi: Node3D, from: Vector3, to: Vector3) -> void:
	mi.global_position = from.lerp(to, k) + Vector3(0, 4.0 * k * (1.0 - k) * (1.0 + from.distance_to(to) * 0.1), 0)


func _hit_ground(at: Vector3, kind: String) -> void:
	impact(at, Vector3.UP, "dust")
	flash(at + Vector3(0, 0.5, 0), Color(1.0, 0.3, 0.1) if kind == "slam" else Color(0.5, 1.0, 0.2), 4.0, 6.0)


static var _ring: Shader
static func _ring_shader() -> Shader:
	if _ring == null:
		_ring = Shader.new()
		_ring.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.1, 0.05);
uniform float fill = 0.0;
void fragment() {
	float r = length(UV - 0.5) * 2.2;
	float ring = smoothstep(0.86, 0.93, r) * (1.0 - smoothstep(0.98, 1.04, r));
	float inner = (1.0 - smoothstep(fill - 0.04, fill, r)) * 0.4;
	ALBEDO = col * 2.0;
	ALPHA = max(ring, inner) * (1.0 - step(1.06, r));
}"""
	return _ring


## A Fire Bomb on its way (the same curve as game._throw).
func bottle(from: Vector3, dir: Vector3, time: float, what := "fire") -> void:
	var b := (load("res://scripts/game/props.gd") as GDScript).call("bottle" if what == "fire" else "flare") as Node3D
	add_child(b)
	b.global_position = from
	var v := dir.normalized() * 13.0 + Vector3(0, 2.6, 0)
	var tw := b.create_tween()
	tw.tween_method(func(t: float) -> void:
		b.global_position = from + v * t + Vector3(0, -6.0 * t * t, 0)
		b.rotation = Vector3(t * 11.0, 0, t * 4.0), 0.0, time, maxf(time, 0.02))
	tw.tween_callback(b.queue_free)


## A flare burning on the ground.
func flare(at: Vector3, time: float) -> void:
	var n := (load("res://scripts/game/props.gd") as GDScript).call("flare") as Node3D
	add_child(n)
	n.global_position = at
	n.rotation.y = randf() * TAU
	var l := n.get_node("Light") as OmniLight3D
	var p := CPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.5
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -2.0, 0)
	var q := SphereMesh.new()
	q.radius = 0.012
	q.height = 0.024
	q.radial_segments = 5
	q.rings = 3
	p.mesh = q
	p.material_override = _tracer_mat(Color(1.0, 0.4, 0.2))
	n.add_child(p)
	p.position = Vector3(0, 0.05, 0.12)
	var tw := n.create_tween()
	for i in int(time * 4.0):
		tw.tween_property(l, "light_energy", randf_range(3.8, 6.0) * minf(1.0, (time - i * 0.25) / 6.0), 0.25)
	tw.tween_callback(n.queue_free)


## The flamethrower: a lick of fire along the ray.
func flame(a: Vector3, b: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.5
	p.amount = 6
	p.lifetime = 0.55
	p.angle_max = 360.0
	var d := b - a
	p.direction = d.normalized()
	p.spread = 7.0
	p.initial_velocity_min = clampf(d.length() * 1.6, 5.0, 15.0)
	p.initial_velocity_max = clampf(d.length() * 2.1, 7.0, 19.0)
	p.gravity = Vector3(0, 2.0, 0)
	p.scale_amount_min = 0.3
	p.scale_amount_max = 1.0
	var sc := Curve.new()                # thin at the nozzle, wide at the end
	sc.add_point(Vector2(0.0, 0.12))
	sc.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = sc
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.8)
	p.mesh = q
	p.material_override = _jet_mat()
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.8, 0.35, 0.5))
	g.set_color(1, Color(0.06, 0.02, 0.01, 0.0))
	g.add_point(0.35, Color(1.0, 0.42, 0.06, 0.6))
	g.add_point(0.7, Color(0.55, 0.08, 0.01, 0.45))
	p.color_ramp = g
	add_child(p)
	p.global_position = a
	p.emitting = true
	p.finished.connect(p.queue_free)
	if randf() < 0.35:
		flash(a + d * 0.5, Color(1.0, 0.5, 0.15), 4.0, 9.0)


## Burning ground.
func burn(at: Vector3, time: float) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	for k in 2:
		var p := CPUParticles3D.new()
		p.amount = 46 if k == 0 else 14
		p.lifetime = 0.8 if k == 0 else 1.9
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 1.9
		p.direction = Vector3.UP
		p.spread = 14.0
		p.gravity = Vector3(0, 1.8, 0)
		p.initial_velocity_min = 0.8
		p.initial_velocity_max = 2.4
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.4
		var q := QuadMesh.new()
		q.size = Vector2(0.75, 1.0) if k == 0 else Vector2(1.5, 1.5)
		p.mesh = q
		p.material_override = _flame_mat(k == 0)
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 0.75, 0.25, 0.0) if k == 0 else Color(0.05, 0.05, 0.05, 0.0))
		g.add_point(0.2, Color(1.0, 0.5, 0.12, 0.9) if k == 0 else Color(0.05, 0.05, 0.05, 0.35))
		g.set_color(g.get_point_count() - 1, Color(0.6, 0.08, 0.02, 0.0) if k == 0 else Color(0.1, 0.1, 0.1, 0.0))
		p.color_ramp = g
		root.add_child(p)
		p.position.y = 0.1 if k == 0 else 1.0
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.15)
	l.light_energy = 4.0
	l.omni_range = 10.0
	l.light_volumetric_fog_energy = 2.0
	l.position.y = 1.0
	root.add_child(l)
	var tw := root.create_tween()
	for i in int(time * 5.0):
		tw.tween_property(l, "light_energy", randf_range(2.6, 5.0) * (1.0 - i / (time * 5.0) * 0.6), 0.2)
	tw.tween_callback(root.queue_free)


## Licks of fire: ragged, and painted over each other instead of added up (adding turns it all white).
func _jet_mat() -> StandardMaterial3D:
	if not _tr_mats.has("jet"):
		var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		var n := FastNoiseLite.new()
		n.frequency = 0.075
		n.seed = 4
		for y in 64:
			for x in 64:
				var r := Vector2(x - 31.5, y - 31.5).length() / 32.0
				var f := clampf((1.0 - r) * 1.5 + n.get_noise_2d(x, y) * 1.1 - 0.25, 0.0, 1.0)
				im.set_pixel(x, y, Color(1.0, 0.75 + 0.25 * f, 0.6 + 0.4 * f, f if r < 0.98 else 0.0))
		im.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = ImageTexture.create_from_image(im)
		m.albedo_color = Color(1.9, 1.9, 1.9)
		m.disable_fog = true
		_tr_mats["jet"] = m
	return _tr_mats["jet"]


func _flame_mat(fire: bool) -> StandardMaterial3D:
	var key := "flame%s" % fire
	if not _tr_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if fire else BaseMaterial3D.BLEND_MODE_MIX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(0.5, 0.0)
		var c := Gradient.new()
		c.set_color(0, Color(1, 1, 1, 1))
		c.set_color(1, Color(1, 1, 1, 0))
		g.gradient = c
		m.albedo_texture = g
		_tr_mats[key] = m
	return _tr_mats[key]


## A big bang.
func boom(at: Vector3) -> void:
	for k in 3:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.97
		p.amount = [30, 26, 40][k]
		p.lifetime = [0.6, 2.6, 1.3][k]
		p.direction = Vector3.UP
		p.spread = 100.0
		p.initial_velocity_min = [3.0, 1.0, 5.0][k]
		p.initial_velocity_max = [10.0, 4.5, 15.0][k]
		p.gravity = Vector3(0, [1.0, 0.9, -12.0][k], 0)
		p.damping_min = [5.0, 1.5, 0.0][k]
		p.damping_max = [8.0, 2.5, 0.0][k]
		if k < 2:
			var q := QuadMesh.new()
			q.size = Vector2.ONE * (2.2 if k == 0 else 3.4)
			p.mesh = q
			p.material_override = _flame_mat(k == 0)
			p.color = Color(1.0, 0.6, 0.2) if k == 0 else Color(0.07, 0.065, 0.06, 0.6)
		else:
			var s := BoxMesh.new()
			s.size = Vector3(0.12, 0.09, 0.15)
			p.mesh = s
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.14, 0.12, 0.1)
			p.material_override = m
		add_child(p)
		p.global_position = at
		p.emitting = true
		p.finished.connect(p.queue_free)
	var o := OmniLight3D.new()
	o.light_color = Color(1.0, 0.6, 0.25)
	o.light_energy = 22.0
	o.omni_range = 26.0
	o.light_volumetric_fog_energy = 5.0
	add_child(o)
	o.global_position = at + Vector3(0, 0.8, 0)
	var tw := o.create_tween()
	tw.tween_property(o, "light_energy", 0.0, 0.7).set_ease(Tween.EASE_OUT)
	tw.tween_callback(o.queue_free)
