class_name Pickup
extends Node2D
## A loose ball in the yard. Arcs out from where it was hit, then waits
## to be collected by the player (or the dog).

var sport_id := "baseball"
var landed := false
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _t := 0.0
var _flight := 0.8
var _arc := 40.0
var _age := 0.0


func launch(from: Vector2, to: Vector2, arc: float = 40.0) -> void:
	_from = from
	_to = to
	_arc = arc
	_flight = clampf(from.distance_to(to) / 260.0, 0.35, 1.1)
	position = from


func _process(delta: float) -> void:
	_age += delta
	if not landed:
		_t = minf(1.0, _t + delta / _flight)
		position = _from.lerp(_to, _t)
		if _t >= 1.0:
			landed = true
	z_index = int(position.y)
	queue_redraw()


func _draw() -> void:
	var height := sin(_t * PI) * _arc if not landed else 0.0
	draw_circle(Vector2.ZERO, 2.5, Color(0, 0, 0, 0.25))
	var key := "ball_%s" % sport_id
	if Art.draw_into(self, key, Rect2(-4, -4 - height, 8, 8)):
		return
	# PLACEHOLDER ball
	var col := Color.WHITE if sport_id == "baseball" else Color("#f5f5f5")
	draw_circle(Vector2(0, -2 - height), 3.0, col)
	if sport_id == "baseball":
		draw_arc(Vector2(-2, -2 - height), 2.0, -0.8, 0.8, 6, Color("#c0392b"), 0.6)
		draw_arc(Vector2(2, -2 - height), 2.0, PI - 0.8, PI + 0.8, 6, Color("#c0392b"), 0.6)
	if landed and int(_age * 3) % 2 == 0:
		draw_arc(Vector2(0, -2), 5.0, 0, TAU, 12, Color(1, 1, 0.6, 0.5), 0.8)
