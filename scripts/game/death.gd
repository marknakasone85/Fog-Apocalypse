extends Node3D
## Killed by a monster: what it does to you, on every computer. The one that did it stays on you (Monster.FEED) and
## moves as monster_model._kill says; this moves your body in step with it, spills the blood, and for the one who
## died works the camera: through your own eyes while it takes hold of you, then from outside while it finishes.
## Nothing here changes the game: you're down the moment you're hit (game._die), and can be helped up at any time.
## With gore switched off nothing is torn and there's no body in its hands: it stands over you, and that's all.

const GD := preload("res://scripts/data/game_data.gd")
const People := preload("res://scripts/game/people.gd")
const Model := preload("res://scripts/game/monster_model.gd")
const Monster := preload("res://scripts/game/monster.gd")
const World := preload("res://scripts/game/world.gd")
## What happens when, by body: [seconds, what].
const EVENTS := {
	"stalker": [[0.15, "snarl"], [0.5, "grab"], [2.45, "stab"], [2.75, "drip"], [3.05, "drip"], [4.5, "roar"]],
	"crawler": [[0.2, "snarl"], [0.7, "stab"], [1.05, "stab"], [1.4, "stab"], [1.75, "stab"], [2.1, "stab"], [2.45, "stab"], [2.8, "stab"], [3.1, "snarl"],
		[3.7, "drip"], [4.1, "drip"], [4.5, "roar"]],
	"brute": [[0.2, "snarl"], [0.45, "grab"], [1.42, "slam"], [2.38, "slam"], [4.5, "roar"]],
	"tame": [[0.2, "snarl"], [4.5, "roar"]],
}

var game: Node
var who: Node3D                 # the one who died (a Player)
var id := 0
var foe: Node3D                 # the one that did it; null once it's been shot off them
var t := 0.0
var ripped := false             # the body has come apart (game._show_bodies takes over from here)
var tame := false               # gore is off
var mine := false               # it's me it's happening to
var frame := "stalker"
var doll: Node3D                # the body while it's still in one piece
var spot := Vector3.ZERO        # where they fell
var ax := Vector3.BACK          # from them to it
var _yaw := 0.0
var _done := {}
var _side := 0.0
var _cam := Transform3D.IDENTITY
var _outside := false
var _glow: OmniLight3D          # at night the one who died gets enough light to see it by (their torch is out)


func start(g: Node, p: Node3D, pid: int, f: Node3D) -> void:
	game = g
	who = p
	id = pid
	foe = f
	mine = p == g.me
	tame = not Settings.gore
	frame = GD.FRAME[f.kind]
	spot = p.global_position
	_axis()
	_yaw = atan2(-ax.x, -ax.z)          # facing it
	if not tame:
		doll = People.build("assault", Net.players.keys().find(pid) % 4, "woodland")
		add_child(doll)
		People.set_mask(doll, bool(game.vit[pid].get("on", false)))
		_place(0.0, 0.0)
	if mine:
		_glow = OmniLight3D.new()
		_glow.light_color = Color(1.0, 0.78, 0.7)
		_glow.omni_range = 9.0
		_glow.shadow_enabled = false
		_glow.light_energy = 0.0
		add_child(_glow)


func _process(delta: float) -> void:
	var v: Dictionary = game.vit.get(id, {})
	if v.is_empty() or not v["dead"] or not is_instance_valid(who):
		finish()                                 # helped up in the middle of it, or gone
		return
	t += delta
	if foe != null and (not is_instance_valid(foe) or foe.mode == Monster.MELT or (t > 0.7 and foe.mode != Monster.FEED)):
		foe = null                               # shot off them, or dead: what it was holding falls
		t = maxf(t, GD.DEATH["card"])
	if foe != null:
		_axis()
	if _glow != null:
		_glow.global_position = spot + ax * 0.5 + ax.cross(Vector3.UP) * _side * 1.6 + Vector3(0, 2.4, 0)
		_glow.light_energy = move_toward(_glow.light_energy, 2.2 * (1.0 - World.daylight(game.st["hour"])), delta * 5.0)
	if doll != null:
		_place(t, delta)
	var list: Array = EVENTS["tame" if tame else frame]
	for i in list.size():
		if t >= float(list[i][0]) and not _done.has(i):
			_done[i] = true
			if foe != null:
				_event(list[i][1])
	if not ripped and (t >= float(GD.DEATH["rip"]) or foe == null):
		_rip(int(v.get("torn", 0)))
	if t >= float(GD.DEATH["len"]):
		finish()


