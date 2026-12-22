extends "res://scripts/game/foe.gd"
## An egg in the cave. Come too close and it hatches a Crawler. Shoot it or burn it first.

enum { QUIET, HATCHING, BURST }
var model_skin: MeshInstance3D
var _near := 0.0
var _burst_t := 0.0
var _seen := 0
static var _mesh: Mesh
static var _mat: ShaderMaterial


func _init() -> void:
	set_physics_process(false)


func start(g: Node, id: int, at: Vector3, is_puppet: bool) -> void:
	radius = 0.55
	height = 1.25
	max_hp = GD.EGG_HP
	hp = max_hp
	setup(g, id, "egg", at, is_puppet)
	yaw = fmod(id * 2.4, TAU)
	model = Node3D.new()
	add_child(model)
	if _mesh == null:
		var b := Kit.MM.MB.new()
		b.dirt = 0.0
		b.raw(Color(0.42, 0.14, 0.1), 0.25, 0.0, 0.035)
		b.col.a = 0.7
		b.lathe(PackedVector2Array([Vector2(0.5, 0.0), Vector2(0.58, 0.25), Vector2(0.52, 0.65), Vector2(0.34, 1.0), Vector2(0.14, 1.2), Vector2(0, 1.25)]), 14)
		b.raw(Color(0.25, 0.05, 0.04), 0.3)
		b.col.a = 0.7
		for i in 7:
			var a := TAU * i / 7.0
			b.cyl(Vector3(cos(a) * 0.95, 0.0, sin(a) * 0.95), Vector3(cos(a + 0.2) * 0.42, 0.75, sin(a + 0.2) * 0.42), 0.06, 6, false, 0.02)
		_mesh = b.commit("egg")
		_mesh.surface_set_material(0, Kit.creature_material())
	model_skin = MeshInstance3D.new()
	model_skin.mesh = _mesh
	model.add_child(model_skin)


func think(delta: float) -> void:
	t += delta
	match mode:
		QUIET:
			var p: Node3D = game.nearest_person(global_position, 4.2)
			_near = _near + delta if p else maxf(0.0, _near - delta)
			if _near > 1.1:
				hatch()
		HATCHING:
			_burst_t += delta
			if _burst_t > 1.1:
				_pop(true)
		BURST:
			_burst_t += delta
			if _burst_t > 0.4:
				game.remove_foe(self)


func hatch() -> void:
	if mode == QUIET:
		mode = HATCHING
		_burst_t = 0.0
		game.sound("growl", global_position + Vector3.UP, 0.0, 1.8)


func _pop(alive: bool) -> void:
	mode = BURST
	_burst_t = 0.0
	collision_layer = 0
	game.sound("rip", global_position + Vector3.UP, -2.0, 1.5)
	game.tell("blood", [global_position + Vector3(0, 0.7, 0), Vector3.UP, 1.6, true])
	if alive and game.cave_foes() < 9:
		var m: Node3D = game.spawn_foe("crawler", global_position)
		m.cave = true
		m.provoke(global_position)
		m.angry_t = 120.0


func take_hit(dmg: float, _scare: float, _from: Vector3, by: int, _rip := 0) -> void:
	if mode == BURST:
		return
	hp -= dmg
	if hp <= 0.0:
		_pop(false)
		game.reward("egg", "Egg", by)


func is_down() -> bool:
	return mode == BURST


func show_me(delta: float) -> void:
	if puppet:
		t += delta
		global_position = _net_pos
	model.rotation.y = yaw
	model.visible = mode != BURST
	var beat := 0.04 * sin(t * 3.0 + uid) if mode == QUIET else 0.12 * sin(t * 26.0)
	model.scale = Vector3(1.0 + beat, 1.0 - beat * 0.6, 1.0 + beat)
