class_name BattingCage
extends PanelContainer
## Batting cage timing minigame, seen from behind the batter: a simulated
## field, the pitching machine on the mound and the batter at the plate are
## all in view. Swing (Space / click) as the ball reaches the plate.
##
## Every swing counts as exactly one swing. Timing sets how many data bits it gives:
##   PERFECT 4x  ·  GREAT 2.5x  ·  GOOD 1.5x  ·  FOUL 0.6x  ·  WHIFF 0.2x
## The machine never runs out: pitches keep coming until you leave.

signal swung(quality: float, tier: String)    # one per swing with a ball in the air
signal closed

const VIEW := Vector2(600, 330)
const MOUND := Vector2(300, 176)         # where the machine shoots from
const CONTACT := Vector2(296, 268)       # where bat meets ball, over the plate
const PLATE := Vector2(300, 314)
const FENCE_Y := 92.0

## Timing windows, in seconds from the ideal moment.
const TIERS := [
	{"id": "perfect", "window": 0.035, "xp": 4.0, "text": "PERFECT! HOME RUN!", "color": Color("#f1c40f")},
	{"id": "great", "window": 0.07, "xp": 2.5, "text": "Line drive!", "color": Color("#2ecc71")},
	{"id": "good", "window": 0.11, "xp": 1.5, "text": "Base hit", "color": Color("#a5d6a7")},
	{"id": "foul", "window": 0.16, "xp": 0.6, "text": "Foul ball", "color": Color("#ffcc80")},
]
const WHIFF_XP := 0.2
const SWING_TIME := 0.5

var combo := 0
var best_combo := 0
var _view: Control
var _info: Label
var _result: Label
var _t := 0.0

# Pitch in flight
var _pitching := false
var _elapsed := 0.0
var _flight := 0.8          # seconds from machine to plate
var _curve := 0.0           # sideways break in pixels
var _pitch_kind := ""
var _swung_at := false      # already swung at this pitch
var _past := false          # ball went by: continues into the net
var _wait := 0.8
# Swing animation
var _swing_t := -1.0
# Hit ball flight
var _hit := {}              # {tier, from, to, height, t, dur}
## DEBUG: swing on time automatically (demo view=cage autoswing). Never set in play.
var auto_swing := false


