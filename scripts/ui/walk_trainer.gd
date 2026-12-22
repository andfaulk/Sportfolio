class_name WalkTrainer
extends PanelContainer
## Gait Trainer minigame: a side view of a clumsy robot learning to walk.
## A/D lean, Space steps. Floor, then a balance beam, then stairs. Tip too far
## and you faceplant, then restart at the last checkpoint. The physics live in
## WalkSim; movement upgrades (Gyro, Leg Actuators, Balance Model) calm it down.

signal earned(amount: float, global_pos: Vector2)
signal closed

const VIEW := Vector2(600, 300)
const PX := 70.0                 # pixels per meter
const GROUND_Y := 236.0
const STAIR_RISE := 12.0         # pixels per stair
const ROBOT_SCALE := 2.2
const CHECKPOINT_BITS := 4.0
const FINISH_BITS := 12.0

var sim := WalkSim.new()
var _view: Control
var _result: Label
var _info: Label
var _t := 0.0
var _cam := 0.0
var _warned := false             # "wobbling!" warning shown for this wobble
var _result_t := 0.0
## DEBUG: balance and step automatically (demo view=walk auto). Never set in play.
var auto_play := false


func _ready() -> void:
	custom_minimum_size = Vector2(VIEW.x + 32, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var title := UiKit.label("GAIT TRAINER", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var help := UiKit.label("A / D to lean.  Space to step.  Esc to leave.")
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.modulate = Color(1, 1, 1, 0.7)
	v.add_child(help)
	_view = Control.new()
	_view.custom_minimum_size = VIEW
	_view.clip_contents = true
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
	sim = WalkSim.new()
	_sync_upgrades()
	_cam = 0.0
	_result.text = ""
	_show_result("Lean forward, then step. Don't fall over.", Color(1, 1, 1, 0.85))


func close() -> void:
	visible = false
	closed.emit()


func _sync_upgrades() -> void:
	var st := Game.state
	sim.gyro = int(st.upgrade_level("gyro"))
	sim.stride_lvl = int(st.upgrade_level("stride"))
	sim.balance = int(st.upgrade_level("balance"))


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("swing"):
		_step()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_sync_upgrades()   # buying an upgrade mid-walk takes effect right away
	var lean := Input.get_axis("move_left", "move_right")
	if auto_play:
		lean = clampf(-(1.5 * sim.tilt + 0.8 * sim.vel), -1.0, 1.0)
		if absf(sim.tilt) < 0.15 and absf(sim.vel) < 0.5:
			_step()
	match sim.update(delta, lean):
		"fell":
			Game.state.stats.falls = int(Game.state.stats.get("falls", 0)) + 1
			Game.state.check_achievements()
			Sfx.play("fall", 0.1)
			_show_result("Faceplant!", Color("#e74c3c"))
			Juice.shake(_view, 7.0)
		"up":
			Sfx.play("click")
			_show_result("Back to the checkpoint. Try again!", Color(1, 1, 1, 0.85))
	# Warn once per wobble when you're close to tipping over.
	var danger := absf(sim.tilt) / sim.limit()
	if sim.fallen <= 0.0 and danger > 0.75 and not _warned:
		_warned = true
		Sfx.play("stumble", 0.15)
	elif danger < 0.5:
		_warned = false
	_cam = lerpf(_cam, sim.x * PX - VIEW.x * 0.35, minf(1.0, delta * 4.0))
	var seg := sim.segment()
	_info.text = "%s  ·  %d%% of the course  ·  Mobility Lv %d" % [seg.name, int(100.0 * sim.x / WalkSim.total_len()), Game.state.skill("walking")]
	_view.queue_redraw()


func _step() -> void:
	var r := sim.step()
	if not r.ok:
		if r.why != "wait" and r.why != "down":
			_show_result(r.why, Color("#ffcc80"))
			Sfx.play("deny")
		return
	Sfx.play("step", 0.15)
	_earn(float(r.bits))
	match String(r.event):
		"checkpoint":
			_earn(CHECKPOINT_BITS)
			Sfx.play("checkpoint")
			_show_result("Checkpoint: %s" % sim.segment().name, Color("#2ecc71"))
			Juice.burst(UiKit.fx_layer, _robot_global(), Color("#2ecc71"), 10, 50.0)
		"finish":
			_earn(FINISH_BITS)
			var st := Game.state
			st.stats.walk_finishes = int(st.stats.get("walk_finishes", 0)) + 1
			st.check_achievements()
			Sfx.play("checkpoint")
			Sfx.play("achievement")
			_show_result("FINISHED! You walked the whole course!", Color("#f1c40f"))
			Juice.burst(UiKit.fx_layer, _view.get_global_rect().get_center(), Color("#f1c40f"), 18, 90.0)
			_cam = -VIEW.x * 0.35


func _earn(base: float) -> void:
	var gained := Game.state.manual_practice("walking", base)
	earned.emit(gained, _robot_global() + Vector2(0, -80))


func _show_result(text: String, color: Color) -> void:
	_result.text = text
	_result.add_theme_color_override("font_color", color)
	Juice.pop(_result, 0.2)


func _robot_global() -> Vector2:
	return _view.get_global_transform() * _feet_at(sim.x)


## Height of the ground at course position m (stairs climb).
func _ground_y(m: float) -> float:
	var stairs := WalkSim.COURSE.size() - 1
	var start := WalkSim.segment_start(stairs)
	if m < start:
		return GROUND_Y
	var step_len := 0.5
	var n := floorf(minf(m - start, float(WalkSim.COURSE[stairs].len)) / step_len) + 1.0
	return GROUND_Y - n * STAIR_RISE


func _feet_at(m: float) -> Vector2:
	return Vector2(m * PX - _cam, _ground_y(m))


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw_view() -> void:
	var c := _view
	_draw_room(c)
	_draw_course(c)
	var tilt := sim.tilt
	var feet := _feet_at(sim.x)
	if sim.fallen > 0.0:
		# Lie flat, a little bounce on impact
		var k := clampf((WalkSim.FALL_TIME - sim.fallen) / 0.25, 0.0, 1.0)
		tilt = signf(sim.tilt) * lerpf(1.0, PI * 0.5, k)
	RobotArt.draw_side(c, feet, ROBOT_SCALE, _t, tilt, sim.leg_phase)
	if sim.fallen > 0.0:
		for i in 3:
			var a := _t * 5.0 + i * TAU / 3.0
			c.draw_circle(feet + Vector2(signf(sim.tilt) * 60.0, -14) + Vector2(cos(a), sin(a) * 0.4) * 14.0, 2.5, Color("#fff59d"))
	_draw_hud(c)


func _draw_room(c: Control) -> void:
	# Lab wall with panel seams that scroll slower than the floor (parallax)
	c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color("#263845"))
	var off := fposmod(-_cam * 0.4, 120.0)
	for i in range(-1, 7):
		var x := off + i * 120.0
		c.draw_line(Vector2(x, 0), Vector2(x, GROUND_Y), Color("#1e2d38"), 2.0)
		c.draw_rect(Rect2(x + 30, 50, 50, 30), Color("#1b2833"))
		c.draw_rect(Rect2(x + 34, 54, 42, 22), Color(0.3, 0.9, 1.0, 0.12 + 0.05 * sin(_t * 2.0 + i)))
	c.draw_rect(Rect2(0, 0, VIEW.x, 14), Color("#1b2833"))
	# Floor
	c.draw_rect(Rect2(0, GROUND_Y, VIEW.x, VIEW.y - GROUND_Y), Color("#455a64"))
	var foff := fposmod(-_cam, 40.0)
	for i in range(-1, 17):
		c.draw_line(Vector2(foff + i * 40.0, GROUND_Y), Vector2(foff + i * 40.0 - 20, VIEW.y), Color("#3d5059"), 1.0)


func _draw_course(c: Control) -> void:
	var beam := 1
	var b0 := WalkSim.segment_start(beam) * PX - _cam
	var b1 := WalkSim.segment_start(beam + 1) * PX - _cam
	# Balance beam: a narrow plank over a foam pit
	c.draw_rect(Rect2(b0, GROUND_Y, b1 - b0, VIEW.y - GROUND_Y), Color("#1b2833"))
	for i in int((b1 - b0) / 18.0):
		var px := b0 + 6 + i * 18.0
		c.draw_rect(Rect2(px, GROUND_Y + 22 + (i % 2) * 6, 14, 12), Color("#5c6bc0") if i % 3 else Color("#ef5350"))
	c.draw_rect(Rect2(b0, GROUND_Y, b1 - b0, 6), Color("#d7a86e"))
	c.draw_rect(Rect2(b0, GROUND_Y + 6, b1 - b0, 2), Color("#8d6e63"))
	for px in [b0 + 10, b1 - 14]:
		c.draw_rect(Rect2(px, GROUND_Y + 8, 4, 30), Color("#8d6e63"))
	# Stairs
	var stairs := WalkSim.COURSE.size() - 1
	var s0 := WalkSim.segment_start(stairs)
	var slen := float(WalkSim.COURSE[stairs].len)
	var n := int(slen / 0.5)
	for i in n:
		var x0 := (s0 + i * 0.5) * PX - _cam
		var top := GROUND_Y - (i + 1) * STAIR_RISE
		c.draw_rect(Rect2(x0, top, (n - i) * 0.5 * PX + 400.0, STAIR_RISE), Color("#607d8b"))
		c.draw_line(Vector2(x0, top), Vector2(x0 + (n - i) * 0.5 * PX + 400.0, top), Color("#90a4ae"), 2.0)
	# Checkpoint flags and the finish line
	for i in range(1, WalkSim.COURSE.size()):
		var m := WalkSim.segment_start(i)
		_draw_flag(c, Vector2(m * PX - _cam, _ground_y(m - 0.01)), Color("#2ecc71"), sim.checkpoint >= m)
	var end := WalkSim.total_len()
	var fx := end * PX - _cam
	var fy := _ground_y(end)
	for k in 6:
		c.draw_rect(Rect2(fx, fy - 60 + k * 10, 6, 10), Color.WHITE if k % 2 == 0 else Color("#212121"))
	_draw_flag(c, Vector2(fx, fy), Color("#f1c40f"), false)


func _draw_flag(c: Control, at: Vector2, col: Color, reached: bool) -> void:
	c.draw_line(at, at + Vector2(0, -56), Color("#cfd8dc"), 2.0)
	var wave := sin(_t * 4.0 + at.x * 0.05) * 3.0
	var pts := PackedVector2Array([at + Vector2(1, -56), at + Vector2(24, -50 + wave), at + Vector2(1, -42)])
	c.draw_colored_polygon(pts, col if reached else col.darkened(0.45))


func _draw_hud(c: Control) -> void:
	# Course progress bar with checkpoint ticks
	var bar := Rect2(16, 16, VIEW.x - 32, 8)
	c.draw_rect(bar, Color(0, 0, 0, 0.45))
	var total := WalkSim.total_len()
	c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * sim.x / total, bar.size.y)), Color("#4dd0e1"))
	for i in range(1, WalkSim.COURSE.size()):
		var tx := bar.position.x + bar.size.x * WalkSim.segment_start(i) / total
		c.draw_line(Vector2(tx, 12), Vector2(tx, 28), Color("#2ecc71"), 2.0)
	# Tilt gauge: a needle in a half dial; red zone is where you fall
	var center := Vector2(VIEW.x - 64, 86)
	var r := 40.0
	var lim := sim.limit()
	var span := PI * 0.5   # dial covers -90..+90 degrees of needle travel
	c.draw_arc(center, r, PI, TAU, 32, Color(0, 0, 0, 0.5), 10.0)
	var safe := clampf(lim / 1.5, 0.05, 1.0) * span
	c.draw_arc(center, r, -PI * 0.5 - safe, -PI * 0.5 + safe, 24, Color("#2ecc71"), 10.0)
	c.draw_arc(center, r, -PI * 0.5 - safe * 0.75, -PI * 0.5 + safe * 0.75, 24, Color("#a5d6a7"), 10.0)
	var shown := clampf(sim.tilt / 1.5, -1.0, 1.0) * span
	var danger := absf(sim.tilt) / lim
	var needle := Color("#e74c3c") if danger > 0.75 else Color.WHITE
	c.draw_line(center, center + Vector2.from_angle(-PI * 0.5 + shown) * (r + 6), needle, 3.0)
	c.draw_circle(center, 4, needle)
	var lbl := "TILT"
	c.draw_string(get_theme_default_font(), center + Vector2(-14, 18), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.7))
	# Lean input arrow under the robot, so you can see the motors lag behind you
	var feet := _feet_at(sim.x)
	if sim.fallen <= 0.0 and absf(sim.lean) > 0.05:
		var a := feet + Vector2(0, 16)
		c.draw_line(a, a + Vector2(sim.lean * 30.0, 0), Color(0.3, 0.9, 1.0, 0.8), 3.0)
