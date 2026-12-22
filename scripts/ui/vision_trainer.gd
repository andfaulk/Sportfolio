class_name VisionTrainer
extends PanelContainer
## Vision Lab minigame: lock-on tracking through the robot's camera.
## A target darts and jukes around the feed. Your reticle follows the mouse,
## but lags behind (the robot's eyes are slow). Keep the target inside the
## reticle until the lock meter fills. Each lock pays bits and the next target
## is a little faster. Wide-Angle Lens = bigger reticle; Motion Prediction =
## slower targets and a dotted line showing where they're heading.

signal earned(amount: float, global_pos: Vector2)
signal closed

const VIEW := Vector2(600, 320)
const BASE_RADIUS := 26.0
const LOCK_TIME := 0.9          # seconds on target to lock
const BASE_SPEED := 150.0
const LOCK_BITS := 1.5
const COMBO_TIMEOUT := 4.0      # take longer than this and the combo resets
const TARGETS := [
	{"name": "baseball", "color": Color("#fafafa"), "seam": Color("#e53935"), "r": 9.0},
	{"name": "tennis ball", "color": Color("#d4e157"), "seam": Color("#f5f5f5"), "r": 9.0},
	{"name": "golf ball", "color": Color("#eceff1"), "seam": Color("#b0bec5"), "r": 6.0},
	{"name": "puck", "color": Color("#212121"), "seam": Color("#616161"), "r": 10.0},
]

var combo := 0
var _view: Control
var _result: Label
var _info: Label
var _t := 0.0
var _target := Vector2(300, 160)
var _tvel := Vector2.ZERO
var _kind := 0
var _juke := 1.0
var _reticle := Vector2(300, 160)
var _meter := 0.0
var _since_lock := 0.0
var _locked_flash := 0.0
var _trail: Array = []
## DEBUG: aim at the target automatically (demo view=vision auto). Never set in play.
var auto_play := false


