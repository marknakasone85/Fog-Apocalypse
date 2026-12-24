extends Node
## The ending: the source goes up, the fog lifts over the valley, and the survivors walk out of the bunker without
## their masks. Runs on every computer by itself once the host says "win".

const Story := preload("res://scripts/data/story.gd")
const People := preload("res://scripts/game/people.gd")
const Cave := preload("res://scripts/game/cave.gd")
const Ui := preload("res://scripts/game/ui.gd")

## The camera: [seconds, from, to, looks at from, looks at to]
const BUILT_SHOTS := [
	[6.0, Vector3(24, 11, 34), Vector3(12, 7, 27), Vector3(2, 1.5, 6), Vector3(0, 1.5, 4)],
	[6.0, Vector3(-6, 3.2, 17), Vector3(-11, 2.4, 21), Vector3(-20, 1.6, 27), Vector3(-20, 1.5, 28)],
	[6.0, Vector3(40, 3.0, 21), Vector3(34, 2.6, 23), Vector3(27, 1.8, 30), Vector3(27, 1.8, 31)],
	[6.0, Vector3(-60, 14, 6), Vector3(-30, 9, 12), Vector3(30, 2, 22), Vector3(60, 2, 22)],
	[7.0, Vector3(-44, 34, 74), Vector3(-30, 46, 96), Vector3(0, 0, 4), Vector3(0, 0, 0)],
]
const SHOTS := [
	[7.0, Vector3(-52, 9, -50), Vector3(-44, 13, -42), Vector3(-80, 5, -80), Vector3(-80, 8, -80)],
	[8.0, Vector3(-46, 17, 60), Vector3(-6, 13, 52), Vector3(-10, 2, 24), Vector3(8, 2, 6)],
	[9.0, Vector3(13, 3.2, 24), Vector3(7, 1.9, 13.5), Vector3(0, 1.8, 5), Vector3(0, 1.3, 7)],
]
var game: Node
var stats := {}
var t := 0.0
var cam: Camera3D
var white: ColorRect
var words: Label
var _crowd: Array = []
var _shot := -1
var _smoke_t := 0.0
var _done := false
var rebuilt := false            # the second ending: the valley lives again (no flash, no walk out, and the game goes on)
var shots: Array = SHOTS
var _was_busy := false


func start(g: Node, s: Dictionary, second := false) -> void:
	game = g
	stats = s
	rebuilt = second
	if second:
		shots = BUILT_SHOTS


## Back to your own eyes (the host goes on with the game, or the pictures are over).
func finish() -> void:
	set_process(false)
	for m: Array in _crowd:
		(m[0] as Node3D).queue_free()
	_crowd.clear()
	if cam:
		cam.queue_free()
		cam = null
	for id: int in game.people_nodes:
		var p: Node3D = game.people_nodes[id]
		if p != game.me and p.model:
			p.model.visible = true
	game.me.cam.current = true
	game.me._hand.visible = true
	game.me.busy = false
	game.hud.visible = true
	game.hud.face.visible = true
	game.hud.post.visible = true
	if rebuilt:
		game.world.clear = 1.0
		Sfx.music_play("battle")
		Sfx.music_intensity(0.0)


func _ready() -> void:
	var l := CanvasLayer.new()
	l.layer = 8
	add_child(l)
	white = ColorRect.new()
	white.set_anchors_preset(Control.PRESET_FULL_RECT)
	white.color = Color(1, 1, 0.94, 0)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(white)
	words = Ui.label("", 34)
	words.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	words.offset_top = -170
	words.offset_bottom = -90
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_theme_constant_override("outline_size", 12)
	words.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_child(words)
	game.me.busy = true
	game.me.vision = 0
	game.hud.close_panel()
	game.me.busy = true
	game.hud.telling = []
	if rebuilt:
		t = 1.6                     # (straight to the pictures, through a short fade)
		white.color = Color(0, 0, 0, 0)
		return
	game.fx.boom(Cave.SOURCE + Vector3(0, 1.5, 0))
	Sfx.play2d("explosion_big")
	game.me.shake(2.0)


func _process(delta: float) -> void:
	t += delta
	# 0 to 2.5 s: you, the flash. Then the pictures.
	if t < 2.5:
		white.color.a = smoothstep(0.8, 2.2, t)
		return
	var at := t - 2.5
	var i := 0
	while i < shots.size() and at > shots[i][0]:
		at -= shots[i][0]
		i += 1
	if i >= shots.size():
		if not _done:
			_done = true
			_credits()
		return
	if i != _shot:
		_shot = i
		if i == 0:
			_set_the_scene()
		words.text = (Story.REBUILT if rebuilt else Story.ENDING)[i]
	var s: Array = shots[i]
	var k: float = smoothstep(0.0, 1.0, at / s[0]) * 0.75 + at / s[0] * 0.25
	cam.position = (s[1] as Vector3).lerp(s[2], k)
	cam.look_at((s[3] as Vector3).lerp(s[4], k))
	white.color.a = maxf(1.0 - at / 1.3, smoothstep(s[0] - 0.8, s[0], at) if i < shots.size() - 1 else 0.0)
	if rebuilt:
		return
	game.world.clear = clampf((t - 2.5) / 13.0, 0.02, 1.0)
	if i == 0:
		_smoke_t -= delta
		if _smoke_t <= 0.0 and at < 3.0:
			_smoke_t = 0.7
			game.fx.boom(Vector3(randf_range(-84, -76), randf_range(1, 9), randf_range(-84, -76)))
			Sfx.play2d("explosion", -5.0, randf_range(0.8, 1.1))
	for m: Array in _crowd:
		People.animate(m[0], {"speed": m[1] if i == 2 and at < 4.0 else 0.0, "move": Vector2(0, 1), "weapon": "rifle", "aim_pitch": -0.35}, delta)
		if i == 2 and at < 4.0:
			(m[0] as Node3D).position.z += m[1] * delta


func _set_the_scene() -> void:
	cam = Camera3D.new()
	cam.fov = 58.0
	game.add_child(cam)
	cam.current = true
	game.hud.visible = false
	game.hud.post.visible = false
	game.me._hand.visible = false
	Sfx.music_play("menu")
	Sfx.play2d("victory")
	if rebuilt:
		return
	var ids: Array = Net.players.keys()
	for i in ids.size():
		var p: Node3D = game.people_nodes.get(ids[i])
		if p and p.model:
			p.model.visible = false
		var m := People.build("assault", i % 4, "woodland")
		People.set_mask(m, false)
		game.add_child(m)
		m.position = Vector3((i - (ids.size() - 1) * 0.5) * 1.3, 0.02, 3.0 - 0.5 * (i % 2))
		m.rotation.y = PI
		_crowd.append([m, 1.15 + 0.1 * i])
	game.st["door_open"] = true
	game.st["fog"] = 0.0


func _credits() -> void:
	words.text = ""
	if rebuilt:                          # the game goes on: your own eyes back, and a page to say what you did
		finish()
		game.hud.rebuilt(stats, Story.REBUILT[5])
		queue_free()
		return
	game.hud.visible = true
	game.hud.face.visible = false
	var names: PackedStringArray = []
	for id: int in Net.players:
		names.append(Net.player_name(id))
	game.hud.the_end(stats, names, Story.ENDING[3])
