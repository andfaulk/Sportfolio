class_name LabHub
extends Control
## The lab: home screen. The robot stands on its charging pad and thinks out
## loud about what it doesn't know yet. Activity cards along the bottom open
## the minigames; each appears (with a NEW badge) when it unlocks. Once you
## own processor cores, each card gets a core switch. The lab dog shows up
## later and can be petted.

signal activity_chosen(id: String)
signal dog_petted

const ACTIVITIES := [
	{"id": "walking", "title": "Gait Trainer", "track": "walking", "feature": "", "hint": "Learn to walk"},
	{"id": "vision", "title": "Vision Lab", "track": "vision", "feature": "vision", "hint": "Learn to see"},
	{"id": "batting", "title": "Batting Cage", "track": "baseball", "feature": "batting", "hint": "Learn to hit"},
	{"id": "golf", "title": "Putting Green", "track": "golf", "feature": "sport", "hint": "Click to drill"},
	{"id": "curling", "title": "Curling Sheet", "track": "curling", "feature": "sport", "hint": "Click to drill"},
]
const CARD_W := 190.0
const DOG_SPOT := Vector2(0.09, 0.74)    # share of the hub's size
const ROBOT_SPOT := Vector2(0.5, 0.56)

var _cards := {}          # id -> {root, btn, level, bar, core, badge}
var _row: HBoxContainer
var _seen := {}           # cards that have been clicked (hides the NEW badge)
var _t := 0.0
var _hop := 0.0
var _robot_happy := 0.0
var _say := ""
var _say_t := 0.0
var _dog_pet_t := 0.0
var _dog_wag := 0.0
var _hearts: Array = []
var _first_refresh := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 14)
	_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_row.offset_bottom = -44
	add_child(_row)
	for a in ACTIVITIES:
		_make_card(a)
	refresh()


func _make_card(a: Dictionary) -> void:
	var root := PanelContainer.new()
	root.custom_minimum_size = Vector2(CARD_W, 0)
	root.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	root.add_child(v)
	var btn := UiKit.button(a.title, _choose.bind(a.id), "open")
	btn.custom_minimum_size = Vector2(0, 46)
	btn.add_theme_font_size_override("font_size", 18)
	v.add_child(btn)
	var level := UiKit.label("", 13, UiKit.TEXT_DIM)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(level)
	var bar := UiKit.bar(Color("#4dd0e1"), 6)
	v.add_child(bar)
	var core := UiKit.button("", _toggle_core.bind(a.track), "")
	core.toggle_mode = true
	core.add_theme_font_size_override("font_size", 13)
	core.tooltip_text = "A processor core trains this on its own, even while you're away."
	v.add_child(core)
	var badge := UiKit.label("NEW", 13, Color("#1b2833"))
	var bs := StyleBoxFlat.new()
	bs.bg_color = UiKit.ACCENT
	bs.set_corner_radius_all(4)
	bs.content_margin_left = 6
	bs.content_margin_right = 6
	badge.add_theme_stylebox_override("normal", bs)
	badge.position = Vector2(CARD_W - 64, -12)
	badge.pivot_offset = Vector2(20, 10)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	btn.add_child(badge)   # a Button doesn't lay out children: it sits on the corner
	_row.add_child(root)
	_cards[a.id] = {"root": root, "btn": btn, "level": level, "bar": bar, "core": core, "badge": badge, "def": a}


func _available(a: Dictionary) -> bool:
	var st := Game.state
	if a.feature == "sport":
		return st.sports.has(a.track) and st.sports[a.track].unlocked
	return a.feature == "" or st.has(a.feature)


func _choose(id: String) -> Variant:
	_seen[id] = true
	activity_chosen.emit(id)
	return null


func _toggle_core(track: String) -> Variant:
	var r := Game.state.toggle_core(track)
	if r == "busy":
		Game.state.notify.emit("All cores are busy. Switch one off first, or buy another core.", "info")
		refresh()
		return false
	refresh()
	return "Core on!" if r == "on" else "Core off"


## Called by main at 10 Hz: reveals new cards and updates levels.
func refresh() -> void:
	var st := Game.state
	for id in _cards:
		var c: Dictionary = _cards[id]
		var a: Dictionary = c.def
		var show := _available(a)
		if show and not c.root.visible:
			c.root.visible = true
			if not _first_refresh:
				Juice.appear(c.root, 0.6)
				Sfx.play("unlock")
				c.badge.visible = true
		elif not show:
			c.root.visible = false
		if not show:
			continue
		c.badge.visible = c.badge.visible and not _seen.has(id)
		var track: String = a.track
		c.level.text = "%s  ·  %s Lv %d" % [a.hint, st.track_name(track), st.skill(track)]
		c.bar.value = st.skill_progress(track)
		var cores := st.slots_owned() > 0
		c.core.visible = cores
		if cores:
			var on := st.slot_assign.has(track)
			c.core.button_pressed = on
			c.core.text = ("Core ON  +%s bits/s" % Num.fmt(st.reps_rate(track))) if on else "Core off"
	_first_refresh = false


