extends CanvasLayer
## Everything on the screen: what to do now, the compass, your health and pack, the door and the fog, messages,
## and the workbench, pause and game-over panels.

const GD := preload("res://scripts/data/game_data.gd")
const Ui := preload("res://scripts/game/ui.gd")
const Bunker := preload("res://scripts/game/bunker.gd")
const Cave := preload("res://scripts/game/cave.gd")
const V := preload("res://scripts/data/vehicles.gd")
const Story := preload("res://scripts/data/story.gd")
const Model := preload("res://scripts/game/monster_model.gd")

const SAYINGS := ["Come here!", "Monsters!", "Raiders!", "I need a medikit!", "Shut the door!", "I found supplies", "Going outside", "Coming back in"]

var game: Node
var face: Control               # everything that's drawn
var post: ColorRect             # night vision, thermal, mask, hurt (shaders/screen.gdshader)
var panel: Control              # the open menu, if any
var panel_kind := ""
var _opened := 0.0
var _msgs: Array = []           # [text, kind, time left]
var _note := ["", true, 0.0]
var map_on := false
var scan: Control               # the little map with the scanner, always on the screen (under the bunker's box)
var _goal: Variant = null       # where the thing to do now is (a Vector3), or null: drawn on the maps, the compass and in the world
const GO := Color(1.0, 0.88, 0.2)
var _scan_near := 0             # hunters on the scanner at the last look
var _scan_calm := 0             # and the ones that aren't hunting
var _scan_beep := 0.0
const SCAN_SIZE := 230.0
var _pings := {}                # peer id -> [where, seconds left]
var _blips := 0
var _beep_t := 0.0
var telling: Array = []         # a recording being played: lines still to come
var _line_t := 0.0
var _heard := 0.0               # letters of the line shown so far
var _mask := 0.0
var _sick := 0.0
var _dead := 0.0
var _lineup: SubViewport         # what killed you, standing in a row (see _killers_picture)
var _lineup_key := ""
var _lineup_models: Array = []
var _t := 0.0
var _font: Font


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = ThemeDB.fallback_font
	var under := CanvasLayer.new()
	under.layer = 1
	add_child(under)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/screen.gdshader")
	post.material = m
	under.add_child(post)
	face = Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(_draw_all)
	add_child(face)
	scan = Control.new()
	scan.clip_contents = true          # (roads and buildings are cut off at its edge)
	scan.size = Vector2.ONE * SCAN_SIZE
	scan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scan.draw.connect(_draw_scan)
	scan.visible = false
	add_child(scan)
	_grab()


func _grab() -> void:
	if not Settings.has_arg("shots") and not Settings.has_arg("test") and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- messages
func message(text: String, kind: String) -> void:
	_msgs.append([text, kind, 7.0 if kind in ["bad", "big"] else 5.0])
	while _msgs.size() > 4:
		_msgs.pop_front()


func note(text: String, good: bool) -> void:
	_note = [text, good, 2.8]


## Play a recording: one line after another at the bottom of the screen, while the game goes on.
func story(lines: Array) -> void:
	telling = lines.duplicate()
	_line_t = 0.0
	_heard = 0.0


func _process(delta: float) -> void:
	_t += delta
	if not telling.is_empty() and not get_tree().paused:
		_line_t += delta
		_heard += delta * 34.0
		if _line_t > 2.0 + str(telling[0]).length() * 0.052:
			telling.pop_front()
			_line_t = 0.0
			_heard = 0.0
			if telling.size() % 3 == 1:
				Sfx.play2d("whisper", -5.0, randf_range(0.8, 1.0))
	for i in range(_msgs.size() - 1, -1, -1):
		_msgs[i][2] -= delta
		if _msgs[i][2] <= 0.0:
			_msgs.remove_at(i)
	_note[2] -= delta
	if game.me == null:
		scan.visible = false
		return
	scan.visible = Settings.show_scanner and panel == null and not map_on and not game.my()["dead"]
	if scan.visible:
		scan.position = Vector2(face.size.x - 20.0 - SCAN_SIZE, 222.0)
		scan.queue_redraw()
	if Input.is_action_just_pressed("menu"):
		if panel_kind == "over":
			pass
		elif panel:
			close_panel()
		else:
			open_pause()
	if Input.is_action_just_pressed("map") and panel == null:
		map_on = not map_on
		Sfx.play2d("ui_click")
	if Input.is_action_just_pressed("help") and panel == null:
		Settings.show_help = not Settings.show_help
		Settings.save()
	if panel_kind == "say":
		for i in SAYINGS.size():
			if Input.is_action_just_pressed("slot%d" % (i + 1)):
				game.do("say", i)
				close_panel()
				break
	if panel_kind in ["bench", "intel", "trade"] and _t - _opened > 0.3 and Input.is_action_just_pressed("use"):
		close_panel()
	var v: Dictionary = game.my()
	_mask = move_toward(_mask, 1.0 if v["on"] and not v["dead"] else 0.0, delta * 3.5)
	_sick = move_toward(_sick, 1.0 if v.get("sick", false) else 0.0, delta * 0.7)
	var scene: bool = is_instance_valid(game.me.death)           # it's still killing you: you see it clearly
	_dead = move_toward(_dead, (0.15 if scene else 1.0) if v["dead"] else 0.0, delta * 2.0)
	if not v["dead"] and _lineup != null:
		_lineup.queue_free()
		_lineup = null
		_lineup_key = ""
		_lineup_models.clear()
	for lm: Node3D in _lineup_models:
		Model.animate(lm, {"speed": 0.0, "mood": "angry", "attack": 0.0, "stun": false, "melt": 0.0}, delta)
	var m := post.material as ShaderMaterial
	var me: Node3D = game.me
	m.set_shader_parameter("mode", me.seeing())
	m.set_shader_parameter("crack", clampf(1.0 - v["glass"] / 100.0, 0.0, 1.0) if v["on"] else 0.0)
	m.set_shader_parameter("dust", me.dust if v["on"] else 0.0)
	m.set_shader_parameter("level", float(game.st["vision"]))
	m.set_shader_parameter("mask", _mask)
	m.set_shader_parameter("hurt", clampf(me.hurt_v + (0.35 * (1.0 - v["hp"] / 35.0) if v["hp"] < 35.0 else 0.0), 0.0, 1.0))
	m.set_shader_parameter("fog_sick", _sick)
	m.set_shader_parameter("blood", me.blood if Settings.gore and not v["dead"] else 0.0)
	m.set_shader_parameter("dead", _dead)
	m.set_shader_parameter("scope", 1.0 if me.scoped() and me._aim_f > 0.85 else 0.0)
	face.queue_redraw()


# ---------------------------------------------------------------- drawing
func _text(at: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	if align == HORIZONTAL_ALIGNMENT_CENTER and width < 0.0:
		at.x -= _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
		align = HORIZONTAL_ALIGNMENT_LEFT
	elif align == HORIZONTAL_ALIGNMENT_RIGHT and width < 0.0:
		at.x -= _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		align = HORIZONTAL_ALIGNMENT_LEFT
	face.draw_string_outline(_font, at, s, align, width, size, 5, Color(0, 0, 0, 0.75 * c.a))
	face.draw_string(_font, at, s, align, width, size, c)


func _box(r: Rect2, c := Color(0.03, 0.04, 0.03, 0.55)) -> void:
	face.draw_rect(r, c)


func _bar(at: Vector2, w: float, name_: String, value: float, c: Color) -> void:
	var low := value < 25.0 and fmod(_t, 0.7) < 0.35
	_text(at + Vector2(0, 15), name_, 17, Ui.RED if low else Ui.INK)
	var r := Rect2(at + Vector2(84, 1), Vector2(w, 16))
	face.draw_rect(r, Color(0, 0, 0, 0.6))
	face.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2((w - 4) * clampf(value / 100.0, 0.0, 1.0), 12)), Ui.RED if low else c)


func _draw_all() -> void:
	if game.me == null or panel_kind == "over":
		return
	var s := face.size
	var v: Dictionary = game.my()
	var me: Node3D = game.me
	if v["dead"] and is_instance_valid(me.death):       # it's killing you: nothing on the screen but that
		_draw_dead(s, v)
		return
	_draw_marks(s)
	_draw_people(s)
	if v["dead"]:
		_goal = null
		_draw_dead(s, v)
	else:
		_draw_todo(v, me)
		_draw_goal(s, me)
		if panel == null:
			_draw_cross(s, me)
			_draw_prompt(s, me)
		_draw_you(s, v)
		if me.riding != 0:
			_draw_dash(s, me)
		if me.hands_free():
			_draw_hands(s, v, me)
		_draw_watch(s, v, me)
		if scan.visible:          # what the scanner says, under the little map
			var y := scan.position.y + SCAN_SIZE
			_box(Rect2(scan.position.x, y, SCAN_SIZE, 26))
			var t := "%d HUNTING YOU" % _scan_near if _scan_near > 0 else ("%d near, not hunting" % _scan_calm if _scan_calm > 0 else "Scanner, %d m: nothing near" % int(GD.SCAN_RANGE))
			_text(Vector2(scan.position.x + SCAN_SIZE * 0.5, y + 19), t, 15, Color(1.0, 0.3, 0.22) if _scan_near > 0 else (Ui.AMBER if _scan_calm > 0 else Ui.DIM), HORIZONTAL_ALIGNMENT_CENTER)
		_draw_keys(s)
	_draw_compass(s, me)
	_draw_boss(s)
	_draw_story(s)
	_draw_bunker(s)
	if map_on and not v["dead"]:
		_draw_map(s, me)
	_draw_msgs(s)


func _draw_cross(s: Vector2, me: Node3D) -> void:
	var c := s * 0.5
	if me.riding != 0 and not me.hands_free():
		if me.seat == game.cars[me.riding].gun_seat():
			for k in 4:
				var dd := Vector2.RIGHT.rotated(PI * 0.25 + k * PI * 0.5)
				face.draw_line(c + dd * 9, c + dd * 17, Color(1, 1, 1, 0.85), 2.5)
			face.draw_circle(c, 2.0, Ui.RED)
			if me.hit_mark > 0.0:
				face.draw_arc(c, 13, 0, TAU, 24, Color(1, 1, 1, me.hit_mark), 2.5)
		return
	if me.gun() != "" and me._aim_f < 0.7:
		var g: float = 5.0 + me.moving.length() * 1.6
		var col := Color(1, 1, 1, 0.8)
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			face.draw_line(c + d * g, c + d * (g + 7), Color(0, 0, 0, 0.6), 4.0)
			face.draw_line(c + d * g, c + d * (g + 7), col, 2.0)
	elif me.gun() == "" or me._aim_f < 0.7:
		face.draw_circle(c, 2.5, Color(1, 1, 1, 0.7))
	elif not me.scoped():
		face.draw_circle(c, 2.0, Ui.RED)
	if me.hit_mark > 0.0:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			face.draw_line(c + d * 8, c + d * 15, Color(1, 1, 1, me.hit_mark), 2.5)
	var r: float = me.reloading()
	if r > 0.0:
		face.draw_arc(c, 24, -PI / 2, -PI / 2 + TAU * r, 32, Ui.ACID, 4.0)
		_text(c + Vector2(0, 52), "Reloading", 17, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)


func _key(at: Vector2, k: String, big := 24) -> float:
	var w := _font.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + 16.0
	face.draw_rect(Rect2(at + Vector2(0, -big), Vector2(w, big + 10)), Color(0.9, 0.9, 0.82))
	face.draw_rect(Rect2(at + Vector2(0, 6), Vector2(w, 4)), Color(0.55, 0.55, 0.48))
	face.draw_string(_font, at + Vector2(8, 0), k, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(0.08, 0.09, 0.07))
	return w


