class_name Backyard
extends Node2D
## The walkable backyard: one station per sport, loose balls to collect,
## talent scouts to chase, and (later) a retriever dog.

signal station_used(sport_id: String)
signal station_near(sport_id: String)   # "" when not near any station
signal scout_claimed(text: String)
signal pickup_collected

const WORLD_SIZE := Vector2(560, 416)   # extra 16px so the news ticker never covers the curling sheet
const MAX_PICKUPS := 40
const SCOUT_FIRST := 45.0
const SCOUT_MIN := 120.0
const SCOUT_MAX := 240.0

## Station layout. Art keys: station_<id>, station_<id>_locked.
const STATIONS := {
	"baseball": {"label": "Batting Cage", "rect": Rect2(28, 130, 120, 78), "art": "batting_cage"},
	"golf": {"label": "Putting Green", "rect": Rect2(360, 112, 150, 92), "art": "putting_green"},
	"curling": {"label": "Curling Sheet", "rect": Rect2(150, 316, 320, 56), "art": "curling_sheet"},
}

var player: Player
var pickups_root: Node2D
var fx_root: Node2D
var camera: Camera2D
var dog: Dog = null
var _scout: Scout = null
var _scout_timer := SCOUT_FIRST
var _near := ""
var _t := 0.0


func _ready() -> void:
	pickups_root = Node2D.new()
	add_child(pickups_root)
	player = Player.new()
	player.position = Vector2(260, 240)
	add_child(player)
	fx_root = Node2D.new()
	fx_root.z_index = 1000
	add_child(fx_root)
	camera = Camera2D.new()
	camera.zoom = Vector2(2, 2)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(WORLD_SIZE.x)
	camera.limit_bottom = int(WORLD_SIZE.y)
	camera.position_smoothing_enabled = true
	player.add_child(camera)


func _process(delta: float) -> void:
	_t += delta
	var st := Game.state
	# Station proximity
	var near := ""
	for sid in STATIONS:
		var r: Rect2 = STATIONS[sid].rect
		if r.grow(14).has_point(player.position):
			near = sid
	if near != _near:
		_near = near
		station_near.emit(near)
	if near != "" and Input.is_action_just_pressed("interact") and not player.frozen:
		station_used.emit(near)

	# Pickups
	for p in pickups_root.get_children():
		if p is Pickup and p.landed and p.position.distance_to(player.position) < 12.0:
			_collect(p)

	# Retriever dog
	if st.auto_collect() and dog == null:
		dog = Dog.new()
		dog.position = Vector2(500, 70)
		dog.pickups_root = pickups_root
		dog.fetched.connect(_collect)
		add_child(dog)

	# Talent scout
	if _scout != null and (not is_instance_valid(_scout) or _scout.expired()):
		if is_instance_valid(_scout):
			_scout.queue_free()
		_scout = null
	if _scout == null:
		_scout_timer -= delta
		if _scout_timer <= 0.0:
			_spawn_scout()
	elif _scout.position.distance_to(player.position) < 16.0:
		var text := st.claim_scout()
		float_text(_scout.position + Vector2(0, -40), text, Color("#f1c40f"))
		scout_claimed.emit(text)
		_scout.queue_free()
		_scout = null
	queue_redraw()


func _spawn_scout() -> void:
	_scout_timer = randf_range(SCOUT_MIN, SCOUT_MAX)
	_scout = Scout.new()
	_scout.position = Vector2(randf_range(60, WORLD_SIZE.x - 60), randf_range(100, WORLD_SIZE.y - 110))
	add_child(_scout)


func _collect(p: Pickup) -> void:
	if not is_instance_valid(p) or p.is_queued_for_deletion():
		return
	var r := Game.state.collect_pickup(p.sport_id)
	float_text(p.position + Vector2(0, -10), "+%s %s  +$%s" % [Num.fmt(r.reps), Game.defs.sport_by_id[p.sport_id].rep_noun, Num.fmt(r.money)], Color("#ecf0f1"))
	p.queue_free()
	pickup_collected.emit()


## Launch a ball from a station into the yard.
func spawn_ball(sport_id: String, power: float = 1.0) -> void:
	if pickups_root.get_child_count() >= MAX_PICKUPS:
		return
	var r: Rect2 = STATIONS[sport_id].rect
	var from := r.get_center()
	var dist := randf_range(70, 180) * power
	var angle := randf_range(-0.7, 0.7)
	var dir := Vector2.RIGHT.rotated(angle) if sport_id == "baseball" else Vector2.LEFT.rotated(angle)
	var to := (from + dir * dist).clamp(Vector2(20, 80), WORLD_SIZE - Vector2(20, 20))
	var p := Pickup.new()
	p.sport_id = sport_id
	p.launch(from, to, 30.0 + 30.0 * power)
	pickups_root.add_child(p)


func float_text(pos: Vector2, text: String, color: Color = Color.WHITE) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	l.position = pos - Vector2(l.get_minimum_size().x * 0.5, 0)
	fx_root.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y - 24, 1.2)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.2).set_delay(0.4)
	tw.tween_callback(l.queue_free)


func near_station() -> String:
	return _near


func station_center(sid: String) -> Vector2:
	return (STATIONS[sid].rect as Rect2).get_center()


# ===========================================================================
# Drawing (all placeholders unless art exists; see assets/ASSET_LIST.md)
# ===========================================================================

func _draw() -> void:
	var full := Rect2(Vector2.ZERO, WORLD_SIZE)
	if not Art.draw_into(self, "bg_backyard", full):
		_draw_lawn(full)
	_draw_house()
	for sid in STATIONS:
		_draw_station(sid)
	if _near != "":
		var r: Rect2 = STATIONS[_near].rect
		draw_rect(r.grow(3), Color(1, 1, 1, 0.5 + 0.3 * sin(_t * 5.0)), false, 1.0)