func _ready() -> void:
	custom_minimum_size = Vector2(VIEW.x + 32, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var title := Label.new()
	title.text = "BATTING CAGE"
	title.add_theme_font_size_override("font_size", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var help := Label.new()
	help.text = "Space or click to swing.  Esc to leave."
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.modulate = Color(1, 1, 1, 0.7)
	v.add_child(help)
	_view = Control.new()
	_view.custom_minimum_size = VIEW
	_view.clip_contents = true
	_view.draw.connect(_draw_view)
	_view.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(_view)
	_result = Label.new()
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.add_theme_font_size_override("font_size", 20)
	_result.pivot_offset = Vector2(VIEW.x * 0.5, 12)
	v.add_child(_result)
	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_info)
	var leave := UiKit.button("Leave cage (Esc)", close, "close")
	v.add_child(leave)


func open() -> void:
	visible = true
	combo = 0
	_pitching = false
	_hit = {}
	_wait = 0.7
	_result.text = ""


func close() -> void:
	_pitching = false
	_hit = {}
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
	_t += delta
	if _swing_t >= 0.0:
		_swing_t += delta
		if _swing_t > SWING_TIME:
			_swing_t = -1.0
	_update_pitch(delta)
	_update_hit(delta)
	_info.text = "Combo %d  (x%.2f bits)" % [combo, _combo_mult()]
	_view.queue_redraw()


func _combo_mult() -> float:
	return 1.0 + minf(combo, 20) * 0.05


func _update_pitch(delta: float) -> void:
	if not _pitching:
		_wait -= delta
		if _wait <= 0.0:
			_pitch()
		return
	_elapsed += delta
	if auto_swing and not _swung_at and not _past and _elapsed >= _flight - 0.01:
		_swing()
	if not _past and not _swung_at and _elapsed > _flight + float(TIERS[-1].window) * Game.state.timing_mult():
		_past = true
		combo = 0
		_show_result("STRIKE!", Color("#e74c3c"))
		Sfx.play("strike", 0.08)
		Juice.shake(_result, 4.0)
	# The ball keeps going into the backstop net, then the next pitch loads.
	if _elapsed > _flight + 0.35 and (_past or _swung_at):
		_pitching = false
		_wait = randf_range(0.5, 0.9)


func _pitch() -> void:
	_pitching = true
	_elapsed = 0.0
	_swung_at = false
	_past = false
	_curve = 0.0
	Sfx.play("pitch", 0.1)
	var roll := randf()
	if roll < 0.15:
		_pitch_kind = "CHANGEUP"
		_flight = 1.25
	elif roll < 0.3:
		_pitch_kind = "HEATER"
		_flight = 0.55
	elif roll < 0.42:
		_pitch_kind = "CURVEBALL"
		_flight = 0.95
		_curve = 34.0 * (1.0 if randf() < 0.5 else -1.0)
	else:
		_pitch_kind = "FASTBALL"
		_flight = randf_range(0.72, 0.88)
	_flight /= 1.0 + minf(combo, 20) * 0.015


func _swing() -> void:
	if _swing_t >= 0.0:
		return
	_swing_t = 0.0
	Sfx.play("swing", 0.1)
	if not _pitching or _swung_at or _past:
		return   # practice swing: animation and sound, nothing else
	_swung_at = true
	var off := _elapsed - _flight
	var widen := Game.state.timing_mult()   # Swing Model upgrade
	for tier in TIERS:
		if absf(off) <= float(tier.window) * widen:
			_resolve_hit(tier, off)
			return
	# Whiff: still one swing, a few bits for trying. The ball goes to the net.
	_past = true
	combo = 0
	swung.emit(WHIFF_XP, "whiff")
	_show_result("Whiff! (%s)" % ("way early" if off < 0.0 else "late"), Color("#e67e22"))
	Sfx.play("whiff", 0.08)
	Juice.shake(_result, 4.0)


func _resolve_hit(tier: Dictionary, off: float) -> void:
	var id: String = tier.id
	var q: float = tier.xp
	if id != "foul":
		q *= _combo_mult()
		combo += 1
		best_combo = maxi(best_combo, combo)
	swung.emit(q, id)
	_show_result(tier.text, tier.color)
	_pitching = false
	_wait = 1.1
	# Launch the ball away from the plate, out into the field.
	var to := Vector2.ZERO
	var height := 0.0
	var dur := 0.9
	match id:
		"perfect":
			to = Vector2(randf_range(170, 430), FENCE_Y - 52)
			height = 150.0
			dur = 1.25
		"great":
			to = Vector2(randf_range(130, 470), FENCE_Y + 22)
			height = 55.0
		"good":
			to = Vector2(randf_range(150, 450), 168)
			height = 22.0
			dur = 0.75
		_:
			# Early swings pull the ball foul down the left side, late ones go right.
			to = Vector2(-30.0 if off < 0.0 else VIEW.x + 30.0, randf_range(110, 170))
			height = 70.0
	_hit = {"tier": id, "from": _ball_pos(_flight), "to": to, "height": height, "t": 0.0, "dur": dur}


func _update_hit(delta: float) -> void:
	if _hit.is_empty():
		return
	_hit.t += delta / _hit.dur
	if _hit.t >= 1.0:
		_hit = {}


func _show_result(text: String, color: Color) -> void:
	_result.text = text
	_result.add_theme_color_override("font_color", color)
	Juice.pop(_result, 0.2)


## Screen position of the pitch at time e (seconds since release). Past the
## plate it keeps coming toward the camera, into the net.
func _ball_pos(e: float) -> Vector2:
	var k := e / _flight
	var p := pow(clampf(k, 0.0, 1.0), 1.7)   # slow far away, fast up close
	var pos := MOUND.lerp(CONTACT, p)
	pos.x += sin(p * PI * 0.5) * _curve
	pos.y -= sin(p * PI) * 10.0              # a little arc
	if k > 1.0:
		pos += Vector2(_curve * 0.3, 140.0) * (k - 1.0) / 0.35
	return pos


func _ball_scale(e: float) -> float:
	var k := e / _flight
	return lerpf(2.0, 7.0, pow(clampf(k, 0.0, 1.0), 1.7)) + maxf(0.0, k - 1.0) * 30.0


# ===========================================================================
# Drawing (placeholders unless art exists; see assets/ASSET_LIST.md)
# ===========================================================================

func _draw_view() -> void:
	var c := _view
	if not Art.draw_into(c, "minigame_batting_bg", Rect2(Vector2.ZERO, VIEW)):
		_draw_field(c)
	_draw_machine(c)
	# Timing ring: shrinks onto the plate as the pitch arrives.
	if _pitching and not _swung_at and not _past:
		var k := _elapsed / _flight
		var r := 8.0 + 46.0 * clampf(1.0 - k, 0.0, 1.0)
		var sweet := absf(_elapsed - _flight) <= float(TIERS[1].window) * Game.state.timing_mult()
		var col := Color(1, 0.85, 0.1, 0.95) if sweet else Color(1, 1, 1, 0.25 + 0.5 * k)
		c.draw_arc(CONTACT, r, 0, TAU, 32, col, 2.0 if sweet else 1.5)
	# Pitch in the air (drawn behind the batter only once it is past the plate).
	if _pitching and _elapsed <= _flight:
		_draw_ball(c, _ball_pos(_elapsed), _ball_scale(_elapsed))
	_draw_batter(c)
	if _pitching and _elapsed > _flight:
		_draw_ball(c, _ball_pos(_elapsed), _ball_scale(_elapsed))
	# Hit ball flying away: shrinks with distance and arcs up.
	if not _hit.is_empty():
		var f: float = _hit.t
		var ground: Vector2 = (_hit.from as Vector2).lerp(_hit.to, 1.0 - pow(1.0 - f, 1.6))
		var lift := sin(f * PI) * float(_hit.height)
		var s := lerpf(7.0, 1.5, f)
		c.draw_circle(ground, s * 0.6, Color(0, 0, 0, 0.25))
		_draw_ball(c, ground - Vector2(0, lift), s)
	if _pitching:
		c.draw_string(ThemeDB.fallback_font, Vector2(10, 18), _pitch_kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.85))


