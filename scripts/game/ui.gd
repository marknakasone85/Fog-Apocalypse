extends RefCounted
## The look of the menus: one theme, and helpers to make buttons, sliders and panels.

const INK := Color(0.93, 0.92, 0.84)
const DIM := Color(0.66, 0.67, 0.58)
const ACID := Color(0.82, 0.9, 0.38)
const RED := Color(0.96, 0.34, 0.24)
const AMBER := Color(1.0, 0.72, 0.25)
const BLUE := Color(0.45, 0.75, 0.95)
const BACK := Color(0.055, 0.065, 0.05, 0.88)

static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 22
	for s: Array in [["normal", Color(0.13, 0.15, 0.11, 0.95), Color(0.36, 0.4, 0.26)], ["hover", Color(0.24, 0.28, 0.16, 0.98), ACID], ["pressed", Color(0.36, 0.42, 0.2), ACID],
			["focus", Color(0, 0, 0, 0), ACID], ["disabled", Color(0.09, 0.1, 0.08, 0.8), Color(0.2, 0.21, 0.17)]]:
		var b := StyleBoxFlat.new()
		b.bg_color = s[1]
		b.border_color = s[2]
		b.set_border_width_all(2)
		b.set_corner_radius_all(5)
		b.content_margin_left = 18
		b.content_margin_right = 18
		b.content_margin_top = 10
		b.content_margin_bottom = 10
		t.set_stylebox(s[0], "Button", b)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.46, 0.4))
	t.set_color("font_color", "Label", INK)
	var p := StyleBoxFlat.new()
	p.bg_color = BACK
	p.border_color = Color(0.36, 0.4, 0.26)
	p.set_border_width_all(2)
	p.set_corner_radius_all(8)
	p.set_content_margin_all(26)
	t.set_stylebox("panel", "PanelContainer", p)
	var le := p.duplicate() as StyleBoxFlat
	le.set_content_margin_all(10)
	le.bg_color = Color(0.03, 0.035, 0.03, 0.95)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_color("font_color", "LineEdit", INK)
	_theme = t
	return t


static func label(text: String, size := 22, c := INK, wrap := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	if wrap > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap
	return l


static func button(text: String, f: Callable, wide := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.x = wide
	b.pressed.connect(func() -> void:
		Sfx.play2d("ui_click")
		f.call())
	return b


static func row(items: Array, gap := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	for i: Control in items:
		h.add_child(i)
	return h


static func column(items: Array, gap := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	for i: Control in items:
		v.add_child(i)
	return v


static func slider(text: String, lo: float, hi: float, value: float, f: Callable) -> HBoxContainer:
	var l := label(text, 20)
	l.custom_minimum_size.x = 210
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = (hi - lo) / 100.0
	s.value = value
	s.custom_minimum_size = Vector2(300, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(f)
	return row([l, s])


## The tick that keeps the list of buttons at the side of the screen while you play (H does the same).
static func keys_tick(short := false) -> CheckBox:
	var b := CheckBox.new()
	b.text = "Show the buttons (H)" if short else "Keep the buttons on the screen while you play (H)"
	b.button_pressed = Settings.show_help
	b.toggled.connect(func(on: bool) -> void:
		Settings.show_help = on
		Settings.save())
	return b


## The tick for the little map with the scanner (top right of the screen).
static func scanner_tick() -> CheckBox:
	var b := CheckBox.new()
	b.text = "Show the map and scanner"
	b.button_pressed = Settings.show_scanner
	b.toggled.connect(func(on: bool) -> void:
		Settings.show_scanner = on
		Settings.save())
	return b


## Sound, mouse and picture: the same panel in the menu and the pause screen.
static func settings_rows() -> VBoxContainer:
	var q := OptionButton.new()
	for n: String in ["Low (fast)", "High", "Ultra"]:
		q.add_item(n)
	q.selected = Settings.quality
	q.item_selected.connect(func(i: int) -> void:
		Settings.quality = i
		Settings.apply_picture()
		Settings.save())
	var inv := CheckBox.new()
	inv.text = "Flip the mouse up and down"
	inv.button_pressed = Settings.invert_y
	inv.toggled.connect(func(on: bool) -> void:
		Settings.invert_y = on
		Settings.save())
	var gore := CheckBox.new()
	gore.text = "Blood and guts"
	gore.button_pressed = Settings.gore
	gore.toggled.connect(func(on: bool) -> void:
		Settings.gore = on
		Settings.save()
		gore.get_tree().set_group("gore", "visible", on))
	var ql := label("Picture quality", 20)
	ql.custom_minimum_size.x = 210
	return column([
		slider("Mouse speed", 0.0005, 0.007, Settings.mouse_sensitivity, func(v: float) -> void:
			Settings.mouse_sensitivity = v
			Settings.save()),
		slider("Sound", 0.0, 1.0, Settings.master_volume, func(v: float) -> void:
			Settings.master_volume = v
			Settings.apply_audio()
			Settings.save()),
		slider("Music", 0.0, 1.0, Settings.music_volume, func(v: float) -> void:
			Settings.music_volume = v
			Settings.apply_audio()
			Settings.save()),
		slider("Field of view", 60.0, 100.0, Settings.fov, func(v: float) -> void:
			Settings.fov = v
			Settings.save()),
		row([ql, q]), label("(some of the picture changes start with the next game)", 16, DIM), row([keys_tick(true), scanner_tick()]), inv, gore])