func _draw_prompt(s: Vector2, me: Node3D) -> void:
	var t: Dictionary = me.target
	if me.slot >= 2 and me._ghost_kind != "":
		_text(Vector2(s.x * 0.5, s.y * 0.62), "Click to put the %s down" % GD.TRAPS[me._ghost_kind]["name"] if me._ghost_ok else "No room there", 24, Ui.ACID if me._ghost_ok else Ui.RED, HORIZONTAL_ALIGNMENT_CENTER)
	elif not t.is_empty():
		var text: String = t["text"]
		var long: String = t["long"]
		var y := s.y * 0.62
		var lines: Array = []
		if text != "":
			lines.append(text)
		if long != "":
			lines.append(("or hold to %s" % long) if text != "" else "Hold: %s" % long)
		for l: String in lines:
			var w := _font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			var x := s.x * 0.5 - (w + 46.0) * 0.5
			var kw := _key(Vector2(x, y), "E")
			_text(Vector2(x + kw + 12, y), l, 24, Ui.INK)
			y += 42.0
		if me.hold > 0.0:
			face.draw_arc(s * 0.5, 34, -PI / 2, -PI / 2 + TAU * me.hold, 40, Ui.ACID, 7.0)
	if _note[2] > 0.0:
		_text(Vector2(s.x * 0.5, s.y * 0.75), _note[0], 25, Color(Ui.ACID if _note[1] else Ui.AMBER, minf(1.0, _note[2] * 2.0)), HORIZONTAL_ALIGNMENT_CENTER)


## The one thing to do now.
func _advice(v: Dictionary, me: Node3D) -> Array:
	var s: Dictionary = game.st
	var ins: bool = me.inside()
	var h: float = s["hour"]
	var safe: bool = v["has"] and v["on"]
	var home := Bunker.DOOR_POS          # (from outside, anything in the bunker is shown as its door: see goal())
	if Net.silence() > 3.0:          # a friend: the Wi-Fi has gone quiet, or the host's game has stopped
		return ["NO WORD FROM THE HOST", "%d seconds. Waiting for the Wi-Fi... (or Esc > Main menu, then Join again)" % int(Net.silence()), Ui.RED]
	if s["after"]:
		return _after(v, me, ins)
	if not ins and not safe:
		return ["PUT YOUR GAS MASK ON!", "Press G", Ui.RED] if v["has"] else ["GET OUT OF THE FOG!", "It's poison. You can make a quick dash, but not for long.", Ui.RED, home]
	if s["broken"]:
		return ["FIX THE DOOR!", "Stand by it and hold E", Ui.RED, home]
	if v["on"] and not ins and game.counts_filters() and v["filter"] < 45.0 and v["pack"]["filter"] == 0:
		return ["YOUR FILTER'S RUNNING OUT", "%d seconds of air. Get back to the bunker!" % int(v["filter"]), Ui.RED, home]
	if me.riding != 0:
		var i: Dictionary = s["cars"][me.riding]
		var cd: Dictionary = game.cars[me.riding].d
		if not i["run"]:
			return ["IT'S BROKEN DOWN", "Get out (E) and fix it with scrap", Ui.RED]
		if i["fuel"] <= 0.0:
			return ["OUT OF FUEL", "Get out (E). The Gas Station has some; cans turn up in garages and car boots", Ui.RED, Vector3(64, 0, 27)]
		if i["fuel"] < 15.0:
			return ["LOW ON FUEL", "%d%% left" % int(i["fuel"]), Ui.AMBER]
		if i["hp"] < float(cd["hp"]) * 0.25:
			return ["IT'S FALLING APART", "Stop and fix it before it breaks down", Ui.AMBER]
	if s["door_t"] > 0.0 and ins:
		var left := maxf(0.0, GD.DOOR_LIMIT - s["door_t"])
		return ["SHUT THE DOOR!", "The fog gets in in %d s" % ceili(left) if left > 0.0 else "The fog is coming in!", Ui.RED if left < 6.0 else Ui.AMBER, home]
	if ins and s["fog"] > GD.FOG_HURTS and not safe:
		return ["FOG IN THE BUNKER", "Wear your mask (G) until the air is clean", Ui.RED]
	if v["hp"] < 35.0 and v["pack"]["medikit"] > 0:
		return ["YOU'RE BADLY HURT", "Press T to use a medikit", Ui.RED]
	var p0: Dictionary = v["pack"]
	if not s["mother"]:
		for tid: int in game.traps:
			if game.traps[tid]["kind"] == "charge":
				return ["RUN!", "Get away from the tank!", Ui.RED]
		if p0["charge"] > 0:
			return ["BLOW UP THE SOURCE", "Press 6, put the charge by the tank, and run", Ui.RED, Cave.SOURCE]
		if Cave.inside(me.global_position):
			return ["FIND WHERE THE FOG COMES FROM", "Something tore open behind her. There are charges in the lab.", Ui.AMBER, Cave.CRATE]
	if s["boss"] >= 0.0:
		return ["KILL THE MOTHER", "Get out of the red rings. When her chest opens, shoot the heart.", Ui.RED]
	if Cave.inside(me.global_position):
		return ["FIND THE MOTHER", "Shoot or burn the eggs before you get close", Ui.AMBER, Cave.THRONE]
	if s["raid"] > 0:
		return ["RAIDERS!", "Shoot them before they get to your food", Ui.RED]
	var odd := _odd_one(me, ins)
	if not odd.is_empty():
		return odd
	if game.is_night():
		if not ins and me.riding != 0:
			return ["DRIVE HOME!", "They're hunting you. Run them over on the way. Follow the yellow marker.", Ui.RED, home]
		if not ins:
			return ["GET INSIDE!", "They're hunting you", Ui.RED, home]
		if me.gun() == "":
			return ["TAKE A GUN", "They're on the wall downstairs", Ui.AMBER, _spot("gun")]
		if s["door_hp"] < 45.0:
			return ["THE DOOR WON'T LAST", "Stand by it and hold E to fix it", Ui.AMBER, home]
		return ["STAY INSIDE UNTIL MORNING", "Shoot out of the windows. Press V for night vision.", Ui.INK]
	for uid: int in game.foes:
		var f: Node3D = game.foes[uid]
		if not ins and f.kind != "raider" and f.global_position.distance_to(me.global_position) < 17.0:
			if f.mode == 1:
				return ["STOP RUNNING!", "It's getting angry", Ui.AMBER]
			if f.mode == 2:
				return ["IT'S AFTER YOU!", "Run for the bunker or fight", Ui.RED, home]
			if f.mode == 0:
				return ["WALK, DON'T RUN", "It won't hurt you unless you run at it or shoot", Ui.INK]
	for uid: int in game.foes:
		if game.foes[uid].kind == "trader" and game.foes[uid].mode == 1 and ins:
			return ["SOMEBODY'S AT THE WINDOW", "A lantern means a trader: press E at the front window. No lantern? It's a trap: shoot first.", Ui.AMBER, _spot("shutter")]
	if v["on"] and maxf(me.dust, me.blood) > 0.6:
		return ["WIPE YOUR MASK", "Press Z", Ui.INK]
	if me.light_on and me.battery < 30.0:
		return ["YOUR TORCH IS DYING", "Hold F to wind it up", Ui.AMBER]
	if me.riding == 0 and not ins and p0["scrap"] >= 4:
		for c: int in game.cars:
			var i: Dictionary = s["cars"][c]
			if not i["run"] and me.global_position.distance_to(i["pos"]) < 22.0:
				return ["YOU COULD FIX THAT", "%s: hold E next to it, it takes scrap" % V.ALL[i["kind"]]["name"], Ui.ACID, i["pos"]]
	if h > 18.5 and not ins:
		return ["NIGHT IS COMING", "Go back to the bunker", Ui.AMBER, home]
	if not v["has"]:
		return ["GET A GAS MASK", "On the hooks by the door" if s["masks"] > 0 else "Dash to the Old House: there are two in the locker", Ui.INK, _spot("masks") if s["masks"] > 0 else _place("oldhouse")]
	if me.guns[0] == "":
		return ["TAKE A GUN", "They're on the wall. Ammo and armour too, all free", Ui.INK, _spot("gun")]
	var p: Dictionary = v["pack"]
	if minf(v["food"], v["water"]) < 45.0:
		if p["food"] + p["water"] > 0:
			return ["EAT OR DRINK", "Press Q", Ui.AMBER]
		if s["food"] + s["water"] > 0:
			return ["EAT OR DRINK", "Upstairs in the bunker", Ui.AMBER, _spot("food" if s["food"] > 0 and (v["food"] <= v["water"] or s["water"] == 0) else "water")]
	if p["intel"] > 0:
		return ["YOU'VE GOT INTEL", "Pin it on the board in the bunker" if not ins else "Pin it on the board by the door", Ui.ACID, _spot("intel")]
	if p["food"] >= GD.PACK["food"] or p["water"] >= GD.PACK["water"] or p["scrap"] >= 20:
		return ["TAKE IT HOME", "Food and water go upstairs, scrap on the workbench", Ui.INK, _spot("food" if p["food"] > 0 else ("water" if p["water"] > 0 else "bench"))]
	if ins and int(s["radio_day"]) != int(s["day"]) and int(s["day"]) >= 2 and h < 12.0:
		return ["LISTEN TO THE RADIO", "It's on the small table by the door. It knows what's coming today", Ui.INK, _spot("radio")]
	if ins and p["food"] + p["water"] > 0:
		return ["PUT YOUR FOOD AND WATER AWAY", "On the shelves upstairs", Ui.INK, _spot("food" if p["food"] > 0 else "water")]
	if me.riding != 0 and not s["cars"][me.riding]["cargo"].is_empty() and game.car_home(me.riding):
		return ["UNLOAD", "Get out (E) and press E at the back of it", Ui.ACID]
	if ins and s["scrap"] + p["scrap"] >= 7 and game.traps.is_empty() and p["turret"] + p["lure"] + p["shock"] == 0:
		return ["MAKE A TRAP", "At the workbench, before it gets dark", Ui.INK, _spot("bench")]
	if s["cave"] or (game.intel_step() >= 2 and h < 17.0):
		var missing := _not_ready(v, me)
		if missing != "":
			var where: Variant = null          # (where that is: how the line starts says which)
			for e: Array in [["Make", _spot("bench")], ["Take a medikit", _place("clinic")], ["Put your armour", _spot("armor")], ["Eat", _spot("food")], ["Take a second", _spot("gun")]]:
				if missing.begins_with(e[0]):
					where = e[1]
			return ["GET READY FOR THE CAVE", missing, Ui.ACID, where] if where != null else ["GET READY FOR THE CAVE", missing, Ui.ACID]
		var mouth := Vector3(Cave.MOUTH.x, 0, Cave.MOUTH.y)
		if not s["cave"]:
			return ["ATTACK THE CAVE", "Put a Blast Charge (6) against the wall at the mouth, then run", Ui.ACID, mouth]
		return ["ATTACK THE CAVE", "She's at the far end. Go together.", Ui.ACID, Cave.THRONE if Cave.inside(me.global_position) else mouth]
	var near := ""
	var d := INF
	var at := Vector3.ZERO
	for c in game.world.containers.size():
		if not game.empty.has(c):
			var q: Dictionary = game.world.containers[c]
			var dist: float = me.global_position.distance_to(q["pos"])
			if dist < d and q["place"] != "wrecked car":
				d = dist
				near = q["place"]
				at = q["pos"]
	if near == "":
		return ["SEARCH FOR FOOD AND WATER", "Everything's been searched. More turns up each morning.", Ui.INK]
	return ["SEARCH FOR FOOD AND WATER", "%s is the nearest" % near, Ui.INK, at]


