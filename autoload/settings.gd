extends Node
## Controls, options and command-line flags (for testing).
## Flags go after "--" on the command line, e.g.  godot --path . -- --solo --hour=21

const SAVE_PATH := "user://settings.cfg"

var mouse_sensitivity := 0.0025
var invert_y := false
var master_volume := 0.85
var music_volume := 0.5
var quality := 2          # 0 low, 1 high, 2 ultra
var fov := 78.0
var show_help := true     # H hides the keys box
var show_scanner := true  # the little map with the scanner, top right
var difficulty := "normal"
var gore := true          # blood and guts (off: nothing red, people just fall over)
var args := {}

## Every action, its keys and buttons. Mouse buttons: 1 left, 2 right, 3 middle.
const BINDINGS := {
	"forward": {"keys": [KEY_W, KEY_UP]},
	"back": {"keys": [KEY_S, KEY_DOWN]},
	"left": {"keys": [KEY_A, KEY_LEFT]},
	"right": {"keys": [KEY_D, KEY_RIGHT]},
	"jump": {"keys": [KEY_SPACE], "joy": [JOY_BUTTON_A]},
	"sprint": {"keys": [KEY_SHIFT], "joy": [JOY_BUTTON_LEFT_STICK]},
	"crouch": {"keys": [KEY_C, KEY_CTRL], "joy": [JOY_BUTTON_RIGHT_STICK]},
	"fire": {"mouse": [MOUSE_BUTTON_LEFT]},
	"aim": {"mouse": [MOUSE_BUTTON_RIGHT]},
	"use": {"keys": [KEY_E], "joy": [JOY_BUTTON_X]},
	"reload": {"keys": [KEY_R], "joy": [JOY_BUTTON_B]},
	"mask": {"keys": [KEY_G], "joy": [JOY_BUTTON_DPAD_UP]},
	"light": {"keys": [KEY_F], "joy": [JOY_BUTTON_DPAD_DOWN]},
	"vision": {"keys": [KEY_V], "joy": [JOY_BUTTON_DPAD_RIGHT]},
	"eat": {"keys": [KEY_Q], "joy": [JOY_BUTTON_DPAD_LEFT]},
	"heal": {"keys": [KEY_T]},
	"slot1": {"keys": [KEY_1]},
	"slot2": {"keys": [KEY_2]},
	"slot3": {"keys": [KEY_3]},
	"slot4": {"keys": [KEY_4]},
	"slot5": {"keys": [KEY_5]},
	"slot6": {"keys": [KEY_6]},
	"slot7": {"keys": [KEY_7]},
	"slot8": {"keys": [KEY_8]},
	"slot9": {"keys": [KEY_9]},
	"slot10": {"keys": [KEY_0]},
	"knife": {"keys": [KEY_X]},
	"wipe": {"keys": [KEY_Z]},
	"flare": {"keys": [KEY_N]},
	"ammo": {"keys": [KEY_B]},
	"ping": {"keys": [KEY_Y], "mouse": [MOUSE_BUTTON_MIDDLE]},
	"radio": {"keys": [KEY_TAB]},
	"map": {"keys": [KEY_M]},
	"next": {"mouse": [MOUSE_BUTTON_WHEEL_DOWN], "joy": [JOY_BUTTON_RIGHT_SHOULDER]},
	"prev": {"mouse": [MOUSE_BUTTON_WHEEL_UP], "joy": [JOY_BUTTON_LEFT_SHOULDER]},
	"help": {"keys": [KEY_H]},
	"menu": {"keys": [KEY_ESCAPE], "joy": [JOY_BUTTON_START]},
}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var s := a.substr(2)
			var eq := s.find("=")
			args[s.substr(0, eq) if eq >= 0 else s] = s.substr(eq + 1) if eq >= 0 else "1"
	if has_arg("shots"):               # test windows never take the keyboard or the mouse
		get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	_setup_inputs()
	if not "apple" in RenderingServer.get_video_adapter_name().to_lower():
		quality = 1
	_load()
	if has_arg("quality"):
		quality = clampi(int(arg("quality")), 0, 2)
	apply_audio()
	apply_picture()
	get_tree().root.size_changed.connect(apply_picture)
	if has_arg("exit-after"):
		get_tree().create_timer(float(arg("exit-after")), true, false, true).timeout.connect(quit_game)


