class_name Dog
extends Node2D
## Ball Retriever Dog upgrade: runs to loose balls and brings them home.

signal fetched(pickup: Pickup)

const SPEED := 70.0

var home := Vector2(500, 70)
var pickups_root: Node2D
var _target: Pickup = null
var _wag := 0.0
var _facing_left := false


func _process(delta: float) -> void:
	_wag += delta * 12.0
	if _target == null or not is_instance_valid(_target):
		_target = _nearest()
	var goal := home if _target == null else _target.position
	var before := position
	position = position.move_toward(goal, SPEED * delta)
	if position.x != before.x:
		_facing_left = position.x < before.x
	if _target != null and _target.landed and position.distance_to(_target.position) < 4.0:
		fetched.emit(_target)
		_target = null
	z_index = int(position.y)
	queue_redraw()


func _nearest() -> Pickup:
	var best: Pickup = null
	var best_d := INF
	for p in pickups_root.get_children():
		if p is Pickup and p.landed:
			var d := position.distance_squared_to(p.position)
			if d < best_d:
				best_d = d
				best = p
	return best


func _draw() -> void:
	draw_circle(Vector2.ZERO, 5, Color(0, 0, 0, 0.25))
	if Art.draw_into(self, "dog", Rect2(-12, -20, 24, 20), _facing_left):
		return
	# PLACEHOLDER dog
	var d := -1.0 if _facing_left else 1.0
	draw_rect(Rect2(-7, -9, 14, 6), Color("#c68642"))
	draw_rect(Rect2(-6, -4, 2, 4), Color("#8d5524"))
	draw_rect(Rect2(4, -4, 2, 4), Color("#8d5524"))
	draw_rect(Rect2(d * 6 - 3, -14, 7, 6), Color("#c68642"))
	draw_circle(Vector2(d * 8, -12), 0.8, Color.BLACK)
	draw_line(Vector2(-d * 7, -8), Vector2(-d * 10, -11 + sin(_wag) * 2), Color("#8d5524"), 1.5)
