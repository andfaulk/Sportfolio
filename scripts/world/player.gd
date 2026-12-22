class_name Player
extends Node2D
## The athlete. Walks around the backyard with WASD / arrow keys.

const SPEED := 110.0
const SIZE := Vector2(14, 22)

var bounds := Rect2(8, 60, 544, 332)
var facing_left := false
var jersey := Color("#c0392b")
var frozen := false
var _walk_t := 0.0
var _moving := false


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if not frozen:
		dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_moving = dir != Vector2.ZERO
	if _moving:
		position += dir * SPEED * delta
		position = position.clamp(bounds.position, bounds.end)
		if dir.x != 0.0:
			facing_left = dir.x < 0.0
		_walk_t += delta * 10.0
	else:
		_walk_t = 0.0
	z_index = int(position.y)
	queue_redraw()


func _draw() -> void:
	var bob := absf(sin(_walk_t)) * 1.5 if _moving else 0.0
	# Shadow
	draw_circle(Vector2(0, 0), 6, Color(0, 0, 0, 0.25))
	var frame := (int(_walk_t / PI) % 2) if _moving else 0
	var key := "player_walk_%d" % frame if _moving else "player_idle"
	var rect := Rect2(Vector2(-16, -32 - bob), Vector2(32, 32))
	if Art.draw_into(self, key, rect, facing_left):
		return
	# --- PLACEHOLDER athlete (replace with player_idle / player_walk_0/1) ---
	var leg := sin(_walk_t) * 3.0 if _moving else 0.0
	draw_rect(Rect2(-5 + leg, -8, 4, 8), Color("#2c3e50"))
	draw_rect(Rect2(1 - leg, -8, 4, 8), Color("#2c3e50"))
	draw_rect(Rect2(-7, -20 - bob, 14, 13), jersey)
	draw_rect(Rect2(-7, -20 - bob, 14, 13), Color(0, 0, 0, 0.35), false, 1.0)
	draw_circle(Vector2(0, -25 - bob), 5, Color("#f1c27d"))
	var cap_dir := -1.0 if facing_left else 1.0
	draw_rect(Rect2(-5, -31 - bob, 10, 3), jersey.darkened(0.3))
	draw_rect(Rect2(cap_dir * 3 - 2, -29 - bob, 4 * cap_dir, 2), jersey.darkened(0.3))
	draw_circle(Vector2(cap_dir * 2, -25 - bob), 0.8, Color.BLACK)