func has_arg(n: String) -> bool:
	return args.has(n)


func arg(n: String, fallback := "") -> String:
	return str(args.get(n, fallback))


## Quit cleanly: sounds stopped first (sounds still playing at quit show up as leak warnings).
func quit_game() -> void:
	Sfx.stop_all()
	await get_tree().create_timer(0.12, true, false, true).timeout
	get_tree().quit()


func _setup_inputs() -> void:
	for action: String in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		var b: Dictionary = BINDINGS[action]
		for k: int in b.get("keys", []):
			var e := InputEventKey.new()
			e.physical_keycode = k as Key
			InputMap.action_add_event(action, e)
		for m: int in b.get("mouse", []):
			var e := InputEventMouseButton.new()
			e.button_index = m as MouseButton
			InputMap.action_add_event(action, e)
		for j: int in b.get("joy", []):
			var e := InputEventJoypadButton.new()
			e.button_index = j as JoyButton
			InputMap.action_add_event(action, e)
	for ax: Array in [["forward", JOY_AXIS_LEFT_Y, -1.0], ["back", JOY_AXIS_LEFT_Y, 1.0], ["left", JOY_AXIS_LEFT_X, -1.0],
			["right", JOY_AXIS_LEFT_X, 1.0], ["fire", JOY_AXIS_TRIGGER_RIGHT, 1.0], ["aim", JOY_AXIS_TRIGGER_LEFT, 1.0]]:
		var e := InputEventJoypadMotion.new()
		e.axis = ax[1]
		e.axis_value = ax[2]
		InputMap.action_add_event(ax[0], e)


func _load() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE_PATH) != OK:
		return
	mouse_sensitivity = clampf(float(c.get_value("controls", "mouse_sensitivity", mouse_sensitivity)), 0.0003, 0.01)
	invert_y = bool(c.get_value("controls", "invert_y", invert_y))
	show_help = bool(c.get_value("controls", "show_help", show_help))
	show_scanner = bool(c.get_value("controls", "show_scanner", show_scanner))
	master_volume = clampf(float(c.get_value("audio", "master", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(c.get_value("audio", "music", music_volume)), 0.0, 1.0)
	quality = clampi(int(c.get_value("video", "quality", quality)), 0, 2)
	fov = clampf(float(c.get_value("video", "fov", fov)), 60.0, 100.0)
	difficulty = str(c.get_value("game", "difficulty", difficulty))
	gore = bool(c.get_value("game", "gore", gore))
	if not difficulty in ["easy", "normal", "hard"]:
		difficulty = "normal"


func save() -> void:
	if has_arg("profile"):
		return                       # test runs never change the real settings
	var c := ConfigFile.new()
	c.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	c.set_value("controls", "invert_y", invert_y)
	c.set_value("controls", "show_help", show_help)
	c.set_value("controls", "show_scanner", show_scanner)
	c.set_value("audio", "master", master_volume)
	c.set_value("audio", "music", music_volume)
	c.set_value("video", "quality", quality)
	c.set_value("video", "fov", fov)
	c.set_value("game", "difficulty", difficulty)
	c.set_value("game", "gore", gore)
	c.save(SAVE_PATH)


## Fog, shadows and sharpness to match the picture quality. Big screens (Retina, 4K) are drawn smaller and scaled up.
func apply_picture() -> void:
	var fine := [64, 72, 96][quality] as int
	RenderingServer.environment_set_volumetric_fog_volume_size(fine, fine)
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][quality], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][quality])
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW][quality])
	var vp := get_tree().root
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X][quality]
	var tall: float = [720.0, 900.0, 1080.0][quality]
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_scale = clampf(tall / maxf(float(vp.size.y), 1.0), 0.4, 1.0)


func apply_audio() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	var sfx := get_node_or_null("/root/Sfx")
	if sfx and sfx.is_node_ready():
		sfx.set_music_volume(music_volume)