func _draw_field(c: Control) -> void:
	# Sky
	c.draw_rect(Rect2(0, 0, VIEW.x, FENCE_Y), Color("#8fd3f4"))
	c.draw_circle(Vector2(520, 30), 16, Color("#fff59d"))
	for cl in [Vector2(90, 34), Vector2(380, 22)]:
		c.draw_circle(cl, 12, Color(1, 1, 1, 0.9))
		c.draw_circle(cl + Vector2(14, 4), 10, Color(1, 1, 1, 0.9))
		c.draw_circle(cl + Vector2(-13, 5), 9, Color(1, 1, 1, 0.9))
	# Outfield wall
	c.draw_rect(Rect2(0, FENCE_Y - 26, VIEW.x, 26), Color("#a1887f"))
	for x in range(0, int(VIEW.x), 14):
		c.draw_rect(Rect2(x + 1, FENCE_Y - 30, 12, 30), Color("#bcaaa4"))
		c.draw_line(Vector2(x + 13, FENCE_Y - 30), Vector2(x + 13, FENCE_Y), Color("#8d6e63"), 1.0)
	# Grass with mowing stripes that widen toward the camera
	c.draw_rect(Rect2(0, FENCE_Y, VIEW.x, VIEW.y - FENCE_Y), Color("#5a9e4b"))
	var y := FENCE_Y
	var h := 8.0
	var light := true
	while y < VIEW.y:
		if light:
			c.draw_rect(Rect2(0, y, VIEW.x, h), Color("#66ad56"))
		y += h
		h *= 1.22
		light = not light
	# Infield dirt and the diamond, in perspective
	var home := PLATE
	var first := Vector2(468, 214)
	var second := Vector2(300, 150)
	var third := Vector2(132, 214)
	c.draw_colored_polygon(PackedVector2Array([home + Vector2(0, 14), first + Vector2(40, 2), second + Vector2(0, -16), third + Vector2(-40, 2)]), Color("#c49a6c"))
	c.draw_colored_polygon(PackedVector2Array([home + Vector2(0, -26), first + Vector2(-26, 0), second + Vector2(0, 10), third + Vector2(26, 0)]), Color("#62a853"))
	for b in [first, second, third]:
		c.draw_colored_polygon(PackedVector2Array([b + Vector2(-7, 0), b + Vector2(0, -4), b + Vector2(7, 0), b + Vector2(0, 4)]), Color.WHITE)
	# Foul lines
	c.draw_line(home, home.lerp(first, 3.0), Color(1, 1, 1, 0.8), 1.5)
	c.draw_line(home, home.lerp(third, 3.0), Color(1, 1, 1, 0.8), 1.5)
	# Mound
	c.draw_set_transform(MOUND + Vector2(0, 10), 0.0, Vector2(1, 0.35))
	c.draw_circle(Vector2.ZERO, 34, Color("#b5835a"))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Batter's box dirt and home plate
	c.draw_set_transform(home + Vector2(0, 4), 0.0, Vector2(1, 0.3))
	c.draw_circle(Vector2.ZERO, 92, Color("#c49a6c"))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	c.draw_colored_polygon(PackedVector2Array([home + Vector2(-18, -6), home + Vector2(18, -6), home + Vector2(18, 2), home + Vector2(0, 9), home + Vector2(-18, 2)]), Color.WHITE)
	c.draw_rect(Rect2(home.x - 70, home.y - 14, 40, 26), Color(1, 1, 1, 0.6), false, 1.5)
	c.draw_rect(Rect2(home.x + 30, home.y - 14, 40, 26), Color(1, 1, 1, 0.6), false, 1.5)