## After the fog: no masks, no door to watch, no cave. Stay alive while the last of them die off, and rebuild.
func _after(v: Dictionary, me: Node3D, ins: bool) -> Array:
	var s: Dictionary = game.st
	var p: Dictionary = v["pack"]
	var home := Bunker.DOOR_POS
	if s["broken"]:
		return ["FIX THE DOOR!", "Stand by it and hold E", Ui.RED, home]
	if me.riding != 0:
		var i: Dictionary = s["cars"][me.riding]
		if not i["run"]:
			return ["IT'S BROKEN DOWN", "Get out (E) and fix it with scrap", Ui.RED]
		if i["fuel"] <= 0.0:
			return ["OUT OF FUEL", "Get out (E). The Gas Station has some; cans turn up in garages and car boots", Ui.RED, Vector3(64, 0, 27)]
		if i["fuel"] < 15.0:
			return ["LOW ON FUEL", "%d%% left" % int(i["fuel"]), Ui.AMBER]
	if v["hp"] < 35.0 and p["medikit"] > 0:
		return ["YOU'RE BADLY HURT", "Press T to use a medikit", Ui.RED]
	if maxf(absf(me.global_position.x), absf(me.global_position.z)) > GD.EDGE - 14.0:
		return ["TURN BACK", "Nothing lives beyond the valley: the ground itself is poison", Ui.RED, home]
	if s["raid"] > 0:
		return ["RAIDERS!", "Shoot them before they get to your food", Ui.RED]
	var odd := _odd_one(me, ins)
	if not odd.is_empty():
		return odd
	var left: int = GD.AFTER_NIGHTS - game.after_n()
	if game.is_night() and game.share() > 0.0:
		if not ins:
			return ["GET INSIDE!", "The last of them still hunt at night", Ui.RED, home]
		return ["STAY INSIDE UNTIL MORNING", "Fewer every night: %d more night%s and they're gone" % [left, "" if left == 1 else "s"], Ui.INK]
	for uid: int in game.foes:
		var f: Node3D = game.foes[uid]
		if not ins and f.kind != "raider" and f.kind != "trader" and f.mode == 2 and f.global_position.distance_to(me.global_position) < 17.0:
			return ["IT'S AFTER YOU!", "Run for the bunker or fight", Ui.RED, home]
		if f.kind == "trader" and f.mode == 1 and ins:
			return ["SOMEBODY'S AT THE WINDOW", "A lantern means a trader: press E at the front window", Ui.AMBER, _spot("shutter")]
	if minf(v["food"], v["water"]) < 45.0:
		if p["food"] + p["water"] > 0:
			return ["EAT OR DRINK", "Press Q", Ui.AMBER]
		if s["food"] + s["water"] > 0:
			return ["EAT OR DRINK", "Upstairs in the bunker", Ui.AMBER, _spot("food" if s["food"] > 0 and (v["food"] <= v["water"] or s["water"] == 0) else "water")]
	if s["rebuilt"]:
		return ["THE VALLEY IS YOURS", "Everything's rebuilt. Explore, trade, call on the families.", Ui.ACID]
	var nx: Array = game.rebuild.next_site(me.global_position)
	if nx.is_empty():
		return ["EXPLORE THE VALLEY", "You can see for miles now. M is the map.", Ui.ACID]
	var pr: Dictionary = nx[0]
	var need: int = int(pr["cost"]) - int(s["built"].get(pr["id"], 0))
	var why: String = game.cant_build(pr["id"])
	if why != "":
		return [str(pr["do"]).to_upper(), why, Ui.AMBER, nx[1]]
	if p["scrap"] + s["scrap"] > 0:
		var far: bool = me.riding == 0 and me.global_position.distance_to(nx[1]) > 90.0
		return [str(pr["do"]).to_upper(), ("It's a long way: take a vehicle. " if far else "") + "Hold E at its sign: %d more scrap. You get: %s" % [need, pr["gives"]], Ui.ACID, nx[1]]
	var near := ""
	var d := INF
	var at := Vector3.ZERO
	for c in game.world.containers.size():
		var q: Dictionary = game.world.containers[c]
		var dist: float = me.global_position.distance_to(q["pos"])
		if not game.empty.has(c) and dist < d and q["kind"] in ["crate", "toolbox", "locker", "trunk"]:
			d = dist
			near = q["place"]
			at = q["pos"]
	if near == "":
		return ["FIND SCRAP", "To %s (%d more). Everything's been searched: more turns up each morning." % [str(pr["do"]).to_lower(), need], Ui.INK]
	return ["FIND SCRAP", "To %s (%d more). Try the %s: crates, toolboxes, lockers, car boots" % [str(pr["do"]).to_lower(), need, near], Ui.INK, at]


## One of the newer monsters hunting close by: what to do about it (the howler first, it's the one to shoot).
func _odd_one(me: Node3D, ins: bool) -> Array:
	var best: Array = []
	var rank := 9
	for uid: int in game.foes:
		var f: Node3D = game.foes[uid]
		if not GD.MET.has(f.kind) or f.mode != 2 or f.is_down():
			continue
		var d: float = f.global_position.distance_to(me.global_position)
		if f.kind == "howler" and d < 40.0 and rank > 0:
			rank = 0
			best = ["KILL THE HOWLER FIRST", "It's calling the others", Ui.RED, f.global_position]
		elif f.kind == "shade" and d < (12.0 if ins else 22.0) and rank > 1:
			rank = 1
			best = ["A PALE ONE!", "It only moves in the dark: keep your torch (F) on it. Thermal can't see it.", Ui.RED]
		elif f.kind == "spitter" and d < 28.0 and not ins and rank > 2:
			rank = 2
			best = ["A SPITTER!", "Step out of the green ring. Wipe your mask with Z.", Ui.RED, f.global_position]
	return best


## Where a thing in the bunker is (the first one of that kind you can press E on).
func _spot(kind: String) -> Vector3:
	for u: Dictionary in game.world.bunker.uses:
		if u["kind"] == kind:
			return u["pos"]
	return Bunker.DOOR_POS


func _place(id: String) -> Vector3:
	for p: Dictionary in GD.PLACES:
		if p["id"] == id:
			return Vector3(p["pos"].x, 0, p["pos"].y)
	return Vector3.ZERO


## Where to go for the thing to do now: the fourth part of _advice(), or null when it isn't a place. Something inside
## the bunker, seen from outside, is the bunker's door.
func goal(a: Array, me: Node3D) -> Variant:
	if a.size() < 4:
		return null
	var g: Vector3 = a[3]
	if Bunker.inside(g) and not me.inside():
		return Bunker.DOOR_POS + Vector3(0, 0, 0.9)
	return g


## The one thing still missing before you go for the cave ("" = ready).
func _not_ready(v: Dictionary, me: Node3D) -> String:
	var p: Dictionary = v["pack"]
	if p["charge"] == 0 and not game.st["cave"]:
		return "Make a Blast Charge at the workbench (%d scrap)" % GD.TRAPS["charge"]["cost"]
	if p["medikit"] == 0:
		return "Take a medikit. The Clinic has some."
	if v["armor"] < 60.0:
		return "Put your armour on"
	if minf(v["food"], v["water"]) < 50.0:
		return "Eat and drink first"
	if p["fire"] == 0 and game.st["scrap"] >= GD.TRAPS["fire"]["cost"]:
		return "Make some Fire Bombs at the workbench"
	if me.guns[1] == "":
		return "Take a second gun"
	return ""


func _draw_boss(s: Vector2) -> void:
	var b: float = game.st["boss"]
	if b < 0.0:
		return
	var w := 640.0
	var x := s.x * 0.5 - w * 0.5
	var y := s.y - 78.0
	_text(Vector2(s.x * 0.5, y - 8), "THE MOTHER", 26, Ui.RED, HORIZONTAL_ALIGNMENT_CENTER)
	face.draw_rect(Rect2(x, y, w, 18), Color(0, 0, 0, 0.7))
	face.draw_rect(Rect2(x + 2, y + 2, (w - 4) * b, 14), Color(0.72, 0.06, 0.04))
	face.draw_rect(Rect2(x + w * 0.5 - 1, y, 2, 18), Color(0, 0, 0, 0.8))


func _draw_story(s: Vector2) -> void:
	if telling.is_empty():
		return
	var line := str(telling[0]).substr(0, int(_heard))
	var full := _font.get_string_size(str(telling[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
	var y := s.y * 0.81
	_box(Rect2(s.x * 0.5 - full * 0.5 - 26, y - 34, full + 52, 52), Color(0.0, 0.02, 0.0, 0.78))
	_text(Vector2(s.x * 0.5 - full * 0.5, y), line, 27, Color(0.62, 1.0, 0.55))


func _draw_todo(v: Dictionary, me: Node3D) -> void:
	var a := _advice(v, me)
	_goal = goal(a, me)
	var far := "" if _goal == null else "%d m" % int(me.global_position.distance_to(_goal))
	var lead := _font.get_string_size(far, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 34.0 if far != "" else 0.0
	var w := maxf(_font.get_string_size(a[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x, _font.get_string_size(a[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + lead) + 34.0
	_box(Rect2(20, 20, w, 76))
	var c: Color = a[2]
	if c == Ui.RED and fmod(_t, 0.8) < 0.4:
		c = Color(1.0, 0.75, 0.7)
	face.draw_rect(Rect2(20, 20, 5, 76), a[2])
	_text(Vector2(38, 52), a[0], 27, c)
	if far != "":          # how far it is, with the same yellow diamond as on the maps
		_diamond(face, Vector2(46, 75), 7.0)
		_text(Vector2(60, 82), far, 19, GO)
	_text(Vector2(38 + lead, 82), a[1], 19, Ui.INK)


func _diamond(on: CanvasItem, q: Vector2, r: float, c := GO) -> void:
	on.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r - 3), q + Vector2(r + 3, 0), q + Vector2(0, r + 3), q + Vector2(-r - 3, 0)]), Color(0, 0, 0, 0.7))
	on.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r), q + Vector2(r, 0), q + Vector2(0, r), q + Vector2(-r, 0)]), c)


