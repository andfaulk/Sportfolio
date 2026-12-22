class_name UiKit
extends RefCounted
## Theme and small widget helpers. UI is built in code so it stays easy to
## change while the design is in flux. Swap in final UI art via the theme
## textures listed in assets/ASSET_LIST.md.

const BG := Color("#151d28")
const PANEL := Color("#1e2a38")
const PANEL_LIGHT := Color("#2a3a4d")
const ACCENT := Color("#f1c40f")
const GOOD := Color("#2ecc71")
const BAD := Color("#e74c3c")
const TEXT_DIM := Color(1, 1, 1, 0.6)


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 15
	var panel := _box(PANEL, 6)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)
	t.set_stylebox("normal", "Button", _box(PANEL_LIGHT, 4, Color("#3d5470")))
	t.set_stylebox("hover", "Button", _box(Color("#35506e"), 4, ACCENT))
	t.set_stylebox("pressed", "Button", _box(Color("#1b2836"), 4, ACCENT))
	t.set_stylebox("disabled", "Button", _box(Color("#222c38"), 4, Color("#2c3846")))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	t.set_stylebox("background", "ProgressBar", _box(Color("#0f1620"), 3))
	t.set_stylebox("fill", "ProgressBar", _box(GOOD, 3))
	t.set_font_size("font_size", "ProgressBar", 11)
	return t


static func _box(color: Color, radius: int, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(1)
	return s


static func label(text: String = "", size: int = 0, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	if color != Color.WHITE:
		l.add_theme_color_override("font_color", color)
	# Only long text wraps. A wrapping label inside an HBox has no width to
	# wrap to and collapses to one character per line.
	if text.length() > 48:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 200
	return l


## Screen-space layer for floating feedback text; set by main.gd.
static var fx_layer: Control = null


## A juiced button. The callback may return:
##   false      -> action refused: shake + "deny" sound
##   a String   -> success, float that text up from the button (e.g. "-$120")
##   anything else (or nothing) -> success: pop + sound
## Clicking a disabled button also shakes, so no click is ever silent.
static func button(text: String, cb: Callable, sfx: String = "click") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func():
		var r: Variant = cb.call()
		if r is bool and r == false:
			deny(b)
			return
		Sfx.play(sfx)
		Juice.pop(b, 0.08)
		if r is String and r != "":
			Juice.float_text(fx_layer, b.global_position + Vector2(b.size.x * 0.5, 0), r, ACCENT))
	b.gui_input.connect(func(ev: InputEvent):
		if b.disabled and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			deny(b))
	b.mouse_entered.connect(func():
		if not b.disabled:
			Sfx.play("hover", 0.1)
			Juice.pop(b, 0.03))
	return b


static func deny(c: Control) -> void:
	Sfx.play("deny")
	Juice.shake(c)


static func bar(color: Color = GOOD, height: int = 14) -> ProgressBar:
	var p := ProgressBar.new()
	p.custom_minimum_size = Vector2(0, height)
	p.max_value = 1.0
	p.step = 0.0
	p.show_percentage = false
	var fill := _box(color, 3)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	p.add_theme_stylebox_override("fill", fill)
	return p


static func section(title: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var l := label(title.to_upper(), 12, ACCENT)
	v.add_child(l)
	return v


static func hsep() -> HSeparator:
	var s := HSeparator.new()
	s.add_theme_constant_override("separation", 10)
	return s
