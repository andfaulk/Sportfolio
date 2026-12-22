class_name LegacyTreeView
extends Control
## Pannable, zoomable Legacy Tree (Path of Exile style passive tree).
## Drag to pan, mouse wheel to zoom, click a glowing node to buy it.

const RADIUS := {"start": 24.0, "keystone": 21.0, "root": 18.0, "small": 13.0}
const COL_OWNED := Color("#f1c40f")
const COL_AVAILABLE := Color("#2ecc71")
const COL_REACHABLE := Color("#5d8aa8")
const COL_LOCKED := Color("#3a4350")

var zoom := 1.0
var pan := Vector2.ZERO
var _dragging := false
var _drag_moved := 0.0
var _hover := ""
var _t := 0.0
var _anim: Dictionary = {}    # node id -> {"kind": "pop"/"shake", "t": float}
var _tip: PanelContainer
var _tip_label: RichTextLabel


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tip = PanelContainer.new()
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visible = false
	_tip_label = RichTextLabel.new()
	_tip_label.bbcode_enabled = true
	_tip_label.fit_content = true
	_tip_label.scroll_active = false
	_tip_label.custom_minimum_size = Vector2(280, 0)
	_tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.add_child(_tip_label)
	add_child(_tip)
	Game.state.tree_changed.connect(queue_redraw)


func _process(delta: float) -> void:
	_t += delta
	for id in _anim.keys():
		_anim[id].t += delta
		if _anim[id].t > 0.4:
			_anim.erase(id)
	queue_redraw()


func to_screen(p: Vector2) -> Vector2:
	return size * 0.5 + pan + p * zoom


func _node_pos(n: Dictionary) -> Vector2:
	return Vector2(float(n.pos[0]), float(n.pos[1]))


func _node_at(screen: Vector2) -> String:
	for n in Game.defs.tree_nodes:
		var r: float = RADIUS.get(n.kind, 13.0) * zoom + 4.0
		if to_screen(_node_pos(n)).distance_to(screen) <= r:
			return n.id
	return ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_at(mb.position, 1.1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_at(mb.position, 1.0 / 1.1)
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if mb.pressed:
				_dragging = true
				_drag_moved = 0.0
			else:
				_dragging = false
				if mb.button_index == MOUSE_BUTTON_LEFT and _drag_moved < 6.0:
					_click(mb.position)
		accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			pan += mm.relative
			_drag_moved += mm.relative.length()
		_set_hover(_node_at(mm.position), mm.position)


func _zoom_at(screen: Vector2, factor: float) -> void:
	var before := (screen - size * 0.5 - pan) / zoom
	zoom = clampf(zoom * factor, 0.45, 2.2)
	pan = screen - size * 0.5 - before * zoom


func _click(screen: Vector2) -> void:
	var id := _node_at(screen)
	if id == "":
		return
	var n: Dictionary = Game.defs.tree_node_by_id[id]
	if Game.state.buy_node(id):
		_anim[id] = {"kind": "pop", "t": 0.0}
		Sfx.play("tree_node")
		var col := COL_OWNED
		Juice.burst(self, get_global_transform() * to_screen(_node_pos(n)), col, 20, 70.0 * zoom)
		Juice.float_text(self, get_global_transform() * (to_screen(_node_pos(n)) - Vector2(0, 24 * zoom)), "-%d FP" % int(n.cost), col)
	else:
		_anim[id] = {"kind": "shake", "t": 0.0}
		Sfx.play("deny")
	_set_hover(id, screen)


func _set_hover(id: String, screen: Vector2) -> void:
	if id != _hover and id != "":
		Sfx.play("hover", 0.1)
	_hover = id
	_tip.visible = id != ""
	if id == "":
		return
	var st := Game.state
	var n: Dictionary = Game.defs.tree_node_by_id[id]
	var state := st.node_state(id)
	var status := ""
	match state:
		"owned": status = "[color=#f1c40f]Owned[/color]"
		"available": status = "[color=#2ecc71]Click to buy: %d Firmware points[/color]" % int(n.cost)
		"reachable": status = "[color=#e67e22]Costs %d Firmware points (you have %d)[/color]" % [int(n.cost), st.legacy_points]
		"locked":
			if not st.node_branch_open(n):
				var names := []
				var need: Array = n.requires.duplicate() if n.branch == "cross" else [n.branch]
				for b in need:
					if not st.branches.has(b):
						names.append(Game.defs.sport_by_id[b].name)
				status = "[color=#e74c3c]Locked. Upgrade a sport's firmware and pick %s as its focus to open it.[/color]" % " and ".join(names)
			else:
				status = "[color=#95a5a6]Buy a connected node first.[/color]"
	var kind := "KEYSTONE  ·  " if n.kind == "keystone" else ""
	_tip_label.text = "[b]%s[/b]\n[color=#aab]%s%s[/color]\n%s\n\n%s" % [n.name, kind, _branch_name(n), n.desc, status]
	_tip.reset_size()
	var p := screen + Vector2(18, 18)
	if p.x + _tip.size.x > size.x:
		p.x = screen.x - _tip.size.x - 18
	if p.y + _tip.size.y > size.y:
		p.y = screen.y - _tip.size.y - 18
	_tip.position = p


func _branch_name(n: Dictionary) -> String:
	match String(n.branch):
		"hub": return "Core"
		"cross": return "Crossover"
	return Game.defs.sport_by_id[n.branch].name


func _draw() -> void:
	var st := Game.state
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0d131b"))
	if not Art.draw_into(self, "tree_background", Rect2(Vector2.ZERO, size)):
		var step := 40.0 * zoom
		var off := Vector2(fposmod(pan.x + size.x * 0.5, step), fposmod(pan.y + size.y * 0.5, step))
		for x in range(int(size.x / step) + 2):
			for y in range(int(size.y / step) + 2):
				draw_circle(off + Vector2(x, y) * step, 1.0, Color(1, 1, 1, 0.06))

	# Locked branch labels
	var font := ThemeDB.fallback_font
	for s in Game.defs.sports:
		var root: Dictionary = Game.defs.tree_node_by_id.get("%s_root" % s.id, {})
		if root.is_empty():
			continue
		var dir := _node_pos(root).normalized()
		var lp := to_screen(_node_pos(root) + dir * 360.0)
		var open: bool = st.branches.has(s.id)
		var text: String = s.name.to_upper() if open else "%s  (LOCKED)" % s.name.to_upper()
		var fs := int(22 * zoom)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, lp - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.18 if open else 0.1))

	# Links
	for n in Game.defs.tree_nodes:
		for other in Game.defs.tree_links[n.id]:
			if String(other) < String(n.id):
				continue
			var a := to_screen(_node_pos(n))
			var b := to_screen(_node_pos(Game.defs.tree_node_by_id[other]))
			var owned_a: bool = st.tree.has(n.id)
			var owned_b: bool = st.tree.has(other)
			var col := COL_LOCKED
			var w := 3.0
			if owned_a and owned_b:
				col = COL_OWNED
				w = 5.0
			elif owned_a or owned_b:
				var other_id: String = other if owned_a else n.id
				var s2 := st.node_state(other_id)
				col = COL_AVAILABLE if s2 == "available" else (COL_REACHABLE if s2 == "reachable" else COL_LOCKED)
			draw_line(a, b, col.darkened(0.2), w * zoom, true)

	# Nodes
	for n in Game.defs.tree_nodes:
		_draw_node(n, st.node_state(n.id))