## The robot's current thought, from the milestone you're working on.
func thought() -> String:
	var m := Game.state.next_milestone()
	if m.is_empty():
		return "I know some things about sports now."
	return String(m.get("thought", "..."))


func robot_global() -> Vector2:
	return get_global_transform() * _robot_feet() + Vector2(0, -120)


func _robot_feet() -> Vector2:
	return size * ROBOT_SPOT


func _dog_pos() -> Vector2:
	return size * DOG_SPOT


func _robot_rect() -> Rect2:
	var f := _robot_feet()
	return Rect2(f + Vector2(-70, -140), Vector2(140, 150))


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var p: Vector2 = event.position
	if Game.state.has("dog") and p.distance_to(_dog_pos() + Vector2(0, -16)) < 40.0:
		_pet_dog()
		accept_event()
	elif _robot_rect().has_point(p):
		_hop = 1.0
		_robot_happy = 0.8
		Sfx.play("robot_beep", 0.2)
		_say = ["Beep.", "I am learning.", "Hello, human.", "Boop?", "That tickles. I think."][randi() % 5]
		_say_t = 2.0
		accept_event()


func _pet_dog() -> void:
	if _dog_pet_t > 0.6:
		return
	_dog_pet_t = 1.6
	for i in 3:
		_hearts.append({"pos": Vector2(randf_range(-10, 10), -30 - i * 6), "age": -i * 0.15})
	Sfx.play("dog_happy", 0.1)
	var st := Game.state
	st.stats.pets = int(st.stats.get("pets", 0)) + 1
	st.check_achievements()
	Juice.burst(UiKit.fx_layer, get_global_transform() * (_dog_pos() + Vector2(0, -20)), Color(1, 0.5, 0.6), 8, 40.0)
	dog_petted.emit()


func _process(delta: float) -> void:
	_t += delta
	_hop = maxf(0.0, _hop - delta * 3.0)
	_robot_happy = maxf(0.0, _robot_happy - delta)
	_say_t = maxf(0.0, _say_t - delta)
	_dog_pet_t = maxf(0.0, _dog_pet_t - delta)
	_dog_wag += delta * (30.0 if _dog_pet_t > 0.0 else 10.0)
	for h in _hearts:
		h.age += delta
	_hearts = _hearts.filter(func(h): return h.age < 1.2)
	for id in _cards:
		var c: Dictionary = _cards[id]
		if c.badge.visible:
			c.badge.scale = Vector2.ONE * (1.0 + 0.08 * sin(_t * 6.0))
	var hovered := _robot_rect().has_point(get_local_mouse_position()) or \
		(Game.state.has("dog") and get_local_mouse_position().distance_to(_dog_pos() + Vector2(0, -16)) < 40.0)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovered else Control.CURSOR_ARROW
	queue_redraw()


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	if not Art.draw_into(self, "bg_lab", Rect2(Vector2.ZERO, size)):
		_draw_lab()
	_draw_robot()
	if Game.state.has("dog"):
		_draw_dog()