## The yellow marker in the world: where the thing to do now is, and how far. Off to one side or behind you, an
## arrow at that edge of the screen says which way to turn.
func _draw_goal(s: Vector2, me: Node3D) -> void:
	if _goal == null or panel != null or map_on:
		return
	var g: Vector3 = _goal
	var d := me.global_position.distance_to(g)
	if d < 2.2:
		return
	var cam: Camera3D = me.cam
	var at := g + Vector3(0, 0.5 if g.y > 0.3 else 1.6, 0)
	var q := cam.unproject_position(at)
	if not cam.is_position_behind(at) and Rect2(70, 110, s.x - 140, s.y - 260).has_point(q):
		var bob := 4.0 * sin(_t * 4.0)
		_diamond(face, q + Vector2(0, bob - 14), 9.0)
		_text(q + Vector2(0, 22), "%d m" % int(d), 17, GO, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var to := Vector2(g.x - me.global_position.x, g.z - me.global_position.z)
	var side := signf(to.dot(Vector2(cos(me.yaw), -sin(me.yaw))))          # +1: it's to my right
	if side == 0.0:
		side = 1.0
	var behind := to.dot(Vector2(-sin(me.yaw), -cos(me.yaw))) < 0.0
	var e := Vector2(s.x * 0.5 + side * (s.x * 0.5 - 300.0), s.y * 0.5 - 40.0)
	var k := 1.0 + 0.15 * sin(_t * 6.0)
	face.draw_colored_polygon(PackedVector2Array([e + Vector2(side * 26 * k, 0), e + Vector2(-side * 8, -20 * k), e + Vector2(-side * 8, 20 * k)]), GO)
	_text(e + Vector2(0, 46), ("TURN ROUND  %d m" if behind else "%d m") % int(d), 17, GO, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_you(s: Vector2, v: Dictionary) -> void:
	var y := s.y - 176.0
	_box(Rect2(20, y - 10, 300, 166))
	var xp := int(v.get("xp", 0))
	var lv := GD.level(xp)
	var top := lv >= GD.LEVEL_MAX
	var from := GD.level_xp(lv)
	var to := GD.level_xp(lv + 1)
	_text(Vector2(32, y + 15), "Level %d" % lv, 17, GO)
	var xr := Rect2(Vector2(116, y + 1), Vector2(190, 16))
	face.draw_rect(xr, Color(0, 0, 0, 0.6))
	face.draw_rect(Rect2(xr.position + Vector2(2, 2), Vector2(186.0 * (1.0 if top else clampf(float(xp - from) / float(to - from), 0.0, 1.0)), 12)), GO.darkened(0.15))
	_text(xr.position + Vector2(95, 13), "TOP LEVEL" if top else "%d / %d XP" % [xp - from, to - from], 12, Color(0, 0, 0, 0.85) if top else Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)
	y += 26.0
	_bar(Vector2(32, y), 190, "Health", v["hp"] / (GD.HP + GD.LEVEL_HP * (lv - 1)) * 100.0, Color(0.75, 0.25, 0.2))
	_bar(Vector2(32, y + 24), 190, "Armour", v["armor"], Color(0.55, 0.6, 0.65) if v["armor"] > 0.0 else Color(0.3, 0.3, 0.3))
	_bar(Vector2(32, y + 48), 190, "Food", v["food"], Color(0.8, 0.58, 0.25))
	_bar(Vector2(32, y + 72), 190, "Water", v["water"], Color(0.3, 0.6, 0.85))
	var p: Dictionary = v["pack"]
	var items: PackedStringArray = []
	for k: Array in [["food", "food"], ["water", "water"], ["scrap", "scrap"], ["medikit", "medikit"], ["mask", "spare mask"], ["intel", "INTEL"], ["mil", "army rounds"], ["flare", "flares"], ["fuel", "fuel"]]:
		if p[k[0]] > 0:
			items.append("%d %s" % [p[k[0]], k[1]])
	_text(Vector2(32, y + 116), "Pack: " + (", ".join(items) if items.size() > 0 else "empty"), 17, Ui.DIM if items.is_empty() else Ui.INK)


func _draw_hands(s: Vector2, v: Dictionary, me: Node3D) -> void:
	var x := s.x - 20.0
	var y := s.y - 34.0
	var g: String = me.gun()
	if g != "":
		_text(Vector2(x, y - 44), GD.GUNS[g]["name"], 20, Ui.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		var low: bool = me.mags[g] <= game.gun_stats(g)["mag"] * 0.25
		_text(Vector2(x, y), "%d / %d" % [me.mags[g], me.spare[g]], 38, Ui.AMBER if me.mil_on else (Ui.RED if low else Ui.INK), HORIZONTAL_ALIGNMENT_RIGHT)
		if me.mil_on:
			_text(Vector2(x - 190, y), "ARMY ROUNDS", 16, Ui.AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	# the ten slots: the two guns, and whatever else you're carrying
	var names: Array = [me.guns[0], me.guns[1]] + GD.TRAP_ORDER
	var sx := x - 10 * 74.0
	for i in 10:
		var r := Rect2(sx + i * 74.0, y - 122, 70, 42)
		var n: int = 1 if i < 2 and names[i] != "" else (v["pack"][names[i]] if i >= 2 else 0)
		if i >= 2 and n == 0:
			_text(r.position + Vector2(29, 28), str((i + 1) % 10), 15, Color(0.6, 0.6, 0.5, 0.35))
			continue
		_box(r, Color(0.25, 0.3, 0.14, 0.8) if me.slot == i else Color(0.03, 0.04, 0.03, 0.5))
		var t := "-"
		if i < 2 and names[i] != "":
			t = {"rifle": "Rifle", "smg": "SMG", "shotgun": "Shotgun", "sniper": "Sniper", "lmg": "MG", "pistol": "Pistol", "revolver": "Revolver", "crossbow": "X-bow", "flamer": "Flamer", "plasma": "Plasma"}[names[i]]
		elif i >= 2:
			t = ["Noise", "Scare", "Shock", "Blast", "Fire", "Mine", "Sensor", "Lamp"][i - 2] + (" x%d" % n if n > 0 else "")
		_text(r.position + Vector2(5, 15), str((i + 1) % 10), 13, Ui.DIM)
		_text(r.position + Vector2(35, 35), t, 13 if t.length() > 8 else 15, Ui.INK if n > 0 else Color(0.5, 0.5, 0.45, 0.7), HORIZONTAL_ALIGNMENT_CENTER)


## What each button does. The short list sits at the side of the screen; all = true is every button, for the Esc menu.
func keys(riding: bool, all := false) -> Array:
	var k: Array = [["W S", "drive, brake, reverse"], ["A D", "steer"], ["Space", "handbrake"], ["F", "headlights"], ["Click", "horn, or the gun"], ["C", "change the view"], ["X", "next free seat"], ["E", "get out"], ["M", "map"], ["V", "night vision / thermal"], ["G", "gas mask"]] if riding else [["M", "map"], ["E", "use"], ["G", "gas mask"], ["V", "night vision / thermal"], ["F", "torch (hold: wind it up)"], ["X", "knife"], ["N", "throw a flare"], ["Z", "wipe your mask"], ["Q", "eat or drink"], ["T", "use a medikit"], ["R", "reload"], ["B", "army rounds"], ["Tab", "radio a friend"], ["Y", "mark a spot"], ["C", "crouch"]]
	if not all:
		return k + [["H", "hide this"]]
	var first: Array = [["Mouse", "look around"]] if riding else [["W A S D", "walk"], ["Shift", "run"], ["Space", "jump"], ["Mouse", "look around"], ["Click", "shoot, or put a trap down"], ["Right click", "aim"], ["1 to 0, wheel", "choose what's in your hands"]]
	return first + k + [["H", "this list on the screen, or off"], ["Esc", "this menu"]]


func _draw_keys(s: Vector2) -> void:
	if not Settings.show_help:
		_text(Vector2(30, s.y * 0.5), "H", 14, Color(Ui.ACID, 0.6))
		_text(Vector2(50, s.y * 0.5), "the buttons", 14, Color(Ui.INK, 0.5))
		return
	var k := keys(game.me.riding != 0)
	var y := s.y * 0.5 - k.size() * 10.5
	_box(Rect2(20, y - 20, 236, k.size() * 21 + 12), Color(0.03, 0.04, 0.03, 0.35))
	for e: Array in k:
		_text(Vector2(30, y), e[0], 14, Ui.ACID)
		_text(Vector2(76, y), e[1], 14, Ui.INK)
		y += 21.0


func _draw_compass(s: Vector2, me: Node3D) -> void:
	var w := 620.0
	var x0 := s.x * 0.5 - w * 0.5
	_box(Rect2(x0, 14, w, 34))
	var look: float = me.yaw
	var put := func(dir: Vector3, text: String, c: Color, size: int, y: float) -> void:
		var a := wrapf(atan2(-dir.x, -dir.z) - look, -PI, PI)
		if absf(a) < 1.15:
			_text(Vector2(s.x * 0.5 - a / 1.15 * w * 0.5, y), text, size, Color(c, 1.0 - absf(a) / 1.3), HORIZONTAL_ALIGNMENT_CENTER)
	for e: Array in [["N", Vector3.FORWARD], ["E", Vector3.RIGHT], ["S", Vector3.BACK], ["W", Vector3.LEFT]]:
		put.call(e[1], e[0], Ui.DIM, 18, 38.0)
	var here := me.global_position
	if _goal != null:          # which way the thing to do now is (at the end of the strip when it's off to one side)
		var ga := wrapf(atan2(-(_goal.x - here.x), -(_goal.z - here.z)) - look, -PI, PI)
		_diamond(face, Vector2(s.x * 0.5 - clampf(ga / 1.15, -1.0, 1.0) * w * 0.5, 15.0), 6.0)
	if not me.inside():
		put.call(-here, "BUNKER %d m" % int(here.length()), Ui.ACID, 20, 39.0)
		var list: Array = []
		for p: Dictionary in GD.PLACES:
			var at := Vector3(p["pos"].x, 0, p["pos"].y)
			list.append([at.distance_to(here), at - here, p["name"]])
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var rows: Array = [[], [], []]          # names that would overlap go on the next line
		for i in mini(4, list.size()):
			if list[i][0] < 85.0:
				var t := "%s %d m" % [list[i][2], int(list[i][0])]
				var a := wrapf(atan2(-list[i][1].x, -list[i][1].z) - look, -PI, PI)
				var cx := -a / 1.15 * w * 0.5
				var half := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 0.5 + 8.0
				for r in 3:
					if (rows[r] as Array).all(func(e: Vector2) -> bool: return absf(e.x - cx) > e.y + half):
						rows[r].append(Vector2(cx, half))
						put.call(list[i][1], t, Ui.INK, 16, 68.0 + 19.0 * r)
						break
	if game.intel_step() >= 2 or game.st["cave"]:
		var to := Vector3(Cave.MOUTH.x, 0, Cave.MOUTH.y) - here
		if not Cave.inside(here):
			put.call(to, "THE CAVE %d m" % int(to.length()), Ui.RED, 18, 127.0)
	if me.riding == 0 and not me.inside():
		for c: int in game.cars:
			var i: Dictionary = game.st["cars"][c]
			var to: Vector3 = i["pos"] - here
			if i["run"] and i.get("used", false) and to.length() > 7.0 and to.length() < 160.0:
				put.call(to, "%s %d m" % [V.ALL[i["kind"]]["name"], int(to.length())], Ui.BLUE, 15, 165.0)
	if (game.st["drop"] as Vector3) != Vector3.ZERO:
		put.call(game.st["drop"] - here, "SUPPLY DROP %d m" % int(here.distance_to(game.st["drop"])), Ui.BLUE, 17, 146.0)
	for uid: int in game.traps:
		if game.traps[uid]["kind"] == "lure" and game.traps[uid]["on"] > 0.0:
			put.call(game.traps[uid]["pos"] - here, "NOISE", Ui.AMBER, 15, 106.0)


func _draw_bunker(s: Vector2) -> void:
	var st: Dictionary = game.st
	var x := s.x - 280.0
	_box(Rect2(x, 20, 260, 190))
	var night: bool = game.is_night()
	var h: float = st["hour"]
	_text(Vector2(x + 14, 52), ("NIGHT %d" if night else "DAY %d") % st["day"], 26, Ui.BLUE if night else Ui.AMBER)
	_text(Vector2(x + 246, 52), "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0)], 26, Ui.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	# how long until it changes
	var left := (fposmod(GD.DAWN - h, 24.0) / 10.0 * GD.NIGHT_LEN) if night else (GD.DUSK - h) / 14.0 * GD.DAY_LEN
	_text(Vector2(x + 14, 76), "%s in %d:%02d" % ["Morning" if night else "Dark", int(left) / 60, int(left) % 60], 17, Ui.DIM)
	var door := "shut"
	var c := Ui.INK
	if st["broken"]:
		door = "BROKEN"
		c = Ui.RED
	elif st["door_open"] and st["after"]:
		door = "open"
	elif st["door_open"]:
		door = "OPEN %d s" % int(st["door_t"])
		c = Ui.RED if st["door_t"] > 5.0 else Ui.AMBER
	_text(Vector2(x + 14, 104), "Door: %s" % door, 18, c)
	face.draw_rect(Rect2(x + 172, 92, 74, 12), Color(0, 0, 0, 0.6))
	face.draw_rect(Rect2(x + 173, 93, 72 * st["door_hp"] / GD.DOOR_HP, 10), Ui.RED if st["door_hp"] < 35.0 else Color(0.5, 0.58, 0.4))
	_text(Vector2(x + 14, 128), "Air: %s" % ("clean" if st["fog"] <= 0.0 else "FOG %d%%" % int(st["fog"] * 100.0)), 18, Ui.INK if st["fog"] <= 0.0 else Ui.RED)
	_text(Vector2(x + 14, 152), "Upstairs: %d food, %d water" % [st["food"], st["water"]], 18, Ui.AMBER if mini(st["food"], st["water"]) == 0 else Ui.INK)
	_text(Vector2(x + 14, 176), "Workbench: %d scrap" % st["scrap"], 18, Ui.INK)
	var step: int = game.intel_step()
	if st["after"]:
		var done := 0
		for pr: Dictionary in GD.projects():
			done += 1 if game.built(pr["id"]) else 0
		_text(Vector2(x + 14, 200), "Rebuilt: %d of %d" % [done, GD.projects().size()], 18, Ui.ACID)
		return
	_text(Vector2(x + 14, 200), "Intel: %d / %d" % [st["intel"], game.intel_goal(mini(step + 1, 3))] if step < 3 else "Intel: complete", 18, Ui.ACID)


## The dashboard.
func _draw_dash(s: Vector2, me: Node3D) -> void:
	var c: Node3D = game.cars[me.riding]
	var i: Dictionary = c.info()
	var x := s.x - 330.0
	var y := s.y - (270.0 if me.hands_free() else 176.0)
	_box(Rect2(x, y, 310, 156 if not me.hands_free() else 136))
	_text(Vector2(x + 14, y + 28), V.ALL[c.kind]["name"], 22, Ui.ACID)
	_text(Vector2(x + 296, y + 34), "%d" % int(absf(c.speed) * 3.6), 34, Ui.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(Vector2(x + 296, y + 50), "km/h", 13, Ui.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	_bar(Vector2(x + 14, y + 44), 130, "Health", i["hp"] / float(c.d["hp"]) * 100.0, Color(0.55, 0.6, 0.65))
	_bar(Vector2(x + 14, y + 66), 130, "Battery" if c.kind == "golf" else "Fuel", i["fuel"], Color(0.85, 0.6, 0.2))
	var names: PackedStringArray = []
	for k in (i["seats"] as Array).size():
		var who: int = i["seats"][k]
		var what := "driver" if k == 0 else ("gun" if k == c.gun_seat() else "seat %d" % (k + 1))
		names.append("%s: %s" % [what, Net.player_name(who) if who != 0 else "-"])
	_text(Vector2(x + 14, y + 106), "   ".join(names.slice(0, 2)), 14, Ui.INK)
	if names.size() > 2:
		_text(Vector2(x + 14, y + 124), "   ".join(names.slice(2)), 14, Ui.INK)
	if c.d["gun"] != "" and not me.hands_free():
		_text(Vector2(x + 14, y + 146), "%s: %d" % [V.GUNS[c.d["gun"]]["name"], i["ammo"]], 16, Ui.AMBER if i["ammo"] > 0 else Ui.RED)


## M: the map. Places you haven't been to are question marks.
func _draw_map(s: Vector2, me: Node3D) -> void:
	var size := minf(s.y * 0.74, 720.0)
	var o := s * 0.5 - Vector2.ONE * size * 0.5 + Vector2(0, 26)
	face.draw_rect(Rect2(o - Vector2.ONE * 14, Vector2.ONE * (size + 28)), Color(0.1, 0.09, 0.06, 0.94))
	face.draw_rect(Rect2(o, Vector2.ONE * size), Color(0.3, 0.28, 0.2, 0.95))
	var at := func(x: float, z: float) -> Vector2: return o + Vector2(x + GD.HALF, z + GD.HALF) / (GD.HALF * 2.0) * size
	for i in range(1, 6):
		face.draw_line(o + Vector2(size * i / 6.0, 0), o + Vector2(size * i / 6.0, size), Color(0, 0, 0, 0.08), 1.0)
		face.draw_line(o + Vector2(0, size * i / 6.0), o + Vector2(size, size * i / 6.0), Color(0, 0, 0, 0.08), 1.0)
	for r: Array in GD.ROADS:
		face.draw_line(at.call(r[0].x, r[0].y), at.call(r[1].x, r[1].y), Color(0.16, 0.15, 0.12), 6.0)
		face.draw_line(at.call(r[0].x, r[0].y), at.call(r[1].x, r[1].y), Color(0.48, 0.45, 0.34), 3.0)
	var taken: Array = []                    # names don't sit on top of each other
	for p: Dictionary in GD.PLACES:
		var q: Vector2 = at.call(p["pos"].x, p["pos"].y)
		if game.st["seen"].has(p["id"]):
			face.draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), Color(0.85, 0.82, 0.66))
			var wide := _font.get_string_size(p["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			for dy: float in [-9.0, 20.0, -24.0, 35.0, 50.0]:
				var r := Rect2(q.x - wide * 0.5, q.y + dy - 12.0, wide, 14.0)
				if taken.all(func(o: Rect2) -> bool: return not o.intersects(r)):
					taken.append(r)
					_text(q + Vector2(0, dy), p["name"], 14, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)
					break
		else:
			_text(q + Vector2(0, 7), "?", 22, Color(0.95, 0.85, 0.5, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	if game.intel_step() >= 2 or game.st["cave"]:
		var q: Vector2 = at.call(-108.0, -108.0)
		face.draw_arc(q, 15, 0, TAU, 28, Ui.RED, 3.5)
		_text(q + Vector2(0, -20), "THE CAVE", 15, Ui.RED, HORIZONTAL_ALIGNMENT_CENTER)
	if game.st["after"]:                 # what's been rebuilt (green) and what can be now (yellow)
		for pr: Dictionary in GD.projects():
			var w: Vector3 = GD.site(pr)[0]
			var q: Vector2 = at.call(w.x, w.z) + (Vector2(9, -9) if pr.has("place") else Vector2.ZERO)
			if game.built(pr["id"]):
				face.draw_circle(q, 4.5, Color(0, 0, 0, 0.6))
				face.draw_circle(q, 3.2, Color(0.3, 0.95, 0.4))
			elif game.cant_build(pr["id"]) == "":
				face.draw_rect(Rect2(q - Vector2(4, 4), Vector2(8, 8)), Color(0, 0, 0, 0.6))
				face.draw_rect(Rect2(q - Vector2(2.6, 2.6), Vector2(5.2, 5.2)), GO)
		_text(o + Vector2(size - 8, 22), "yellow: to rebuild    green: done", 14, Ui.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	if (game.st["drop"] as Vector3) != Vector3.ZERO:
		var q: Vector2 = at.call(game.st["drop"].x, game.st["drop"].z)
		face.draw_circle(q, 6, Ui.BLUE)
		_text(q + Vector2(0, -10), "SUPPLIES", 14, Ui.BLUE, HORIZONTAL_ALIGNMENT_CENTER)
	for c: int in game.st["cars"]:
		var i: Dictionary = game.st["cars"][c]
		if i.get("seen", false):
			var q: Vector2 = at.call(i["pos"].x, i["pos"].z)
			face.draw_circle(q, 5, Color(0.2, 0.5, 0.75) if i["run"] else Color(0.35, 0.35, 0.35))
			_text(q + Vector2(0, 19), V.ALL[i["kind"]]["name"], 13, Ui.BLUE if i["run"] else Ui.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	var b: Vector2 = at.call(0.0, 0.0)
	face.draw_rect(Rect2(b - Vector2(7, 7), Vector2(14, 14)), Ui.ACID)
	_text(b + Vector2(0, -12), "BUNKER", 15, Ui.ACID, HORIZONTAL_ALIGNMENT_CENTER)
	for id: int in game.people_nodes:
		var p: Node3D = game.people_nodes[id]
		var q: Vector2 = at.call(p.global_position.x, p.global_position.z)
		var f := Vector2(-sin(p.yaw), -cos(p.yaw))
		var col: Color = Color.WHITE if p == me else GD.TEAM_COLORS[Net.players.keys().find(id) % 4].lightened(0.3)
		face.draw_colored_polygon(PackedVector2Array([q + f * 13, q + f.rotated(2.5) * 9, q + f.rotated(-2.5) * 9]), col)
	if _goal != null:
		var gq: Vector2 = at.call(_goal.x, _goal.z)
		var mq: Vector2 = at.call(me.global_position.x, me.global_position.z)
		face.draw_dashed_line(mq, gq, Color(GO, 0.85), 2.0, 7.0)
		_diamond(face, gq, 8.0)
		_text(gq + Vector2(0, 26), "GO HERE", 14, GO, HORIZONTAL_ALIGNMENT_CENTER)
	for e: Array in scanned():          # what the scanner and the motion sensors have picked up
		var q: Vector2 = at.call(e[0].x, e[0].z)
		face.draw_circle(q, 5.5, Color(0, 0, 0, 0.6))
		face.draw_circle(q, 3.5, Ui.BLUE if e[1] == "trader" else (Color(1.0, 0.18, 0.12) if e[2] else Ui.AMBER))
	_text(o + Vector2(8, 22), "N", 20, Ui.INK)
	_text(o + Vector2(size * 0.5, size + 9), "M: put the map away", 14, Ui.DIM, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- the map on the screen, and its scanner
## What the scanner picks up: every living thing within GD.SCAN_RANGE of me, and whatever moves near a motion sensor
## somebody put down. [[where, kind, hunting], ...]. Every computer works this out for itself (nothing is sent).
func scanned() -> Array:
	var out: Array = []
	var here: Vector3 = game.me.global_position
	var sensors: Array = []
	for t: int in game.traps:
		if game.traps[t]["kind"] == "sensor":
			sensors.append(game.traps[t]["pos"])
	for uid: int in game.foes:
		var f: Node3D = game.foes[uid]
		if f.kind == "egg" or f.is_down():
			continue
		var near: bool = f.global_position.distance_to(here) <= GD.SCAN_RANGE and f.kind != "shade"      # (a pale one is cold: only a motion sensor finds it)
		if not near and f.speed_now >= 0.35:
			near = sensors.any(func(at: Vector3) -> bool: return f.global_position.distance_to(at) <= GD.SENSOR_RANGE)
		if near:
			var hunting: bool = f.kind == "mother" or (f.kind == "raider" and f.mode != 3) or (not f.kind in ["raider", "trader"] and f.mode == 2)
			out.append([f.global_position, f.kind, hunting])
	return out


## The little map: me in the middle, the way I'm looking is up. Buildings, roads, the bunker, vehicles, friends, and
## the scanner's dots: red hunts you, amber doesn't (yet), blue is the trader. Things too far away to fit sit on the edge.
func _draw_scan() -> void:
	var me: Node3D = game.me
	if me == null:
		return
	var S := SCAN_SIZE
	var mid := Vector2(S, S) * 0.5
	var k := S * 0.5 / GD.SCAN_RANGE          # dots per metre
	var here := Vector2(me.global_position.x, me.global_position.z)
	var f := Vector2(-sin(me.yaw), -cos(me.yaw))
	var r := Vector2(-f.y, f.x)
	var put := func(x: float, z: float) -> Vector2:
		var d := Vector2(x, z) - here
		return mid + Vector2(d.dot(r), -d.dot(f)) * k
	var edge := func(q: Vector2, inset: float) -> Vector2:          # onto the edge, if it's off the map
		var d: Vector2 = q - mid
		var m := maxf(absf(d.x), absf(d.y))
		return q if m <= S * 0.5 - inset else mid + d / m * (S * 0.5 - inset)
	var say := func(at: Vector2, t: String, size: int, c: Color) -> void:
		var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		at.x = clampf(at.x, w * 0.5 + 3.0, S - w * 0.5 - 3.0)
		scan.draw_string_outline(_font, at - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.75))
		scan.draw_string(_font, at - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	scan.draw_rect(Rect2(Vector2.ZERO, Vector2(S, S)), Color(0.05, 0.08, 0.05, 0.78))
	for ring: float in [15.0, 30.0, 45.0]:
		scan.draw_arc(mid, ring * k, 0, TAU, 40, Color(0.5, 0.7, 0.4, 0.13), 1.0)
	var sweep := fmod(_t, 2.4) / 2.4          # the scanner's ring going out
	scan.draw_arc(mid, sweep * S * 0.72, 0, TAU, 48, Color(0.6, 0.95, 0.5, 0.28 * (1.0 - sweep)), 2.0)
	for road: Array in GD.ROADS:
		scan.draw_line(put.call(road[0].x, road[0].y), put.call(road[1].x, road[1].y), Color(0.42, 0.4, 0.3, 0.75), 4.0 * k + 2.0)
	for p: Dictionary in GD.PLACES:
		var c: Vector2 = p["pos"]
		if absf(c.x - here.x) > GD.SCAN_RANGE * 1.9 or absf(c.y - here.y) > GD.SCAN_RANGE * 1.9:
			continue
		var h: Vector2 = (Vector2(p["size"].y, p["size"].x) if int(p["face"]) % 2 == 1 else p["size"]) * 0.5
		var seen: bool = game.st["seen"].has(p["id"])
		var q: Vector2 = put.call(c.x, c.y)
		scan.draw_colored_polygon(PackedVector2Array([put.call(c.x - h.x, c.y - h.y), put.call(c.x + h.x, c.y - h.y), put.call(c.x + h.x, c.y + h.y), put.call(c.x - h.x, c.y + h.y)]),
			Color(0.8, 0.77, 0.6, 0.9) if seen else Color(0.5, 0.48, 0.38, 0.7))
		if Rect2(4, 4, S - 8, S - 8).has_point(q):
			say.call(q + Vector2(0, 5), p["name"] if seen else "?", 12 if seen else 16, Ui.INK if seen else Color(1.0, 0.9, 0.5))
	var b: Vector2 = put.call(0.0, 0.0)
	scan.draw_colored_polygon(PackedVector2Array([put.call(-8.5, -8.0), put.call(8.5, -8.0), put.call(8.5, 8.0), put.call(-8.5, 8.0)]), Color(Ui.ACID, 0.85))
	if Rect2(0, 0, S, S).has_point(b):
		say.call(b + Vector2(0, 5), "BUNKER", 12, Color(0.08, 0.1, 0.04))
	else:
		var e: Vector2 = edge.call(b, 9.0)
		scan.draw_rect(Rect2(e - Vector2(6, 6), Vector2(12, 12)), Ui.ACID)
		say.call(edge.call(b, 26.0) + Vector2(0, 4), "BUNKER", 11, Ui.ACID)
	if game.intel_step() >= 2 or game.st["cave"]:
		scan.draw_arc(edge.call(put.call(Cave.MOUTH.x, Cave.MOUTH.y), 9.0), 6.0, 0, TAU, 16, Ui.RED, 2.5)
	if (game.st["drop"] as Vector3) != Vector3.ZERO:
		scan.draw_circle(edge.call(put.call(game.st["drop"].x, game.st["drop"].z), 8.0), 5.0, Ui.BLUE)
	for t: int in game.traps:
		var tp: Vector3 = game.traps[t]["pos"]
		if game.traps[t]["kind"] == "sensor":
			scan.draw_arc(put.call(tp.x, tp.z), GD.SENSOR_RANGE * k, 0, TAU, 32, Color(0.4, 0.8, 0.9, 0.3), 1.0)
		scan.draw_rect(Rect2(put.call(tp.x, tp.z) - Vector2(1.5, 1.5), Vector2(3, 3)), Color(0.4, 0.8, 0.9, 0.9))
	for id: int in game.st["cars"]:
		var i: Dictionary = game.st["cars"][id]
		if i.get("seen", false):
			var q: Vector2 = put.call(i["pos"].x, i["pos"].z)
			scan.draw_rect(Rect2(q - Vector2(4, 4), Vector2(8, 8)), Color(0.3, 0.6, 0.9) if i["run"] else Color(0.45, 0.45, 0.45))
	for id: int in _pings:
		var q: Vector2 = edge.call(put.call(_pings[id][0].x, _pings[id][0].z), 8.0)
		var c: Color = GD.TEAM_COLORS[Net.players.keys().find(id) % 4].lightened(0.3)
		scan.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -7), q + Vector2(6, 0), q + Vector2(0, 7), q + Vector2(-6, 0)]), c)
	var hunters := 0
	var calm := 0
	var pulse := 0.75 + 0.25 * sin(_t * 7.0)
	for e: Array in scanned():
		var q: Vector2 = put.call(e[0].x, e[0].z)
		if not Rect2(0, 0, S, S).has_point(q):
			continue
		if e[1] == "trader":
			scan.draw_circle(q, 4.5, Ui.BLUE)
			say.call(q + Vector2(0, -7), "trader", 11, Ui.BLUE)
			continue
		hunters += 1 if e[2] else 0
		calm += 0 if e[2] else 1
		var c: Color = Color(1.0, 0.18, 0.12) if e[2] else Ui.AMBER
		var big: float = {"brute": 6.5, "mother": 10.0}.get(e[1], 5.0)
		scan.draw_circle(q, big + 2.0, Color(0, 0, 0, 0.6))
		if e[1] == "raider":
			scan.draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), Color(c, pulse if e[2] else 0.9))
		else:
			scan.draw_circle(q, big, Color(c, pulse if e[2] else 0.9))
	for id: int in game.people_nodes:
		var p: Node3D = game.people_nodes[id]
		if p == me or not game.vit.has(id):
			continue
		var q: Vector2 = edge.call(put.call(p.global_position.x, p.global_position.z), 9.0)
		var c: Color = GD.TEAM_COLORS[Net.players.keys().find(id) % 4].lightened(0.3)
		var pf := Vector2(-sin(p.yaw), -cos(p.yaw))
		var d := Vector2(pf.dot(r), -pf.dot(f))
		scan.draw_colored_polygon(PackedVector2Array([q + d * 9, q + d.rotated(2.5) * 7, q + d.rotated(-2.5) * 7]), Ui.RED if game.vit[id]["dead"] else c)
	if _goal != null:          # where to go: a dotted line and the yellow diamond (on the edge when it's further away)
		var gq: Vector2 = edge.call(put.call(_goal.x, _goal.z), 11.0)
		var n := int(mid.distance_to(gq) / 9.0)
		for j in range(2, n):
			scan.draw_circle(mid.lerp(gq, float(j) / n), 1.6, Color(GO, 0.8))
		_diamond(scan, gq, 6.0 + 1.5 * sin(_t * 5.0))
	scan.draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -9), mid + Vector2(6, 7), mid + Vector2(0, 3), mid + Vector2(-6, 7)]), Color.WHITE)
	var north: Vector2 = edge.call(mid + Vector2(-r.y, f.y) * S, 11.0)          # (north is -z)
	scan.draw_circle(north, 9.0, Color(0, 0, 0, 0.55))
	say.call(north + Vector2(0, 5), "N", 14, Ui.INK)
	scan.draw_rect(Rect2(Vector2.ONE, Vector2(S - 2, S - 2)), Color(Ui.RED, 0.9) if hunters > 0 else Color(0.36, 0.4, 0.26, 0.9), false, 2.0)
	_scan_calm = calm
	# a quiet blip when the first hunter turns up on it (and now and then while they're there)
	_scan_beep -= get_process_delta_time()
	if hunters > 0 and (_scan_near == 0 or _scan_beep <= 0.0) and not get_tree().paused:
		_scan_beep = 2.4
		Sfx.play2d("ping", -16.0, 1.9)
	_scan_near = hunters


## A watch on your wrist: how long until it changes, and the filter on Hard.
func _draw_watch(s: Vector2, v: Dictionary, me: Node3D) -> void:
	if me.inside() and not v["on"]:
		return
	var c := Vector2(388, s.y - 80)
	face.draw_circle(c, 47, Color(0.05, 0.055, 0.04, 0.85))
	var h: float = game.st["hour"]
	var night: bool = game.is_night()
	var left := fposmod(GD.DAWN - h, 24.0) / 10.0 if night else (GD.DUSK - h) / 14.0
	face.draw_arc(c, 42, -PI / 2, -PI / 2 + TAU, 48, Color(0.2, 0.22, 0.16), 5.0)
	face.draw_arc(c, 42, -PI / 2, -PI / 2 + TAU * left, 48, Ui.BLUE if night else Ui.AMBER, 5.0)
	_text(c + Vector2(0, 4), "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0)], 21, Ui.ACID, HORIZONTAL_ALIGNMENT_CENTER)
	if game.counts_filters():
		face.draw_arc(c, 34, -PI / 2, -PI / 2 + TAU * clampf(v["filter"] / GD.FILTER_LIFE, 0.0, 1.0), 40, Ui.RED if v["filter"] < 60.0 else Color(0.5, 0.85, 0.5), 4.0)
		_text(c + Vector2(0, 22), "%d:%02d" % [int(v["filter"]) / 60, int(v["filter"]) % 60], 14, Ui.RED if v["filter"] < 60.0 else Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)
	elif me.light_on or me.cranking:
		_text(c + Vector2(0, 22), "torch %d%%" % int(me.battery / GD.BATTERY * 100.0), 13, Ui.RED if me.battery < 30.0 else Ui.DIM, HORIZONTAL_ALIGNMENT_CENTER)


## Spots your friends have marked, and whatever the motion sensors have picked up.
func _draw_marks(s: Vector2) -> void:
	var cam: Camera3D = game.me.cam
	var dt := get_process_delta_time()
	for id: int in _pings.keys():
		var e: Array = _pings[id]
		e[1] -= dt
		if e[1] <= 0.0 or not Net.players.has(id):
			_pings.erase(id)
			continue
		if not cam.is_position_behind(e[0]):
			var q := cam.unproject_position(e[0])
			if not Rect2(-60, -60, s.x + 120, s.y + 120).has_point(q):
				continue
			var c: Color = GD.TEAM_COLORS[Net.players.keys().find(id) % 4].lightened(0.3)
			c.a = minf(1.0, e[1])
			face.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -3), q + Vector2(-11, -24), q + Vector2(11, -24)]), c)
			_text(q + Vector2(0, -30), "%s  %d m" % [Net.player_name(id), int(cam.global_position.distance_to(e[0]))], 16, c, HORIZONTAL_ALIGNMENT_CENTER)
	var seen := 0
	var near := INF
	for t: int in game.traps:
		if game.traps[t]["kind"] != "sensor":
			continue
		var at: Vector3 = game.traps[t]["pos"]
		for uid: int in game.foes:
			var f: Node3D = game.foes[uid]
			if f.speed_now < 0.35 or f.kind in ["egg", "mother"] or f.global_position.distance_to(at) > GD.SENSOR_RANGE:
				continue
			seen += 1
			near = minf(near, f.global_position.distance_to(at))
			var p: Vector3 = f.global_position + Vector3(0, f.height * 0.5, 0)
			if cam.is_position_behind(p):
				continue
			var q := cam.unproject_position(p)
			if not Rect2(-60, -60, s.x + 120, s.y + 120).has_point(q):
				continue
			var r := 6.0 + 2.5 * sin(_t * 8.0)
			var c := Ui.RED if f.kind == "raider" or f.mode == 2 else Ui.AMBER
			face.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r), q + Vector2(r, 0), q + Vector2(0, r), q + Vector2(-r, 0)]), Color(c, 0.85))
			_text(q + Vector2(0, -12), "%d m" % int(cam.global_position.distance_to(p)), 13, c, HORIZONTAL_ALIGNMENT_CENTER)
	_beep_t -= dt
	if seen > 0 and _beep_t <= 0.0:
		_beep_t = clampf(near / 9.0, 0.35, 2.0)
		Sfx.play2d("ping", -10.0, 1.4)