func _axis() -> void:
	var a: Vector3 = foe.global_position - spot
	a.y = 0.0
	if a.length() > 0.2:
		ax = a.normalized()


## Where the body is, k seconds in (see monster_model._kill for what the monster's doing).
func _place(k: float, delta: float) -> void:
	var m: Vector3 = foe.global_position if foe != null else spot + ax
	var shake := Vector3(sin(k * 47.0), sin(k * 53.0), sin(k * 41.0)) * 0.015
	var st := {"speed": 0.0, "weapon": "rifle"}
	match frame:
		"crawler":                           # on your back, with it on top of you
			doll.global_position = spot + shake * smoothstep(0.5, 0.8, k)
			doll.rotation = Vector3(0, _yaw, 0)
			st["dead"] = true
		"brute":                             # over its head and down again
			var h := Model.slam(k)
			var flat := smoothstep(0.1, 0.45, k)
			var top := Vector3(m.x - ax.x * 0.45, spot.y + (float(foe.height) if foe != null else 3.0) * 0.93, m.z - ax.z * 0.45)
			doll.global_position = (spot + Vector3(0, 0.18 * flat, 0)).lerp(top, h) + shake
			doll.rotation = Vector3(-PI * 0.5 * flat, _yaw, 0)
			st["air"] = true
			st["speed"] = 3.0 * h
			st["dead"] = k > 2.4
		_:                                   # picked up by the chest and held there
			var lift := smoothstep(0.55, 1.4, k)
			var limp := smoothstep(2.45, 2.7, k)             # once it's put a hand through you
			var hold := Vector3(m.x - ax.x * 1.0, spot.y + 0.5, m.z - ax.z * 1.0)
			doll.global_position = spot.lerp(hold, lift) + shake * lift * 2.0 * (1.0 - limp)
			doll.rotation = Vector3(0.12 * sin(k * 9.0) * lift * (1.0 - limp) - 0.35 * limp, _yaw, 0.1 * sin(k * 7.0) * lift * (1.0 - limp))
			st["air"] = lift > 0.4
			st["speed"] = 2.5 * lift * (1.0 - limp)
	People.animate(doll, st, delta)
	doll.visible = not _own_eyes()


func _chest() -> Vector3:
	return doll.global_transform * Vector3(0, 1.15, 0) if doll != null else spot + Vector3(0, 0.4, 0)


func _head() -> Vector3:
	if foe != null and foe.model != null:
		return ((foe.model.get_meta("parts") as Dictionary)["head"] as Node3D).global_position
	return spot + Vector3(0, 0.6, 0)


func _event(what: String) -> void:
	var pitch: float = foe._pitch()
	match what:
		"snarl":
			Sfx.play3d("snarl", _head(), 1.0, pitch)
		"grab":
			Sfx.play3d("swipe", _head(), 0.0, pitch)
			_jolt(0.6)
		"stab":
			game.gore.blood(_chest(), (-ax + Vector3(0, 0.5, 0)).normalized(), 1.3)
			Sfx.play3d("bite" if _done.size() % 2 == 0 else "squelch", _chest(), 1.0, randf_range(0.85, 1.1))
			_jolt(0.9)
			if mine:
				who.hurt_v = 1.0
		"drip":
			game.gore.blood(_chest(), Vector3.DOWN, 0.6)
			Sfx.play3d("squelch", _chest(), -4.0, randf_range(0.8, 1.0))
		"slam":
			game.gore.blood(spot + Vector3(0, 0.3, 0), Vector3.UP, 2.0)
			Sfx.play3d("bang", spot, 2.0, 0.7)
			Sfx.play3d("squelch", spot, 2.0, 0.8)
			_jolt(1.5)
			if mine:
				who.hurt_v = 1.0
		"roar":
			Sfx.play3d({"brute": "roar", "crawler": "chitter", "spitter": "chitter", "shade": "whisper"}.get(foe.kind, "shriek"), _head(), 3.0, pitch)
			_jolt(0.5)


