extends RefCounted
## Builds scenery: a mesh (War Front's mesh builder with our own patterns), its colliders, and the boxes the monsters'
## path-finding needs. One Kit per building, in the building's own space.

const MM := preload("res://scripts/battle/models_mats.gd")
const PATTERN := {"plain": 0.0, "concrete": 0.1, "brick": 0.2, "siding": 0.3, "planks": 0.4, "metal": 0.5, "tiles": 0.6, "hide": 0.7}

static var _mat: ShaderMaterial

var b := MM.MB.new()
var root: Node3D
var body: StaticBody3D
var boxes: Array = []          # [Transform3D (in root's space), size]: for path-finding


func _init(parent: Node3D, n: String, pos := Vector3.ZERO, yaw := 0.0) -> void:
	root = Node3D.new()
	root.name = n
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	body = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	b.dirt_top = 1.2


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/world.gdshader")
	return _mat


static var _creature: ShaderMaterial
static var _eyes: Shader
static var _hot: ShaderMaterial


## The same look for the monsters, who can also melt away (instance parameter "melt", 0..1).
static func creature_material() -> ShaderMaterial:
	if _creature == null:
		var sh := Shader.new()
		sh.code = (preload("res://shaders/world.gdshader") as Shader).code.replace("// @uniforms", "instance uniform float melt = 0.0;\n// ").replace("// @melt", """
	if (melt > 0.001) {
		float d = fbm(opos * 5.0 + vec3(0.0, -TIME * 0.4, 0.0)) * 0.9 + 0.05;
		if (d < melt) {
			discard;
		}
		EMISSION += vec3(0.12, 0.2, 0.05) * smoothstep(melt + 0.08, melt, d) * 3.0;
	}""")
		_creature = ShaderMaterial.new()
		_creature.shader = sh
	return _creature


## Eyes that shine through the fog, but only from about 45 m.
static func eye_material() -> ShaderMaterial:
	if _eyes == null:
		_eyes = Shader.new()
		_eyes.code = """shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, shadows_disabled;
uniform vec3 col : source_color = vec3(1.0);
uniform float power = 1.0;
void fragment() {
	float d = length(VERTEX);
	ALBEDO = col * power * 3.0;
	ALPHA = 1.0 - smoothstep(22.0, 46.0, d);
}"""
	var m := ShaderMaterial.new()
	m.shader = _eyes
	return m


static func hot_material() -> ShaderMaterial:
	if _hot == null:
		_hot = ShaderMaterial.new()
		_hot.shader = preload("res://shaders/hot.gdshader")
	return _hot


## Thermal: show every mesh under n as a warm body (or put its own look back).
static func set_hot(n: Node, on: bool) -> void:
	if n is MeshInstance3D and not n.has_meta("eye"):
		(n as MeshInstance3D).material_override = hot_material() if on else null
	for c in n.get_children():
		set_hot(c, on)


## Pick the colour and pattern for what follows.
func mat(c: Color, pattern := "plain", rough := 0.85, metal := 0.0, dirt := 1.0) -> void:
	b.raw(c, rough, metal)
	b.col.a = PATTERN[pattern]
	b.dirt = dirt


func glow(c: Color, amount := 0.5) -> void:
	b.raw(c, 0.4, 0.0, amount)
	b.dirt = 0.0


## A box you can see and bump into.
func solid(c: Vector3, s: Vector3, basis := Basis.IDENTITY) -> void:
	look(c, s, basis)
	collide(c, s, basis)


## A box you can only see.
func look(c: Vector3, s: Vector3, basis := Basis.IDENTITY) -> void:
	if basis == Basis.IDENTITY:
		b.box(c, s)
	else:
		b.push_at(c, basis)
		b.box(Vector3.ZERO, s)
		b.pop()


## A box you can only bump into.
func collide(c: Vector3, s: Vector3, basis := Basis.IDENTITY, nav := true) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	cs.transform = Transform3D(basis, c)
	body.add_child(cs)
	if nav:
		boxes.append([cs.transform, s])


## A straight wall from a to b (x, z) with holes: [from, to, bottom, top] along its length.
func wall(a: Vector2, e: Vector2, y0: float, y1: float, thick: float, holes: Array = []) -> void:
	var d := (e - a)
	var length := d.length()
	var along_x := absf(d.x) > absf(d.y)
	var u := d / length
	var cuts := holes.duplicate()
	cuts.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var at := 0.0
	for h: Array in cuts:
		if h[0] > at + 0.001:
			_slab(a, u, along_x, at, h[0], y0, y1, thick)
		if h[2] > y0 + 0.001:
			_slab(a, u, along_x, h[0], h[1], y0, h[2], thick)
		if h[3] < y1 - 0.001:
			_slab(a, u, along_x, h[0], h[1], h[3], y1, thick)
		at = h[1]
	if at < length - 0.001:
		_slab(a, u, along_x, at, length, y0, y1, thick)


func _slab(a: Vector2, u: Vector2, along_x: bool, f: float, t: float, y0: float, y1: float, thick: float) -> void:
	var m := a + u * (f + t) * 0.5
	var l := t - f
	solid(Vector3(m.x, (y0 + y1) * 0.5, m.y), Vector3(l, y1 - y0, thick) if along_x else Vector3(thick, y1 - y0, l))


## Finish: make the mesh. Returns the MeshInstance3D.
func done(shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = b.commit(root.name)
	for i in mi.mesh.get_surface_count():
		mi.mesh.surface_set_material(i, material())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## Triangles of every solid box, for the path-finding.
func nav_faces(src: NavigationMeshSourceGeometryData3D) -> void:
	for e: Array in boxes:
		var bm := BoxMesh.new()
		bm.size = e[1]
		src.add_faces(bm.get_faces(), root.transform * (e[0] as Transform3D))


func spot(local: Vector3) -> Vector3:
	return root.transform * local