## Friends' names, through the fog, so you can find each other.
func _draw_people(s: Vector2) -> void:
	var cam: Camera3D = game.me.cam
	for id: int in game.people_nodes:
		var p: Node3D = game.people_nodes[id]
		if p == game.me or not game.vit.has(id):
			continue
		var at: Vector3 = p.global_position + Vector3(0, 2.05 if not game.vit[id]["dead"] else 0.9, 0)
		if cam.is_position_behind(at):
			continue
		var q := cam.unproject_position(at)
		var d := cam.global_position.distance_to(at)
		var dead: bool = game.vit[id]["dead"]
		_text(q, Net.player_name(id) + "  L%d" % game.level_of(id) + (" %d m" % int(d) if d > 12.0 else "") + (" NEEDS A MEDIKIT" if dead else ""), 18, Ui.RED if dead else GD.TEAM_COLORS[Net.players.keys().find(id) % 4].lightened(0.35), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_msgs(s: Vector2) -> void:
	var y := 150.0
	for m: Array in _msgs:
		var c: Color = {"bad": Ui.RED, "warn": Ui.AMBER, "good": Ui.ACID, "big": Ui.INK}.get(m[1], Ui.DIM)
		_text(Vector2(s.x * 0.5, y), m[0], 34 if m[1] in ["bad", "big"] else 26, Color(c, minf(1.0, m[2])), HORIZONTAL_ALIGNMENT_CENTER)
		y += 40.0


func _draw_dead(s: Vector2, v: Dictionary) -> void:
	var by: Dictionary = v.get("by", {})
	var y := s.y * 0.42
	if is_instance_valid(game.me.death):          # the death scene: wide-screen bars, then what did it
		var bar := s.y * 0.1
		face.draw_rect(Rect2(0, 0, s.x, bar), Color.BLACK)
		face.draw_rect(Rect2(0, s.y - bar, s.x, bar), Color.BLACK)
		if game.me.death.t < float(GD.DEATH["card"]):
			return
		_text(Vector2(s.x * 0.5, s.y * 0.2), "KILLED BY", 24, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)
		_text(Vector2(s.x * 0.5, s.y * 0.2 + 62), GD.killers({"kind": by.get("kind", "")}).to_upper(), 64, Ui.RED, HORIZONTAL_ALIGNMENT_CENTER)
		return
	if by.has("kind"):
		y = _draw_killers(s, by)
	_text(Vector2(s.x * 0.5, y), "YOU'RE DOWN", 64, Ui.RED, HORIZONTAL_ALIGNMENT_CENTER)
	var alone: bool = game.vit.size() == 1
	var wait_s: float = GD.CRAWL - float(v.get("down", 0.0))
	var t := "Shout for a friend with a medikit. You can crawl back to the bunker in %d s." % ceili(wait_s) if wait_s > 0.0 else "Press E to crawl back to the bunker (your pack stays here). Or wait for a friend with a medikit."
	if alone:
		t = "Press E to use your medikit" if v["pack"]["medikit"] > 0 else "No medikit..."
	_text(Vector2(s.x * 0.5, y + 46), t, 26, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)


## What killed you: the one that did it and the ones that helped, standing in a row, their names, and what to do
## about them next time. Returns where the rest of the screen goes.
func _draw_killers(s: Vector2, by: Dictionary) -> float:
	var kind := str(by["kind"])
	var y := s.y * 0.12
	var pic := _killers_picture(by)
	if pic != null:
		var h := s.y * 0.34
		y = s.y * 0.07
		face.draw_texture_rect(pic, Rect2(s.x * 0.5 - h * 1.2, y, h * 2.4, h), false)
		y += h
	else:
		y = s.y * 0.3
	_text(Vector2(s.x * 0.5, y + 30), "KILLED BY", 22, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(s.x * 0.5, y + 80), GD.killers({"kind": kind}).to_upper(), 52, Ui.RED, HORIZONTAL_ALIGNMENT_CENTER)
	y += 80
	var all := GD.killers(by)
	if all.contains(" and "):
		y += 34
		_text(Vector2(s.x * 0.5, y), all.substr(all.find(" and ") + 1), 26, Ui.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	y += 32
	_text(Vector2(s.x * 0.5, y), GD.KILLED.get(kind, ""), 20, Ui.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	return y + 86.0


## The picture for that: the real models in a little world of their own (so no fog, and nothing behind them).
func _killers_picture(by: Dictionary) -> Texture2D:
	if not GD.MONSTERS.has(by["kind"]):
		return null
	var kinds: Array = [by["kind"]]
	for k: String in by.get("pack", {}):
		for i in int(by["pack"][k]):
			if kinds.size() < 5 and GD.MONSTERS.has(k):
				kinds.append(k)
	var key := "%s#%d" % [",".join(kinds), int(by.get("n", 0))]
	if key != _lineup_key:
		_lineup_key = key
		if _lineup != null:
			_lineup.queue_free()
		_lineup_models.clear()
		_lineup = SubViewport.new()
		_lineup.size = Vector2i(960, 400)
		_lineup.own_world_3d = true
		_lineup.transparent_bg = true
		_lineup.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_lineup)
		var we := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.55, 0.5, 0.5)
		env.ambient_light_energy = 0.5
		we.environment = env
		_lineup.add_child(we)
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-0.7, 0.6, 0)
		sun.light_energy = 1.5
		_lineup.add_child(sun)
		var rim := OmniLight3D.new()
		rim.position = Vector3(0, 2.2, -3.0)
		rim.light_color = Color(1.0, 0.15, 0.1)
		rim.light_energy = 5.0
		rim.omni_range = 9.0
		_lineup.add_child(rim)
		var tall := 1.0
		for k: String in kinds:
			tall = maxf(tall, float(GD.MONSTERS[k]["height"]))
		var high := maxf(tall * 1.25, ((kinds.size() - 1) * 1.8 + 2.2) / 2.4)      # how much the picture has to show, top to bottom
		var c := Camera3D.new()
		c.fov = 32.0
		c.position = Vector3(0, high * 0.46, high * 0.5 / tan(deg_to_rad(16.0)))
		c.current = true
		_lineup.add_child(c)
		for i in kinds.size():
			var m := Model.build(kinds[i])
			_lineup.add_child(m)
			var side := (1.0 if i % 2 == 1 else -1.0) * ceilf(i / 2.0)      # the one that did it in front, in the middle
			m.position = Vector3(side * 1.8, 0, -0.9 if i > 0 else 0.0)
			m.rotation.y = PI - side * 0.12
			_lineup_models.append(m)
	return _lineup.get_texture()