func _draw_lab() -> void:
	var floor_y := size.y * 0.6
	# Back wall with panels
	draw_rect(Rect2(0, 0, size.x, floor_y), Color("#22333f"))
	for i in int(size.x / 160.0) + 1:
		var x := i * 160.0
		draw_line(Vector2(x, 0), Vector2(x, floor_y), Color("#1b2833"), 3.0)
	draw_rect(Rect2(0, floor_y - 18, size.x, 18), Color("#1b2833"))
	# Monitor bank on the left: scrolling "learning" graphs
	for i in 3:
		var r := Rect2(60 + i * 96, 110, 84, 58)
		draw_rect(r.grow(4), Color("#11191f"))
		draw_rect(r, Color("#0d2a2a"))
		var pts := PackedVector2Array()
		for k in 12:
			var x := r.position.x + 4 + k * 6.8
			var y := r.end.y - 10 - (sin(_t * (1.5 + i) + k * 0.8) * 0.5 + 0.5) * 34.0
			pts.append(Vector2(x, y))
		draw_polyline(pts, Color(0.3, 1.0, 0.7, 0.8), 1.5)
	# Big window on the right with a sports field far away (the dream)
	var w := Rect2(size.x - 380, 70, 300, 150)
	draw_rect(w.grow(6), Color("#11191f"))
	draw_rect(w, Color("#8fd3f4"))
	draw_rect(Rect2(w.position.x, w.end.y - 40, w.size.x, 40), Color("#5a9e4b"))
	draw_arc(Vector2(w.get_center().x, w.end.y + 10), 60, PI, TAU, 24, Color("#c8a27a"), 6.0)
	for k in 3:
		draw_line(Vector2(w.position.x + k * 100, w.position.y), Vector2(w.position.x + k * 100, w.end.y), Color("#11191f"), 4.0)
	# Cables running down the wall
	for k in 4:
		var x := 420.0 + k * 22.0
		draw_line(Vector2(x, 0), Vector2(x + sin(k) * 10.0, floor_y), Color("#0f1a21"), 4.0)
	# Floor with hazard stripes around the robot's charging pad
	draw_rect(Rect2(0, floor_y, size.x, size.y - floor_y), Color("#37474f"))
	for i in int(size.x / 80.0) + 2:
		var x := i * 80.0
		draw_line(Vector2(x, floor_y), Vector2(x - 120 + (x - size.x * 0.5) * 0.4, size.y), Color("#30404a"), 2.0)
	var pad := _robot_feet()
	draw_set_transform(pad, 0.0, Vector2(1, 0.3))
	draw_circle(Vector2.ZERO, 110, Color("#263238"))
	draw_arc(Vector2.ZERO, 110, 0, TAU, 48, Color("#f9a825"), 6.0)
	draw_arc(Vector2.ZERO, 80, 0, TAU, 48, Color(0.3, 0.9, 1.0, 0.25 + 0.15 * sin(_t * 2.0)), 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_robot() -> void:
	var feet := _robot_feet()
	var hop := sin(_hop * PI) * 10.0
	RobotArt.draw_front(self, feet, 4.0, _t, hop, _robot_happy > 0.0)
	# Thought bubble: what the robot doesn't know yet
	var text := _say if _say_t > 0.0 else thought()
	var font := get_theme_default_font()
	var fs := 16
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var box := Rect2(feet + Vector2(60, -190), Vector2(tw + 28, 34))
	if box.end.x > size.x - 10:
		box.position.x = size.x - 10 - box.size.x
	var bob := sin(_t * 1.6) * 2.0
	box.position.y += bob
	draw_style_box(_bubble_style(), box)
	draw_circle(feet + Vector2(52, -150 + bob), 6, Color("#eceff1"))
	draw_circle(feet + Vector2(42, -136 + bob), 4, Color("#eceff1"))
	draw_string(font, box.position + Vector2(14, 23), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#263238"))


func _bubble_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#eceff1")
	s.set_corner_radius_all(14)
	return s


func _draw_dog() -> void:
	var p := _dog_pos()
	var s := 3.0
	if Art.draw_into(self, "dog", Rect2(p + Vector2(-12, -20) * s, Vector2(24, 20) * s)):
		_draw_hearts(p)
		return
	draw_set_transform(p, 0.0, Vector2(1, 0.3))
	draw_circle(Vector2.ZERO, 12 * s, Color(0, 0, 0, 0.25))
	draw_set_transform(p, 0.0, Vector2.ONE * s)
	var sitting := _dog_pet_t > 0.0
	var body_y := -10.0 if not sitting else -9.0
	draw_rect(Rect2(-9, body_y, 16, 7), Color("#c68642"))                  # body
	if not sitting:
		for lx in [-8, -4, 2, 6]:
			draw_rect(Rect2(lx, body_y + 7, 2, 3), Color("#a0522d"))        # legs
	else:
		draw_rect(Rect2(-9, body_y + 4, 6, 5), Color("#a0522d"))
		draw_rect(Rect2(3, body_y + 7, 2, 2), Color("#a0522d"))
	draw_rect(Rect2(5, body_y - 6, 7, 7), Color("#d2955b"))                 # head
	draw_rect(Rect2(10, body_y - 3, 3, 2), Color("#3e2723"))                # nose
	draw_rect(Rect2(5, body_y - 7, 3, 4), Color("#8d5524"))                 # ear
	draw_rect(Rect2(8, body_y - 4, 1, 1), Color.BLACK)                      # eye
	var wag := sin(_dog_wag) * 0.7
	draw_line(Vector2(-9, body_y + 1), Vector2(-9, body_y + 1) + Vector2.from_angle(PI + 0.9 + wag) * 6.0, Color("#c68642"), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_hearts(p)


func _draw_hearts(p: Vector2) -> void:
	for h in _hearts:
		if h.age < 0.0:
			continue
		var at: Vector2 = p + h.pos + Vector2(0, -h.age * 40.0)
		var a: float = 1.0 - h.age / 1.2
		if not Art.draw_into(self, "heart", Rect2(at - Vector2(8, 8), Vector2(16, 16))):
			draw_circle(at + Vector2(-3, 0), 4, Color(1, 0.35, 0.5, a))
			draw_circle(at + Vector2(3, 0), 4, Color(1, 0.35, 0.5, a))
			draw_colored_polygon(PackedVector2Array([at + Vector2(-7, 1), at + Vector2(7, 1), at + Vector2(0, 9)]), Color(1, 0.35, 0.5, a))
