class_name Juice
extends RefCounted
## Feedback helpers. Design rule: every interaction gets visible feedback
## and a sound hook. Nothing should feel abrupt or silent.

## Quick scale pop (purchases, presses, counters ticking up).
static func pop(c: CanvasItem, strength: float = 0.12) -> void:
	if c == null or not is_instance_valid(c):
		return
	if c is Control:
		(c as Control).pivot_offset = (c as Control).size * 0.5
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * (1.0 + strength), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Horizontal shake (denied clicks: locked, unaffordable).
static func shake(c: CanvasItem, amount: float = 6.0) -> void:
	if c == null or not is_instance_valid(c) or c.has_meta("shaking"):
		return
	c.set_meta("shaking", true)
	var base: Vector2 = c.position
	var tw := c.create_tween()
	for i in 4:
		var dx := amount * (1.0 - i * 0.25) * (1.0 if i % 2 == 0 else -1.0)
		tw.tween_property(c, "position", base + Vector2(dx, 0), 0.04)
	tw.tween_property(c, "position", base, 0.04)
	tw.tween_callback(func(): c.remove_meta("shaking"))


## Red/green tint flash on a control.
static func flash(c: CanvasItem, color: Color = Color(1.6, 1.6, 1.2)) -> void:
	if c == null or not is_instance_valid(c):
		return
	var tw := c.create_tween()
	c.modulate = color
	tw.tween_property(c, "modulate", Color.WHITE, 0.35)


## Floating text that rises and fades, in screen space, on the given layer.
static func float_text(layer: Control, global_pos: Vector2, text: String, color: Color = Color.WHITE, size: int = 18) -> void:
	if layer == null or not is_instance_valid(layer):
		return
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	layer.add_child(l)
	l.reset_size()
	l.global_position = global_pos - Vector2(l.size.x * 0.5, l.size.y)
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2.ONE * 0.6
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "global_position:y", l.global_position.y - 46, 0.9).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.5)
	tw.tween_callback(l.queue_free)


## Particle-ish burst of little squares (tree nodes, level ups, retirements).
static func burst(layer: Control, global_pos: Vector2, color: Color = UiKit.ACCENT, count: int = 14, radius: float = 60.0) -> void:
	if layer == null or not is_instance_valid(layer):
		return
	for i in count:
		var r := ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.color = color.lightened(randf() * 0.4)
		var s := randf_range(3.0, 7.0)
		r.size = Vector2(s, s)
		layer.add_child(r)
		r.global_position = global_pos
		var dir := Vector2.RIGHT.rotated(TAU * i / count + randf() * 0.4)
		var tw := r.create_tween()
		tw.tween_property(r, "global_position", global_pos + dir * radius * randf_range(0.6, 1.2), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(r, "modulate:a", 0.0, 0.45).set_delay(0.15)
		tw.parallel().tween_property(r, "rotation", randf_range(-3, 3), 0.45)
		tw.tween_callback(r.queue_free)


## Full-screen color flash (climbs, retirements, scouts).
static func screen_flash(layer: Control, color: Color = Color(1, 1, 0.8, 0.35), time: float = 0.4) -> void:
	if layer == null or not is_instance_valid(layer):
		return
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = color
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "modulate:a", 0.0, time)
	tw.tween_callback(r.queue_free)


## Slide-and-fade in for panels and modals.
static func appear(c: Control, from_scale: float = 0.85) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * from_scale
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(c, "modulate:a", 1.0, 0.12)