# ---------------------------------------------------------------- panels
func _open(kind: String, inner: Control) -> void:
	close_panel()
	panel_kind = kind
	var root := CenterContainer.new()
	root.theme = Ui.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pc := PanelContainer.new()
	pc.add_child(inner)
	root.add_child(pc)
	add_child(root)
	panel = root
	_opened = _t
	game.me.busy = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_panel() -> void:
	if panel:
		panel.queue_free()
		panel = null
	panel_kind = ""
	game.me.busy = false
	get_tree().paused = false
	_grab()


## The workbench: traps, gear, and bits for the guns you're carrying.
func open_bench(tab := "Traps") -> void:
	var rows: Array = []
	var tabs: Array = []
	for t: String in ["Traps", "Gear", "Guns", "Vehicles"]:
		var b := Ui.button(t, func() -> void: open_bench(t), 128)
		if t == tab:
			b.add_theme_color_override("font_color", Ui.ACID)
		tabs.append(b)
	rows.append(Ui.row([Ui.label("WORKBENCH   ", 34, Ui.ACID)] + tabs))
	var scrap := Ui.label("", 22, Ui.AMBER)
	rows.append(scrap)
	var buttons: Array = []
	var add := func(what: Array, n: String, cost: int, info: String, done := false) -> void:
		var tail := "(fitted)" if done else ("(locked)" if cost > 999 else "(%d scrap)" % cost)
		var b := Ui.button("%s   %s" % [n, tail], func() -> void: game.do(what[0], what[1]), 360)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 20)
		buttons.append([b, 99999 if done else cost])
		rows.append(Ui.row([b, Ui.label(info, 17, Ui.DIM, 500)], 18))
	if tab == "Traps":
		for k: String in GD.TRAP_ORDER:
			var locked: bool = int(GD.TRAPS[k].get("needs", 0)) > game.intel_step()
			add.call(["make", k], GD.TRAPS[k]["name"], 9999 if locked else GD.TRAPS[k]["cost"], GD.TRAPS[k]["info"] if not locked else "You don't know enough yet. Get more intel.")
		rows.append(Ui.label("Hold one with keys 3 to 9 or 0, then click to put it down or throw it. Inside or outside.", 17, Ui.DIM, 880))
	elif tab == "Gear":
		var lv: int = game.st["vision"]
		if lv < GD.VISION.size() - 1:
			add.call(["make", "vision"], "Scopes " + str(GD.VISION[lv + 1]["name"]).to_lower(), GD.VISION[lv + 1]["cost"], GD.VISION[lv + 1]["info"])
		add.call(["make", "flamer"], "Flamethrower", GD.FLAMER_COST if game.intel_step() >= 1 else 9999, "Burns everything close by, and they run from it. Great for eggs." if game.intel_step() >= 1 else "You don't know enough yet. Get more intel.", game.st["flamer"])
		add.call(["make", "plasma"], "Plasma Rifle", GD.PLASMA_COST if game.intel_step() >= 2 else 9999, "Station 9's cutting tool with the safety off. What it hits melts away to nothing." if game.intel_step() >= 2 else "You don't know enough yet. Get more intel.", game.st["plasma"])
		add.call(["make", "flare"], "2 Flares", 1, "Press N to throw one. Bright red light for 45 seconds.")
		add.call(["make", "mask"], "Gas mask", GD.MASK_COST, "For a friend who hasn't got one. It goes on the hook by the door.")
		if game.counts_filters():
			add.call(["make", "filter"], "Filter", 2, "Five more minutes of clean air. They change by themselves.")
	elif tab == "Vehicles":
		var none := true
		for c: int in game.st["cars"]:
			var i: Dictionary = game.st["cars"][c]
			if not game.car_home(c):
				continue
			none = false
			rows.append(Ui.label("%s   (%d%% health, %d%% fuel)" % [V.ALL[i["kind"]]["name"], int(i["hp"] / float(V.stat(i["kind"], i["ups"])["hp"]) * 100.0), int(i["fuel"])], 24, Ui.INK))
			for u: String in V.ALL[i["kind"]]["fits"]:
				add.call(["carup", [c, u]], V.UPGRADES[u]["name"], V.UPGRADES[u]["cost"], V.UPGRADES[u]["info"], u in i["ups"])
		rows.append(Ui.label("Park a vehicle by the bunker to work on it. There's an old car by the Garage, a quad bike at the Farmhouse, and better things further out." if none else "Fix them outside: hold E next to them. At home it can use the scrap on this bench.", 17, Ui.DIM, 880))
	else:
		var any := false
		for g: String in game.me.guns:
			if g == "":
				continue
			any = true
			rows.append(Ui.label(GD.GUNS[g]["name"], 24, Ui.INK))
			var fitted: Array = game.st["mods"].get(g, [])
			for m: String in GD.MOD_ORDER:
				if g in GD.MODS[m]["fits"]:
					add.call(["mod", [g, m]], GD.MODS[m]["name"], GD.MODS[m]["cost"], GD.MODS[m]["info"], m in fitted)
		rows.append(Ui.label("Pick up the gun you want to work on first." if not any else "Once it's fitted, everybody's copy of that gun has it.", 17, Ui.DIM, 880))
	rows.append(Ui.button("Close (E)", close_panel, 180))
	var box := Ui.column(rows, 9)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(900, minf(700, 120 + rows.size() * 57))
	sc.add_child(box)
	_open("bench", sc)
	var state := func() -> String: return "%d %s %s" % [game.st["vision"], str(game.st["mods"]) + str(game.st["cars"].values().map(func(i: Dictionary) -> int: return (i["ups"] as Array).size())), str(game.st["flamer"])]
	var seen := [state.call()]
	_every(0.15, func() -> void:
		scrap.text = "You have %d scrap" % game.st["scrap"]
		for b: Array in buttons:
			(b[0] as Button).disabled = game.st["scrap"] < b[1]
		if state.call() != seen[0]:
			seen[0] = state.call()
			open_bench.call_deferred(tab))