func _draw_machine(c: Control) -> void:
	if Art.draw_into(c, "pitching_machine", Rect2(MOUND.x - 20, MOUND.y - 18, 40, 40)):
		return
	# PLACEHOLDER pitching machine on a tripod, facing the batter
	var base := MOUND + Vector2(0, 14)
	c.draw_line(base, base + Vector2(-12, 10), Color("#455a64"), 2.0)
	c.draw_line(base, base + Vector2(12, 10), Color("#455a64"), 2.0)
	c.draw_line(base, base + Vector2(0, 12), Color("#455a64"), 2.0)
	c.draw_rect(Rect2(MOUND.x - 11, MOUND.y - 6, 22, 20), Color("#607d8b"))
	c.draw_circle(MOUND + Vector2(0, -6), 9, Color("#37474f"))
	c.draw_circle(MOUND + Vector2(0, -6), 4, Color("#90a4ae"))
	c.draw_circle(MOUND, 3, Color("#212121"))   # the mouth the ball comes out of
	# Ball hopper on top
	c.draw_rect(Rect2(MOUND.x - 7, MOUND.y - 22, 14, 8), Color("#ff7043"))


func _draw_ball(c: Control, pos: Vector2, s: float) -> void:
	if Art.draw_into(c, "ball_baseball", Rect2(pos - Vector2(s, s), Vector2(s, s) * 2.0)):
		return
	c.draw_circle(pos, s, Color.WHITE)
	if s >= 4.0:
		c.draw_arc(pos + Vector2(-s * 0.5, 0), s * 0.6, -0.9, 0.9, 6, Color("#c0392b"), 1.0)
		c.draw_arc(pos + Vector2(s * 0.5, 0), s * 0.6, PI - 0.9, PI + 0.9, 6, Color("#c0392b"), 1.0)