func _jolt(x: float) -> void:
	if is_instance_valid(game.me) and game.me.global_position.distance_to(spot) < 12.0:
		game.me.shake(x if mine else x * 0.4)


## It comes apart: from here the body is gore.gd's (game._show_bodies), lying where this one was.
func _rip(style: int) -> void:
	ripped = true
	if doll != null:
		var at := doll.global_position
		who.tear_at = Vector3(at.x, spot.y + (clampf(at.y - spot.y, 0.0, 0.6) if style == 2 else 0.0), at.z)
		doll.queue_free()
		doll = null
	if mine:
		_jolt(1.4)


## True while the one who died sees it through their own eyes.
func _own_eyes() -> bool:
	return mine and not tame and foe != null and doll != null and t < float(GD.DEATH_CUT[frame])


## Where the camera of the one who died is.
func view(delta: float) -> Transform3D:
	var hd := _head()
	if _own_eyes():
		var eye: Vector3 = spot + Vector3(0, 0.3, 0) - ax * 0.25 if frame == "crawler" else doll.global_transform * Vector3(0, 1.6, -0.08)
		return _look(eye, hd + Vector3(sin(t * 37.0), sin(t * 43.0), 0) * 0.03)
	var m: Vector3 = foe.global_position if foe != null else spot + ax * 1.2
	var tall: float = {"stalker": 1.15, "crawler": 0.45, "brute": 1.5}[frame]
	var far: float = {"stalker": 3.6, "crawler": 2.7, "brute": 5.0}[frame]
	var focus := (spot + m) * 0.5 + Vector3(0, tall, 0)
	if foe != null:                              # at the end it's the monster you're left looking at
		var close := smoothstep(float(GD.DEATH["card"]), float(GD.DEATH["card"]) + 0.9, t)
		focus = focus.lerp(hd, close * 0.7)
		far *= 1.0 - 0.3 * close
	var side := ax.cross(Vector3.UP).normalized()
	var space := get_world_3d().direct_space_state
	if _side == 0.0:                             # whichever side has more room
		var a := space.intersect_ray(PhysicsRayQueryParameters3D.create(focus, focus + side * far, 1))
		var b := space.intersect_ray(PhysicsRayQueryParameters3D.create(focus, focus - side * far, 1))
		var da: float = focus.distance_to(a["position"]) if not a.is_empty() else far
		var db: float = focus.distance_to(b["position"]) if not b.is_empty() else far
		_side = 1.0 if da >= db else -1.0
	var pos := focus + side * _side * far - ax * 0.4
	pos.y = spot.y + 0.5
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(focus, pos, 1))
	if not hit.is_empty():
		pos = (hit["position"] as Vector3).lerp(focus, 0.15)
	var want := _look(pos, focus)
	_cam = want if not _outside else _cam.interpolate_with(want, clampf(delta * 5.0, 0.0, 1.0))
	_outside = true
	return _cam


static func _look(from: Vector3, to: Vector3) -> Transform3D:
	var dir := to - from
	if dir.length() < 0.01:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	return Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.BACK), from)


func finish() -> void:
	ripped = true
	if doll != null:
		doll.queue_free()
		doll = null
	if is_instance_valid(who) and who.death == self:
		who.death = null
	if game.deaths.get(id) == self:
		game.deaths.erase(id)
	set_process(false)
	queue_free()