## Keep an open panel up to date.
func _every(sec: float, f: Callable) -> void:
	f.call()
	var tm := Timer.new()
	tm.wait_time = sec
	tm.autostart = true
	tm.timeout.connect(f)
	panel.add_child(tm)


## Buying and selling, through the window if you're careful.
func open_trade(uid: int) -> void:
	var money := Ui.label("", 24, Ui.AMBER)
	var buttons: Array = []
	var cols: Array = []
	for side in 2:
		var items: Array = [Ui.label("THEY SELL" if side == 0 else "THEY BUY", 22, Ui.DIM)]
		var list: Array = GD.BUY if side == 0 else GD.SELL
		for i in list.size():
			var e: Array = list[i]
			if e[0] == "filter" and not game.counts_filters():
				continue
			var b := Ui.button("%s  for %d" % [game.list_items({e[0]: e[1]}), e[2]], func() -> void: game.do("buy" if side == 0 else "sell", i), 330)
			b.add_theme_font_size_override("font_size", 20)
			buttons.append([b, side, e])
			items.append(b)
		cols.append(Ui.column(items, 8))
	_open("trade", Ui.column([Ui.label("TRADER", 34, Ui.ACID), money, Ui.row(cols, 34), Ui.label("Army rounds are money. Raiders carry them, there are some in lockers, and every monster you kill pays a bounty.", 17, Ui.DIM, 690), Ui.button("Close (E)", close_panel, 180)], 12))
	_every(0.15, func() -> void:
		var pk: Dictionary = game.my()["pack"]
		money.text = "You have %d army rounds" % pk["mil"]
		for b: Array in buttons:
			(b[0] as Button).disabled = pk["mil"] < b[2][2] if b[1] == 0 else pk[b[2][0]] < b[2][1]
		if not game.foes.has(uid) or game.foes[uid].mode != 1:
			close_panel.call_deferred())