func _draw_lawn(full: Rect2) -> void:
	draw_rect(full, Color("#5a9e4b"))
	for i in range(0, int(WORLD_SIZE.x), 40):
		draw_rect(Rect2(i, 56, 20, WORLD_SIZE.y - 56), Color("#62a853"))
	# Back fence
	draw_rect(Rect2(0, 44, WORLD_SIZE.x, 14), Color("#a1887f"))
	for i in range(0, int(WORLD_SIZE.x), 10):
		draw_rect(Rect2(i + 1, 40, 8, 18), Color("#bcaaa4"))
	# Sky strip
	draw_rect(Rect2(0, 0, WORLD_SIZE.x, 40), Color("#87ceeb"))


func _draw_house() -> void:
	var r := Rect2(14, 4, 130, 84)
	if Art.draw_into(self, "house", r):
		return
	draw_rect(Rect2(r.position.x, r.position.y + 30, r.size.x, r.size.y - 30), Color("#d7ccc8"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(r.position.x - 6, r.position.y + 32), Vector2(r.get_center().x, r.position.y),
		Vector2(r.end.x + 6, r.position.y + 32)]), Color("#8e3b2e"))
	draw_rect(Rect2(r.position.x + 56, r.end.y - 30, 18, 30), Color("#6d4c41"))
	draw_rect(Rect2(r.position.x + 16, r.position.y + 44, 22, 16), Color("#bbdefb"))
	draw_rect(Rect2(r.position.x + 92, r.position.y + 44, 22, 16), Color("#bbdefb"))


func _draw_station(sid: String) -> void:
	var info: Dictionary = STATIONS[sid]
	var r: Rect2 = info.rect
	var unlocked: bool = Game.state.sports[sid].unlocked
	var key := "station_%s" % info.art + ("" if unlocked else "_locked")
	if not Art.draw_into(self, key, r):
		match sid:
			"baseball": _draw_cage(r)
			"golf": _draw_green(r)
			"curling": _draw_sheet(r)
		if not unlocked:
			draw_rect(r, Color(0.1, 0.1, 0.1, 0.55))
	if not unlocked:
		_draw_sign(r.get_center(), "FOR SALE")
	var font := ThemeDB.fallback_font
	var label: String = info.label
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	draw_string_outline(font, Vector2(r.get_center().x - w * 0.5, r.position.y - 3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, Color.BLACK)
	draw_string(font, Vector2(r.get_center().x - w * 0.5, r.position.y - 3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)


func _draw_sign(center: Vector2, text: String) -> void:
	draw_rect(Rect2(center.x - 1, center.y - 4, 2, 14), Color("#5d4037"))
	draw_rect(Rect2(center.x - 22, center.y - 14, 44, 12), Color("#fff3e0"))
	draw_rect(Rect2(center.x - 22, center.y - 14, 44, 12), Color("#c62828"), false, 1.0)
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
	draw_string(font, Vector2(center.x - w * 0.5, center.y - 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("#c62828"))


func _draw_cage(r: Rect2) -> void:
	draw_rect(r, Color("#8d6e63"))
	draw_rect(r.grow(-4), Color("#a1887f"))
	for x in range(int(r.position.x), int(r.end.x), 6):
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(0.15, 0.15, 0.15, 0.35), 1.0)
	for y in range(int(r.position.y), int(r.end.y), 6):
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0.15, 0.15, 0.15, 0.35), 1.0)
	draw_rect(r, Color("#263238"), false, 2.0)
	# Home plate and pitching machine
	var c := r.get_center()
	draw_colored_polygon(PackedVector2Array([c + Vector2(30, -4), c + Vector2(38, -4), c + Vector2(38, 4), c + Vector2(34, 7), c + Vector2(30, 4)]), Color.WHITE)
	draw_rect(Rect2(r.position.x + 8, c.y - 8, 14, 16), Color("#607d8b"))
	draw_circle(Vector2(r.position.x + 22, c.y - 2), 3, Color("#37474f"))


func _draw_green(r: Rect2) -> void:
	var c := r.get_center()
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * r.size.x * 0.5, sin(a) * r.size.y * 0.5))
	draw_colored_polygon(pts, Color("#7cc96a"))
	pts.append(pts[0])
	draw_polyline(pts, Color("#4e8f3e"), 1.5)
	draw_circle(c + Vector2(30, 6), 3, Color.BLACK)
	draw_line(c + Vector2(30, 6), c + Vector2(30, -22), Color.WHITE, 1.0)
	draw_colored_polygon(PackedVector2Array([c + Vector2(30, -22), c + Vector2(42, -18), c + Vector2(30, -14)]), Color("#e53935"))


func _draw_sheet(r: Rect2) -> void:
	draw_rect(r, Color("#e3f2fd"))
	draw_rect(r, Color("#90caf9"), false, 2.0)
	var house := Vector2(r.end.x - 34, r.get_center().y)
	draw_circle(house, 22, Color("#1e88e5"))
	draw_circle(house, 15, Color.WHITE)
	draw_circle(house, 9, Color("#e53935"))
	draw_circle(house, 3, Color.WHITE)
	draw_line(Vector2(r.position.x + 40, r.position.y), Vector2(r.position.x + 40, r.end.y), Color("#e53935"), 1.0)
	draw_circle(Vector2(r.position.x + 70, r.get_center().y), 5, Color("#78909c"))
	draw_rect(Rect2(r.position.x + 67, r.get_center().y - 8, 6, 3), Color("#f1c40f"))
