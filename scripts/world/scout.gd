class_name Scout
extends Node2D
## Talent scout random event (our golden cookie). Wanders in, waits a while,
## leaves. Walk into them to claim a reward.

const LIFETIME := 20.0

var _age := 0.0
var _target := Vector2.ZERO


func _ready() -> void:
	_target = position + Vector2(randf_range(-60, 60), randf_range(-30, 30))


func expired() -> bool:
	return _age >= LIFETIME


func _process(delta: float) -> void:
	_age += delta
	position = position.move_toward(_target, 12.0 * delta)
	z_index = int(position.y)
	modulate.a = clampf((LIFETIME - _age) / 3.0, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 6, Color(0, 0, 0, 0.25))
	var pulse := 1.0 + sin(_age * 6.0) * 0.15
	if not Art.draw_into(self, "scout", Rect2(-16, -32, 32, 32)):
		# PLACEHOLDER scout: trench coat, clipboard, sunglasses
		draw_rect(Rect2(-6, -8, 4, 8), Color("#3d3d3d"))
		draw_rect(Rect2(2, -8, 4, 8), Color("#3d3d3d"))
		draw_rect(Rect2(-7, -21, 14, 14), Color("#b08d57"))
		draw_rect(Rect2(5, -17, 5, 7), Color("#ecf0f1"))
		draw_circle(Vector2(0, -26), 5, Color("#e0ac69"))
		draw_rect(Rect2(-4, -28, 8, 2), Color.BLACK)
		draw_rect(Rect2(-7, -33, 14, 3), Color("#5d4037"))
	# "!" bubble
	draw_circle(Vector2(0, -44), 6 * pulse, Color("#f1c40f"))
	draw_rect(Rect2(-1, -48, 2, 5), Color.BLACK)
	draw_rect(Rect2(-1, -42, 2, 2), Color.BLACK)
