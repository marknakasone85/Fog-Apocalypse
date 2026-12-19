extends RefCounted
## People: War Front's soldier models (models_soldier.gd) dressed for the fog, with a gas mask on the head.

const GD := preload("res://scripts/data/game_data.gd")
const K := preload("res://scripts/battle/models_mats.gd")
const Soldier := preload("res://scripts/battle/models_soldier.gd")
const Props := preload("res://scripts/game/props.gd")

static var _templates := {}


static func build(id: String, team: int, camo: String) -> Node3D:
	if not _templates.has(id):
		var tree := Soldier.build(id, GD.PERSON[id])
		_own(tree, tree)
		var ps := PackedScene.new()
		ps.pack(tree)
		tree.free()
		_templates[id] = ps
	var m: Node3D = (_templates[id] as PackedScene).instantiate()
	_dress(m, team, camo)
	Soldier.bind(m, GD.PERSON[id])
	var at := BoneAttachment3D.new()
	at.name = "Face"
	at.bone_name = "Neck"
	m.get_node("Skeleton").add_child(at)
	var gm := Props.gas_mask()
	gm.position = Vector3(0, 0.13, -0.045)
	at.add_child(gm)
	return m


static func animate(m: Node3D, st: Dictionary, delta: float) -> void:
	# the shotgun isn't in War Front's models: others see a rifle
	if str(st.get("weapon", "")) == "shotgun" or str(st.get("weapon", "")) == "":
		st["weapon"] = "rifle"
	Soldier.animate(m, st, delta)


static func set_mask(m: Node3D, on: bool) -> void:
	(m.get_node("Skeleton/Face") as Node3D).visible = on


static func muzzle(m: Node3D) -> Vector3:
	var mk := m.get_node_or_null("Muzzle1") as Node3D
	return mk.global_position if mk else m.global_position + Vector3(0, 1.4, 0)


static func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		_own(c, root)


static func _dress(n: Node, team: int, camo: String) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var kinds: PackedStringArray = mi.mesh.get_meta("kinds", PackedStringArray())
		for i in kinds.size():
			mi.set_surface_override_material(i, K.for_kind(kinds[i], camo, team, "soldier"))
	for c in n.get_children():
		_dress(c, team, camo)