func _draw_node(n: Dictionary, state: String) -> void:
	var r: float = RADIUS.get(n.kind, 13.0) * zoom
	var p := to_screen(_node_pos(n))
	if _anim.has(n.id):
		var a: Dictionary = _anim[n.id]
		if a.kind == "pop":
			r *= 1.0 + 0.5 * sin(a.t / 0.4 * PI)
		else:
			p.x += sin(a.t * 60.0) * 5.0 * (1.0 - a.t / 0.4)
	var fill := COL_LOCKED
	var ring := Color("#58616e")
	match state:
		"owned":
			fill = COL_OWNED
			ring = Color.WHITE
		"available":
			fill = COL_AVAILABLE.darkened(0.3)
			ring = COL_AVAILABLE.lightened(0.3 + 0.3 * sin(_t * 5.0))
			draw_circle(p, r + 6 * zoom + 2 * sin(_t * 5.0), Color(COL_AVAILABLE, 0.18))
		"reachable":
			fill = COL_REACHABLE.darkened(0.3)
			ring = COL_REACHABLE
	if n.id == _hover:
		draw_circle(p, r + 5 * zoom, Color(1, 1, 1, 0.15))
	if n.kind == "keystone":
		var pts := PackedVector2Array()
		for i in 8:
			pts.append(p + Vector2.RIGHT.rotated(TAU * i / 8.0 + PI / 8.0) * r * 1.1)
		draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, ring, 2.5 * zoom, true)
	else:
		draw_circle(p, r, fill)
		draw_arc(p, r, 0, TAU, 32, ring, 2.0 * zoom, true)
	var icon := Art.tex("tree_%s" % n.effect)
	if icon != null:
		draw_texture_rect(icon, Rect2(p - Vector2(r, r) * 0.7, Vector2(r, r) * 1.4), false, Color(1, 1, 1, 1.0 if state == "owned" else 0.5))
	elif state == "locked" and not Game.state.node_branch_open(n):
		# Little padlock
		draw_rect(Rect2(p + Vector2(-4, -1) * zoom, Vector2(8, 7) * zoom), Color("#8a94a3"))
		draw_arc(p + Vector2(0, -2) * zoom, 3 * zoom, PI, TAU, 8, Color("#8a94a3"), 1.5 * zoom)
	if zoom >= 0.8 and (n.kind != "small" or n.id == _hover):
		var font := ThemeDB.fallback_font
		var fs := int(12 * zoom)
		var w := font.get_string_size(n.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(font, p + Vector2(-w * 0.5, r + 14 * zoom), n.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color.BLACK)
		draw_string(font, p + Vector2(-w * 0.5, r + 14 * zoom), n.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if state != "locked" else Color(1, 1, 1, 0.5))