## Quick radio calls to the others.
func open_say() -> void:
	var rows: Array = [Ui.label("RADIO", 30, Ui.ACID)]
	for i in SAYINGS.size():
		rows.append(Ui.button("%d   %s" % [i + 1, SAYINGS[i]], func() -> void:
			game.do("say", i)
			close_panel(), 380))
	rows.append(Ui.label("Press the number. Middle click (or Y) marks a spot for everybody.", 17, Ui.DIM, 380))
	_open("say", Ui.column(rows, 6))


func say(id: int, i: int) -> void:
	message("%s: \"%s\"" % [Net.player_name(id), SAYINGS[i]], "warn")
	Sfx.radio(id, SAYINGS[i], 0.7)


func ping(id: int, at: Vector3) -> void:
	_pings[id] = [at, 12.0]
	Sfx.play2d("ping")


## Everything you've found out so far.
func open_intel() -> void:
	var goal: int = game.intel_goal(3)
	var have: int = mini(9, int(game.st["intel"]) * 9 / maxi(1, goal))
	var step: int = game.intel_step()
	var items: Array = []
	for i in range(have - 1, -1, -1):            # the newest first
		var h := Ui.label(Story.PAPERS[i][0], 21, Ui.AMBER)
		items.append(Ui.column([h, Ui.label(Story.PAPERS[i][1], 20, Ui.INK if i == have - 1 else Ui.DIM, 800)], 3))
	if items.is_empty():
		items.append(Ui.label("Nothing yet. You get intel by living through the night, from raiders, and from what's left of the monsters you kill in the dark.", 20, Ui.DIM, 800))
	items.append(Ui.column([Ui.label("The notice on the bunker wall", 21, Ui.AMBER), Ui.label(" ".join(Story.NOTICE), 20, Ui.DIM, 800)], 3))
	var list := Ui.column(items, 16)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(840, 330)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(list)
	var know: Array = []
	for i in 3:
		var on := step > i
		know.append(Ui.label(("%s  %s" % [GD.INTEL_SAYS[i][0], GD.INTEL_SAYS[i][1]]) if on else "?  Needs %d intel" % game.intel_goal(i + 1), 18, Ui.ACID if on else Ui.DIM, 830))
	_open("intel", Ui.column([Ui.label("WHAT HAPPENED HERE?", 34, Ui.ACID), Ui.label("%d of %d pieces of intel" % [game.st["intel"], goal], 20), sc, Ui.column(know, 6),
		Ui.button("Close (E)", close_panel, 180)], 14))


## The last picture: who made it, and the numbers.
func the_end(stats: Dictionary, names: PackedStringArray, last: String) -> void:
	var rows: Array = [Ui.label("THE FOG HAS LIFTED", 58, Ui.ACID), Ui.label(last, 24, Ui.INK, 700), Ui.label("SURVIVORS:  " + ", ".join(names), 28, Ui.AMBER, 700),
		Ui.label("Won on day %d, after %d nights\n%d monsters killed\n%d raiders killed\n%s brought back from the dead" % [stats["day"], stats["nights"], stats["kills"], stats["raiders"], "Nobody" if stats["revives"] == 0 else ("1 person" if stats["revives"] == 1 else "%d people" % stats["revives"])], 22)]
	if game.host:
		rows.append(Ui.button("Keep going: rebuild the valley", func() -> void: game.go_on(), 420))
		rows.append(Ui.label("Same bunker, same guns and levels. No fog. Explore, and build it back up.", 18, Ui.ACID, 700))
		rows.append(Ui.button("Play again from day 1", func() -> void:
			Net.restart({"difficulty": Net.cfg["difficulty"], "seed": randi() % 100000, "load": false}), 420))
	else:
		rows.append(Ui.label("%s can keep the game going: explore and rebuild the valley" % Net.player_name(1), 20, Ui.ACID, 700))
	rows.append(Ui.button("Main menu", func() -> void: Net.leave(), 420))
	_open("over", Ui.column(rows, 18))


## The second ending: everything has been rebuilt. The game goes on behind this page.
func rebuilt(stats: Dictionary, last: String) -> void:
	_open("rebuilt", Ui.column([Ui.label("THE VALLEY LIVES AGAIN", 58, Ui.ACID), Ui.label(last, 24, Ui.INK, 700),
		Ui.label("Rebuilt in %d day%s after the fog lifted, on day %d\n%d places lived in or open again, power on, and green in the trees" % [stats["days"], "" if int(stats["days"]) == 1 else "s", stats["day"],
			GD.projects().filter(func(p: Dictionary) -> bool: return p.has("place")).size()], 24, Ui.AMBER, 700),
		Ui.button("Stay a while", close_panel, 420),
		Ui.button("Main menu", func() -> void: Net.leave(), 420)], 18))


func open_pause() -> void:
	var alone: bool = not Net.is_online()
	_open("pause", Ui.column([
		Ui.label("PAUSED" if alone else "MENU (the game goes on)", 34, Ui.ACID),
		Ui.button("Back to the game", close_panel, 420),
		Ui.button("What the buttons do", open_keys, 420),
		Ui.settings_rows(),
		Ui.label("The game saves itself every morning." + ("   Join code for friends: %s" % Net.join_code if Net.is_host() and Net.join_code != "" else ""), 18, Ui.ACID if Net.is_host() and Net.join_code != "" else Ui.DIM),
		Ui.button("Leave the game", func() -> void:
			get_tree().paused = false
			Net.leave(), 420)], 16))
	if alone:
		get_tree().paused = true


## Every button, from the Esc menu; the tick keeps the short list at the side of the screen while you play.
func open_keys() -> void:
	var alone: bool = not Net.is_online()
	var foot := keys(false, true)
	var cols: Array = []
	for part: Array in [["ON FOOT", foot.slice(0, 12)], ["", foot.slice(12)], ["IN A VEHICLE", keys(true, true)]]:
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 18)
		g.add_theme_constant_override("v_separation", 2)
		for e: Array in part[1]:
			g.add_child(Ui.label(e[0], 19, Ui.ACID))
			g.add_child(Ui.label(e[1], 19))
		cols.append(Ui.column([Ui.label(part[0], 22, Ui.AMBER), g], 8))
	_open("keys", Ui.column([Ui.label("WHAT THE BUTTONS DO", 34, Ui.ACID), Ui.row(cols, 44), Ui.keys_tick(), Ui.button("Back", open_pause, 420)], 16))
	if alone:
		get_tree().paused = true


func game_over(nights: int) -> void:
	var rows: Array = [Ui.label("THE FOG WINS", 58, Ui.RED),
		Ui.label("You survived %d night%s.  Best: %d" % [nights, "" if nights == 1 else "s", int(Profile.data["best_nights"])], 26)]
	var fell: PackedStringArray = []                 # who got whom
	for id: int in game.vit:
		var by: Dictionary = game.vit[id].get("by", {})
		if game.vit[id]["dead"] and by.has("kind"):
			fell.append("%s: killed by %s" % [Net.player_name(id), GD.killers(by)])
	if not fell.is_empty():
		rows.append(Ui.label("\n".join(fell), 22, Ui.AMBER, 700))
	if game.host:
		if Profile.has_save():
			rows.append(Ui.button("Try again from this morning", func() -> void:
				var c: Dictionary = Net.cfg.duplicate()
				c["load"] = true
				Net.restart(c), 420))
		rows.append(Ui.button("Start a new game", func() -> void:
			Profile.clear_save()
			Net.restart({"difficulty": Net.cfg["difficulty"], "seed": randi() % 100000, "load": false}), 420))
	else:
		rows.append(Ui.label("Waiting for the host...", 22, Ui.DIM))
	rows.append(Ui.button("Main menu", func() -> void: Net.leave(), 420))
	_open("over", Ui.column(rows, 18))
