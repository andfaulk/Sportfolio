class_name BattingCage
extends PanelContainer
## Batting cage timing minigame. A pitch travels toward the plate; swing
## (Space / click) when it is in the hit zone. Perfect hits build a combo.

signal hit(quality: float, perfect: bool)
signal closed

const LANE_W := 520.0
const LANE_H := 120.0
const ZONE_X := 430.0
const GOOD_HALF := 26.0
const PERFECT_HALF := 7.0

var combo := 0
var best_combo := 0
var _lane: Control
var _info: Label
var _result: Label
var _ball_x := -1.0
var _speed := 300.0
var _wait := 0.8
var _swing_t := 0.0
var _result_t := 0.0
var _pitch_kind := ""


func _ready() -> void:
	custom_minimum_size = Vector2(LANE_W + 32, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var title := Label.new()
	title.text = "BATTING CAGE"
	title.add_theme_font_size_override("font_size", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var help := Label.new()
	help.text = "Space or click to swing when the ball is in the zone.  Esc to leave."
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.modulate = Color(1, 1, 1, 0.7)
	v.add_child(help)
	_lane = Control.new()
	_lane.custom_minimum_size = Vector2(LANE_W, LANE_H)
	_lane.draw.connect(_draw_lane)
	_lane.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(_lane)
	_result = Label.new()
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.add_theme_font_size_override("font_size", 20)
	v.add_child(_result)
	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_info)
	var leave := Button.new()
	leave.text = "Leave cage (Esc)"
	leave.pressed.connect(close)
	v.add_child(leave)


func open() -> void:
	visible = true
	combo = 0
	_ball_x = -1.0
	_wait = 0.6
	_result.text = ""


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("swing"):
		_swing()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_swing()


func _process(delta: float) -> void:
	if not visible:
		return
	_swing_t = maxf(0.0, _swing_t - delta)
	_result_t = maxf(0.0, _result_t - delta)
	if _ball_x < 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_pitch()
	else:
		_ball_x += _speed * delta
		if _ball_x > ZONE_X + GOOD_HALF + 8.0:
			_resolve(0.0, "STRIKE!", Color("#e74c3c"))
	var mult := _combo_mult()
	_info.text = "Combo %d  (x%.2f reps)    Best %d    Reps per hit: %s" % [
		combo, mult, best_combo, Num.fmt(GameState.MANUAL_REPS * Game.state.reps_mult("baseball") * mult)]
	_lane.queue_redraw()


func _combo_mult() -> float:
	return 1.0 + minf(combo, 20) * 0.05


func _pitch() -> void:
	_ball_x = 20.0
	Sfx.play("pitch", 0.1)
	var roll := randf()
	if roll < 0.15:
		_pitch_kind = "CHANGEUP"
		_speed = 190.0
	elif roll < 0.3:
		_pitch_kind = "HEATER"
		_speed = 520.0
	else:
		_pitch_kind = "FASTBALL"
		_speed = randf_range(300.0, 400.0)
	_speed *= 1.0 + minf(combo, 20) * 0.02


func _swing() -> void:
	if _swing_t > 0.0:
		return
	_swing_t = 0.25
	Sfx.play("swing", 0.1)
	if _ball_x < 0.0:
		return   # practice swing between pitches: animation + sound, no penalty
	var d := absf(_ball_x - ZONE_X)
	if d <= PERFECT_HALF:
		_resolve(3.0, "PERFECT! HOME RUN!", Color("#f1c40f"))
	elif d <= GOOD_HALF:
		_resolve(1.0, "Base hit!", Color("#2ecc71"))
	else:
		_resolve(0.0, "Whiff!", Color("#e67e22"))


func _resolve(quality: float, text: String, color: Color) -> void:
	_result.text = text
	_result.add_theme_color_override("font_color", color)
	_result_t = 0.6
	if quality > 0.0:
		hit.emit(quality * _combo_mult(), quality >= 3.0)
		combo += 1
		best_combo = maxi(best_combo, combo)
	else:
		# Misses still get feedback: a sound and a little shake.
		Sfx.play("strike" if text.begins_with("STRIKE") else "whiff", 0.08)
		Juice.shake(_result, 4.0)
		combo = 0
	Juice.pop(_result, 0.2)
	_ball_x = -1.0
	_wait = randf_range(0.45, 0.9)


func _draw_lane() -> void:
	var c := _lane
	var sz := c.size
	if not Art.draw_into(c, "minigame_batting_bg", Rect2(Vector2.ZERO, sz)):
		c.draw_rect(Rect2(Vector2.ZERO, sz), Color("#3e5c3a"))
		c.draw_rect(Rect2(0, sz.y * 0.5 - 18, sz.x, 36), Color("#b5835a"))
	# Hit zones
	var mid := sz.y * 0.5
	c.draw_rect(Rect2(ZONE_X - GOOD_HALF, mid - 26, GOOD_HALF * 2, 52), Color(0.2, 0.8, 0.3, 0.35))
	c.draw_rect(Rect2(ZONE_X - PERFECT_HALF, mid - 26, PERFECT_HALF * 2, 52), Color(1, 0.85, 0.1, 0.6))
	# Pitching machine
	if not Art.draw_into(c, "pitching_machine", Rect2(0, mid - 24, 32, 48)):
		c.draw_rect(Rect2(2, mid - 16, 20, 32), Color("#607d8b"))
		c.draw_circle(Vector2(20, mid), 7, Color("#37474f"))
	# Batter
	var bx := ZONE_X + 34
	if not Art.draw_into(c, "batter_swing" if _swing_t > 0.0 else "batter_ready", Rect2(bx - 16, mid - 40, 48, 64)):
		c.draw_rect(Rect2(bx, mid - 20, 14, 26), Color("#c0392b"))
		c.draw_circle(Vector2(bx + 7, mid - 27), 7, Color("#f1c27d"))
		var bat_angle := -2.2 if _swing_t > 0.0 else -0.6
		var hand := Vector2(bx + 2, mid - 8)
		c.draw_line(hand, hand + Vector2.RIGHT.rotated(bat_angle + PI) * 30, Color("#d7a35b"), 4.0)
	# Ball
	if _ball_x >= 0.0:
		var by := mid + sin(_ball_x / LANE_W * PI) * -6.0
		if not Art.draw_into(c, "ball_baseball", Rect2(_ball_x - 6, by - 6, 12, 12)):
			c.draw_circle(Vector2(_ball_x, by), 6, Color.WHITE)
			c.draw_arc(Vector2(_ball_x - 3, by), 4, -0.8, 0.8, 6, Color("#c0392b"), 1.0)
		c.draw_string(ThemeDB.fallback_font, Vector2(8, 16), _pitch_kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.8))