func _ready() -> void:
	custom_minimum_size = Vector2(VIEW.x + 32, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var title := UiKit.label("VISION LAB", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var help := UiKit.label("Keep the target in your reticle to lock on.  Esc to leave.")
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.modulate = Color(1, 1, 1, 0.7)
	v.add_child(help)
	_view = Control.new()
	_view.custom_minimum_size = VIEW
	_view.clip_contents = true
	_view.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_view.draw.connect(_draw_view)
	v.add_child(_view)
	_result = UiKit.label("", 20)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.pivot_offset = Vector2(VIEW.x * 0.5, 12)
	v.add_child(_result)
	_info = UiKit.label("")
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.modulate = Color(1, 1, 1, 0.8)
	v.add_child(_info)
	v.add_child(UiKit.button("Leave (Esc)", close, "close"))


func open() -> void:
	visible = true
	combo = 0
	_meter = 0.0
	_since_lock = 0.0
	_reticle = VIEW * 0.5
	_new_target()
	_show_result("Track the target with your mouse.", Color(1, 1, 1, 0.85))


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("cancel"):
		close()
		get_viewport().set_input_as_handled()


func radius() -> float:
	return BASE_RADIUS * (1.0 + 0.2 * Game.state.upgrade_level("lens"))


func speed() -> float:
	return BASE_SPEED * (1.0 - 0.1 * Game.state.upgrade_level("prediction")) * (1.0 + 0.05 * minf(combo, 12))


## How fast the reticle catches up with the mouse: training Vision helps a bit.
func follow_rate() -> float:
	return minf(9.0, 4.0 + 0.12 * Game.state.skill("vision"))


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_since_lock += delta
	_locked_flash = maxf(0.0, _locked_flash - delta)
	_move_target(delta)
	var aim := _view.get_local_mouse_position()
	if auto_play:
		aim = _target + _tvel * 0.15
	aim = aim.clamp(Vector2.ZERO, VIEW)
	_reticle += (aim - _reticle) * minf(1.0, delta * follow_rate())
	var on := _reticle.distance_to(_target) <= radius()
	if on:
		if _meter <= 0.0:
			Sfx.play("click", 0.2)   # a soft tick when you first get on target
		_meter += delta / LOCK_TIME
	else:
		_meter = maxf(0.0, _meter - delta / 0.6)
	if _meter >= 1.0:
		_lock()
	if combo > 0 and _since_lock > COMBO_TIMEOUT:
		combo = 0
		_show_result("Lost it. Combo reset.", Color("#ffcc80"))
	_info.text = "Combo %d  ·  Locks %d  ·  Vision Lv %d" % [combo, int(Game.state.stats.get("locks", 0)), Game.state.skill("vision")]
	_view.queue_redraw()


func _move_target(delta: float) -> void:
	_juke -= delta
	if _juke <= 0.0:
		_juke = randf_range(0.5, 1.5)
		_tvel = Vector2.from_angle(randf() * TAU) * speed() * randf_range(0.7, 1.2)
	_target += _tvel * delta
	var pad := 24.0
	if _target.x < pad or _target.x > VIEW.x - pad:
		_tvel.x = -_tvel.x
	if _target.y < pad or _target.y > VIEW.y - pad:
		_tvel.y = -_tvel.y
	_target = _target.clamp(Vector2(pad, pad), VIEW - Vector2(pad, pad))
	_trail.push_front(_target)
	if _trail.size() > 8:
		_trail.pop_back()


func _lock() -> void:
	combo += 1
	_meter = 0.0
	_since_lock = 0.0
	_locked_flash = 0.35
	var st := Game.state
	st.stats.locks = int(st.stats.get("locks", 0)) + 1
	var gained := st.manual_practice("vision", LOCK_BITS * (1.0 + 0.1 * minf(combo, 10)))
	st.check_achievements()
	var at := _view.get_global_transform() * _target
	earned.emit(gained, at + Vector2(0, -30))
	Sfx.play("lock_on", 0.1)
	Juice.burst(UiKit.fx_layer, at, Color("#4dd0e1"), 10, 45.0)
	_show_result("LOCKED: %s!" % TARGETS[_kind].name if combo < 3 else "LOCKED! x%d combo" % combo, Color("#4dd0e1"))
	_new_target()


func _new_target() -> void:
	_kind = randi() % TARGETS.size()
	# Respawn away from the reticle so every lock is a chase
	for i in 10:
		_target = Vector2(randf_range(40, VIEW.x - 40), randf_range(40, VIEW.y - 40))
		if _target.distance_to(_reticle) > 160.0:
			break
	_tvel = Vector2.from_angle(randf() * TAU) * speed()
	_juke = randf_range(0.4, 1.0)
	_trail.clear()


func _show_result(text: String, color: Color) -> void:
	_result.text = text
	_result.add_theme_color_override("font_color", color)
	Juice.pop(_result, 0.2)


# ---------------------------------------------------------------------------
# Drawing: a robot camera feed
# ---------------------------------------------------------------------------

func _draw_view() -> void:
	var c := _view
	c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color("#0d1f1a"))
	for x in range(0, int(VIEW.x), 40):
		c.draw_line(Vector2(x, 0), Vector2(x, VIEW.y), Color(0.3, 1.0, 0.7, 0.06), 1.0)
	for y in range(0, int(VIEW.y), 40):
		c.draw_line(Vector2(0, y), Vector2(VIEW.x, y), Color(0.3, 1.0, 0.7, 0.06), 1.0)
	# Motion trail
	for i in _trail.size():
		var p: Vector2 = _trail[i]
		c.draw_circle(p, TARGETS[_kind].r * (1.0 - i * 0.1), Color(1, 1, 1, 0.08 * (8 - i) / 8.0))
	# Motion Prediction: dots along the path the target will take
	var pred := int(Game.state.upgrade_level("prediction"))
	if pred > 0:
		var p := _target
		var vel := _tvel
		for k in pred * 2:
			p += vel * 0.08
			if p.x < 24 or p.x > VIEW.x - 24:
				vel.x = -vel.x
			if p.y < 24 or p.y > VIEW.y - 24:
				vel.y = -vel.y
			c.draw_circle(p, 2.5, Color(0.3, 1.0, 0.7, 0.6 - k * 0.05))
	_draw_target(c)
	_draw_reticle(c)
	# Scanlines and a corner readout sell the "camera feed"
	for y in range(0, int(VIEW.y), 4):
		c.draw_line(Vector2(0, y), Vector2(VIEW.x, y), Color(0, 0, 0, 0.12), 1.0)
	var font := get_theme_default_font()
	var rec := Color("#e74c3c") if int(_t * 2.0) % 2 == 0 else Color("#7f1d1d")
	c.draw_circle(Vector2(18, 18), 5, rec)
	c.draw_string(font, Vector2(28, 23), "CAM 01  ·  TRACKING", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 1.0, 0.8, 0.8))
	if _locked_flash > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.3, 0.9, 1.0, _locked_flash * 0.5))


func _draw_target(c: Control) -> void:
	var k: Dictionary = TARGETS[_kind]
	var r: float = k.r
	c.draw_circle(_target + Vector2(2, 3), r, Color(0, 0, 0, 0.35))
	c.draw_circle(_target, r, k.color)
	var spin := _t * 8.0
	c.draw_arc(_target, r * 0.65, spin, spin + 1.6, 8, k.seam, 1.5)
	c.draw_arc(_target, r * 0.65, spin + PI, spin + PI + 1.6, 8, k.seam, 1.5)


func _draw_reticle(c: Control) -> void:
	var r := radius()
	var col := Color("#4dd0e1") if _meter > 0.0 else Color(0.6, 1.0, 0.8, 0.8)
	c.draw_arc(_reticle, r, 0, TAU, 40, Color(col, 0.35), 2.0)
	# Lock meter fills around the ring
	if _meter > 0.0:
		c.draw_arc(_reticle, r, -PI * 0.5, -PI * 0.5 + TAU * _meter, 40, col, 4.0)
	for a in 4:
		var dir := Vector2.from_angle(a * PI * 0.5 + PI * 0.25)
		c.draw_line(_reticle + dir * (r - 6), _reticle + dir * (r + 6), col, 2.0)
	c.draw_line(_reticle + Vector2(-5, 0), _reticle + Vector2(5, 0), col, 1.0)
	c.draw_line(_reticle + Vector2(0, -5), _reticle + Vector2(0, 5), col, 1.0)