## Your robot, batting right-handed, seen from behind, standing on the left of the plate,
## facing it. The bat starts over the back shoulder and sweeps forward
## across the plate toward the pitcher.
func _draw_batter(c: Control) -> void:
	var feet := Vector2(232, 322)
	var swinging := _swing_t >= 0.0
	if Art.draw_into(c, "robot_back_swing" if swinging else "robot_back_ready", Rect2(feet.x - 50, feet.y - 120, 100, 120)):
		return
	# Bat angle (screen radians, 0 = pointing right across the plate).
	var a := deg_to_rad(-118.0)
	var hands := feet + Vector2(-2, -84)
	if swinging:
		var s := _swing_t / SWING_TIME
		if s < 0.16:
			var k := s / 0.16
			a = lerpf(deg_to_rad(-118.0), deg_to_rad(4.0), k)
			hands = hands.lerp(feet + Vector2(20, -56), k)
		elif s < 0.55:
			var k := (s - 0.16) / 0.39
			a = lerpf(deg_to_rad(4.0), deg_to_rad(-58.0), k)
			hands = (feet + Vector2(20, -56)).lerp(feet + Vector2(26, -86), k)
		else:
			var k := (s - 0.55) / 0.45
			a = lerpf(deg_to_rad(-58.0), deg_to_rad(-118.0), k * k)
			hands = (feet + Vector2(26, -86)).lerp(feet + Vector2(-2, -84), k * k)
	# Shadow and legs
	c.draw_set_transform(feet, 0.0, Vector2(1, 0.3))
	c.draw_circle(Vector2.ZERO, 26, Color(0, 0, 0, 0.25))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# PLACEHOLDER robot: piston legs on treads
	var steel := Color("#b0bec5")
	c.draw_rect(Rect2(feet.x - 13, feet.y - 34, 7, 32), Color("#78909c"))
	c.draw_rect(Rect2(feet.x + 6, feet.y - 34, 7, 32), Color("#78909c"))
	c.draw_rect(Rect2(feet.x - 19, feet.y - 8, 16, 10), Color("#37474f"))
	c.draw_rect(Rect2(feet.x + 3, feet.y - 8, 16, 10), Color("#37474f"))
	# Boxy torso with a jersey panel and a number
	var torso := Rect2(feet.x - 20, feet.y - 78, 40, 46)
	c.draw_rect(torso, steel)
	c.draw_rect(Rect2(torso.position.x + 4, torso.position.y + 6, 32, 30), Color("#c0392b"))
	c.draw_string(ThemeDB.fallback_font, Vector2(torso.position.x + 11, torso.position.y + 28), "01", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	c.draw_rect(torso, Color(0, 0, 0, 0.35), false, 2.0)
	for k in 3:
		c.draw_circle(torso.position + Vector2(6 + k * 14, 41), 1.5, Color("#546e7a"))   # rivets
	# Arms to the gripper, then the bat
	var shoulder_l := torso.position + Vector2(2, 6)
	var shoulder_r := torso.position + Vector2(38, 6)
	c.draw_line(shoulder_l, hands, Color("#90a4ae"), 6.0)
	c.draw_line(shoulder_r, hands, Color("#90a4ae"), 6.0)
	c.draw_circle(shoulder_l, 4.5, Color("#607d8b"))
	c.draw_circle(shoulder_r, 4.5, Color("#607d8b"))
	var tip := hands + Vector2.RIGHT.rotated(a) * 66.0
	c.draw_line(hands, tip, Color("#d7a35b"), 6.0)
	c.draw_circle(tip, 3.5, Color("#d7a35b"))
	c.draw_rect(Rect2(hands - Vector2(5, 5), Vector2(10, 10)), Color("#546e7a"))   # gripper
	# Square head from behind, with an antenna
	var head := feet + Vector2(0, -90)
	c.draw_rect(Rect2(head.x - 13, head.y - 12, 26, 22), steel.lightened(0.1))
	c.draw_rect(Rect2(head.x - 13, head.y - 12, 26, 22), Color(0, 0, 0, 0.35), false, 2.0)
	c.draw_rect(Rect2(head.x - 9, head.y - 4, 18, 3), Color("#78909c"))   # vent
	c.draw_line(Vector2(head.x + 6, head.y - 12), Vector2(head.x + 10, head.y - 24), Color("#78909c"), 2.0)
	c.draw_circle(Vector2(head.x + 10, head.y - 25), 3.0, Color("#e74c3c"))
	# Swing blur
	if swinging and _swing_t / SWING_TIME < 0.3:
		c.draw_arc(hands, 60.0, deg_to_rad(-110.0), a, 12, Color(1, 1, 1, 0.35), 4.0)
