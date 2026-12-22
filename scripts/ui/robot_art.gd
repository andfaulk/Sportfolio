class_name RobotArt
extends RefCounted
## Code-drawn placeholder robot, shared by the lab and the minigames.
## Real art (robot_idle, robot_side_*) replaces it automatically: see
## assets/ASSET_LIST.md.

const BODY := Color("#b0bec5")
const ACCENT := Color("#c0392b")
const DARK := Color("#37474f")


## Front view, standing on `feet`. s = pixels per robot unit (1 unit ~ 1 px at
## 32 px tall). hop lifts it; happy turns the eye gold.
static func draw_front(c: CanvasItem, feet: Vector2, s: float, t: float, hop: float = 0.0, happy: bool = false) -> void:
	var rect := Rect2(feet + Vector2(-16, -32 - hop) * s, Vector2(32, 32) * s)
	if Art.draw_into(c, "robot_idle", rect):
		return
	var hover := sin(t * 3.0) * 1.0
	var o := feet + Vector2(0, -hop) * s
	c.draw_set_transform(feet, 0.0, Vector2(1, 0.3))
	c.draw_circle(Vector2.ZERO, 9 * s, Color(0, 0, 0, 0.25))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_r(c, o, s, Rect2(-8, -5, 16, 5), DARK)                              # treads
	_r(c, o, s, Rect2(-7, -4, 2, 3), Color("#546e7a"))
	_r(c, o, s, Rect2(5, -4, 2, 3), Color("#546e7a"))
	var by := -19 + hover * 0.3
	_r(c, o, s, Rect2(-8, by, 16, 14), BODY)                             # body
	_r(c, o, s, Rect2(-8, by + 4, 16, 4), ACCENT)                        # jersey stripe
	_r(c, o, s, Rect2(-11, by + 2, 3, 8), BODY.darkened(0.2))            # arms
	_r(c, o, s, Rect2(8, by + 2, 3, 8), BODY.darkened(0.2))
	var hy := -29 + hover
	_r(c, o, s, Rect2(-7, hy, 14, 10), BODY.lightened(0.15))             # head
	_r(c, o, s, Rect2(-5, hy + 3, 10, 4), Color("#263238"))              # visor
	var eye := Color(1.0, 0.9, 0.3) if happy else Color(0.3, 0.9, 1.0, 0.6 + 0.4 * sin(t * 4.0))
	_r(c, o, s, Rect2(-4, hy + 4, 3, 2), eye)
	_r(c, o, s, Rect2(1, hy + 4, 3, 2), eye)
	c.draw_line(o + Vector2(0, hy) * s, o + Vector2(0, hy - 4) * s, Color("#78909c"), maxf(1.0, s))
	var blink := Color("#e74c3c") if int(t * 2.0) % 2 == 0 else Color("#7f1d1d")
	c.draw_circle(o + Vector2(0, hy - 5) * s, 1.6 * s, blink)


## Side view facing right, pivoting on its feet by `tilt` radians (+ = leaning
## forward). leg_phase 0..1 swings the legs. fallen > 0 lays it down.
static func draw_side(c: CanvasItem, feet: Vector2, s: float, t: float, tilt: float, leg_phase: float) -> void:
	c.draw_set_transform(feet, 0.0, Vector2(1, 0.3))
	c.draw_circle(Vector2.ZERO, 10 * s, Color(0, 0, 0, 0.25))
	c.draw_set_transform(feet, tilt, Vector2.ONE * s)
	if Art.has("robot_side"):
		c.draw_texture_rect(Art.tex("robot_side"), Rect2(-16, -40, 32, 40), false)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# Legs: two pistons swinging opposite each other
	var swing := sin(leg_phase * PI) * 5.0
	c.draw_line(Vector2(0, -14), Vector2(-swing, 0), Color("#78909c"), 3.0)
	c.draw_line(Vector2(0, -14), Vector2(swing, 0), Color("#90a4ae"), 3.0)
	c.draw_rect(Rect2(-swing - 3, -1, 6, 2), DARK)
	c.draw_rect(Rect2(swing - 3, -1, 6, 2), DARK)
	# Top-heavy body and head
	c.draw_rect(Rect2(-6, -30, 12, 16), BODY)
	c.draw_rect(Rect2(-6, -26, 12, 4), ACCENT)
	c.draw_rect(Rect2(-6, -30, 12, 16), Color(0, 0, 0, 0.3), false, 1.0)
	c.draw_rect(Rect2(-5, -40, 11, 9), BODY.lightened(0.15))
	c.draw_rect(Rect2(2, -37, 4, 3), Color(0.3, 0.9, 1.0))
	c.draw_line(Vector2(-1, -40), Vector2(-3, -45), Color("#78909c"), 1.0)
	c.draw_circle(Vector2(-3, -46), 1.4, Color("#e74c3c") if int(t * 2.0) % 2 == 0 else Color("#7f1d1d"))
	# Flailing arm: swings with the tilt, which sells the clumsiness
	c.draw_line(Vector2(0, -26), Vector2(6 + tilt * 10.0, -18 - tilt * 14.0), BODY.darkened(0.25), 2.5)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _r(c: CanvasItem, o: Vector2, s: float, r: Rect2, col: Color) -> void:
	c.draw_rect(Rect2(o + r.position * s, r.size * s), col)
