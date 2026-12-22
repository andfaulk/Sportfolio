extends Control
## Root scene: lays out the world view, top bar, sport panel and modals,
## and wires world events to the game state.

const REFRESH_HZ := 10.0

var backyard: Backyard
var sport_panel: SportPanel
var cage: BattingCage

var _top: Dictionary = {}
var _world_box: Control
var _toasts: VBoxContainer
var _prompt: Label
var _ticker: Label
var _ticker_i := 0
var _overlay: Control
var _fx: Control
var _modal_refresh: Callable = Callable()
var _last_money := 0.0
var _dev: DevNotes = null
var _refresh_t := 0.0
var _manual_cd := 0.0


func _ready() -> void:
	_setup_input()
	theme = UiKit.build_theme()
	var bg := ColorRect.new()
	bg.color = UiKit.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	root.add_child(_build_top_bar())

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	root.add_child(body)
	body.add_child(_build_world())
	sport_panel = SportPanel.new()
	sport_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sport_panel.request_retire.connect(_confirm_retire)
	body.add_child(sport_panel)

	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_fx = Control.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx)
	UiKit.fx_layer = _fx
	if OS.is_debug_build():
		_dev = DevNotes.new()
		_dev.context_provider = _dev_context
		add_child(_dev)

	var st := Game.state
	st.notify.connect(_toast)
	st.climbed.connect(_on_climbed)
	st.retired.connect(_on_retired)
	st.sport_unlocked.connect(_on_sport_unlocked)
	st.achievement_unlocked.connect(func(_a): Sfx.play("achievement"); Juice.pop(_top.ach_btn, 0.2))
	st.match_played.connect(func(_sid, won, _f): Sfx.play("match_win" if won else "match_loss", 0.1))
	backyard.scout_claimed.connect(func(_t): Sfx.play("scout"); Juice.screen_flash(_fx, Color(1, 0.85, 0.2, 0.25)))
	backyard.pickup_collected.connect(func(): Sfx.play("pickup", 0.15); Juice.pop(_top.money, 0.06))
	if OS.is_debug_build() and _debug_args().has("demo"):
		_seed_demo(_debug_args())
		return
	if Game.offline_summary.get("seconds", 0.0) > 0.0:
		_show_offline(Game.offline_summary)
		Game.offline_summary = {}
	elif st.stats.play_time < 1.0:
		_show_welcome()


func _setup_input() -> void:
	var map := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"interact": [KEY_E, KEY_ENTER], "swing": [KEY_SPACE], "cancel": [KEY_ESCAPE],
	}
	for action in map:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


# ===========================================================================
# Layout
# ===========================================================================

func _build_top_bar() -> Control:
	var panel := PanelContainer.new()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	panel.add_child(h)
	_top.money = UiKit.label("", 26, UiKit.ACCENT)
	h.add_child(_top.money)
	_top.income = UiKit.label("", 15, UiKit.GOOD)
	_top.income.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_top.income)
	var pop := VBoxContainer.new()
	pop.add_theme_constant_override("separation", 0)
	_top.pop = UiKit.label("", 14)
	pop.add_child(_top.pop)
	_top.pop_bar = UiKit.bar(Color("#9b59b6"), 6)
	_top.pop_bar.custom_minimum_size = Vector2(200, 6)
	pop.add_child(_top.pop_bar)
	h.add_child(pop)
	_top.slots = UiKit.label("", 13, UiKit.TEXT_DIM)
	_top.slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top.slots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_top.slots)
	h.add_child(UiKit.button("Upgrades", _open_upgrades))
	_top.legend_btn = UiKit.button("Legends", _open_legends)
	h.add_child(_top.legend_btn)
	_top.ach_btn = UiKit.button("Achievements", _open_achievements)
	h.add_child(_top.ach_btn)
	h.add_child(UiKit.button("Stats", _open_stats))
	return panel


func _build_world() -> Control:
	_world_box = Control.new()
	_world_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_world_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_world_box.clip_contents = true

	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world_box.add_child(svc)
	var sv := SubViewport.new()
	sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sv.handle_input_locally = false
	svc.add_child(sv)
	backyard = Backyard.new()
	sv.add_child(backyard)
	backyard.station_used.connect(_on_station_used)
	backyard.station_near.connect(_on_station_near)

	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toasts.offset_left = -320
	_toasts.offset_right = -12
	_toasts.offset_top = 12
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_box.add_child(_toasts)

	_prompt = UiKit.label("", 16)
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt.add_theme_constant_override("outline_size", 6)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_top = -76
	_prompt.offset_bottom = -48
	_prompt.offset_left = -300
	_prompt.offset_right = 300
	_world_box.add_child(_prompt)

	var tick_bg := ColorRect.new()
	tick_bg.color = Color(0, 0, 0, 0.6)
	tick_bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tick_bg.offset_top = -28
	tick_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_box.add_child(tick_bg)
	_ticker = UiKit.label("", 14, Color("#ffe082"))
	_ticker.autowrap_mode = TextServer.AUTOWRAP_OFF
	_ticker.position = Vector2(0, 4)
	tick_bg.add_child(_ticker)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_box.add_child(cc)
	cage = BattingCage.new()
	cage.visible = false
	cage.hit.connect(_on_cage_hit)
	cage.closed.connect(func(): backyard.player.frozen = false)
	cc.add_child(cage)
	return _world_box


# ===========================================================================
# Loop
# ===========================================================================

func _process(delta: float) -> void:
	_manual_cd = maxf(0.0, _manual_cd - delta)
	# Input isolation: no walking while a modal or the cage is open.
	backyard.player.frozen = cage.visible or _modal_open() or (_dev != null and _dev.is_open)
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 1.0 / REFRESH_HZ
		_refresh()
	_tick_ticker(delta)


func _refresh() -> void:
	var st := Game.state
	_top.money.text = Num.money(st.money)
	_top.income.text = "+%s/s" % Num.money(st.total_income())
	_top.pop.text = "Popularity %s  ·  %s fans worldwide" % [Num.pct(st.popularity(), 4), Num.fmt(st.unique_fans())]
	_top.pop_bar.value = st.popularity()
	var slot_names := []
	for sid in st.slot_assign:
		slot_names.append(Game.defs.sport_by_id[sid].name if sid != "" else "—")
	var buffs := []
	for k in st.buffs:
		buffs.append("x%s %s %ds" % [Num.fmt(st.buffs[k].mult), k, int(st.buffs[k].time)])
	_top.slots.text = "Practicing: %s%s" % [", ".join(slot_names), ("    ⚡ " + ", ".join(buffs)) if buffs.size() > 0 else ""]
	_top.legend_btn.text = "Legacy Tree (%d)" % st.legacy_points if st.legacy_points > 0 else "Legacy Tree"
	# Pulse the money counter on big jumps (lump sums, offline, scouts).
	if st.money > _last_money * 1.05 + 1.0 and _last_money > 0.0:
		Juice.pop(_top.money, 0.1)
	_last_money = st.money
	_top.ach_btn.text = "Achievements %d/%d" % [st.achievements.size(), Game.defs.achievements.size()]
	sport_panel.refresh()
	if _modal_refresh.is_valid():
		_modal_refresh.call()


func _tick_ticker(delta: float) -> void:
	_ticker.position.x -= 60.0 * delta
	if _ticker.position.x < -_ticker.size.x:
		var lines: Array = Game.defs.ticker
		if lines.is_empty():
			return
		_ticker.text = "SPORTS DESK  ·  " + String(lines[_ticker_i % lines.size()])
		_ticker_i += 1
		_ticker.reset_size()
		_ticker.position.x = _world_box.size.x


# ===========================================================================
# World events
# ===========================================================================

func _on_station_near(sid: String) -> void:
	if sid == "":
		_prompt.text = ""
		return
	var st := Game.state
	var name: String = Backyard.STATIONS[sid].label
	if not st.sports[sid].unlocked:
		_prompt.text = "[E] %s - for sale (%s)" % [name, Num.money(st.unlock_cost(sid))]
	elif sid == "baseball":
		_prompt.text = "[E] Step into the %s" % name
	else:
		_prompt.text = "[E] Practice at the %s" % name


func _on_station_used(sid: String) -> void:
	sport_panel.select(sid)
	var st := Game.state
	if not st.sports[sid].unlocked:
		UiKit.deny(_prompt)
		_toast("Check the panel on the right to buy the %s." % Backyard.STATIONS[sid].label, "info")
		return
	if sid == "baseball":
		Sfx.play("open")
		backyard.player.frozen = true
		cage.open()
		Juice.appear(cage)
		return
	if _manual_cd > 0.0:
		return
	_manual_cd = 0.3
	Sfx.play("practice_%s" % sid, 0.12)
	Juice.pop(_prompt, 0.08)
	var gained := st.manual_practice(sid, 1.0)
	backyard.float_text(backyard.player.position + Vector2(0, -36), "+%s %s" % [Num.fmt(gained), Game.defs.sport_by_id[sid].rep_noun], Color("#bbdefb"))
	if sid == "golf" and randf() < 0.35:
		backyard.spawn_ball(sid, 0.6)


func _on_cage_hit(quality: float, perfect: bool) -> void:
	var st := Game.state
	var gained := st.manual_practice("baseball", quality)
	Sfx.play("hit_perfect" if perfect else "hit_good", 0.08)
	Juice.float_text(_fx, cage.get_global_rect().get_center() + Vector2(0, -40), "+%s swings" % Num.fmt(gained), UiKit.ACCENT if perfect else Color.WHITE, 22 if perfect else 16)
	if perfect:
		Juice.shake(cage, 5.0)
		Juice.burst(_fx, cage.get_global_rect().get_center(), UiKit.ACCENT, 16, 90.0)
	st.stats.hits += 1
	if perfect:
		st.stats.perfect_hits += 1
	backyard.spawn_ball("baseball", 1.6 if perfect else 1.0)
	if perfect:
		backyard.spawn_ball("baseball", 1.4)


func _toast(text: String, kind: String = "info") -> void:
	var p := PanelContainer.new()
	var l := UiKit.label(text, 14)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(280, 0)
	match kind:
		"gold": l.add_theme_color_override("font_color", UiKit.ACCENT)
		"good": l.add_theme_color_override("font_color", UiKit.GOOD)
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.add_child(p)
	while _toasts.get_child_count() > 5:
		_toasts.get_child(0).free()
	Sfx.play("toast_" + kind, 0.05)
	# Slide in from the left, hold, fade out.
	l.position.x = -60
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(l, "position:x", 8.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(4.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.8)
	tw.tween_callback(p.queue_free)


# ===========================================================================
# Modals
# ===========================================================================

func _open_modal(title: String, build: Callable, width: float = 560.0) -> void:
	_close_modal()
	var dim := ColorRect.new()
	dim.name = "Modal"
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(cc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var head := HBoxContainer.new()
	var t := UiKit.label(title, 22, UiKit.ACCENT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UiKit.button("Close", _close_modal))
	v.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 80)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	var r: Variant = build.call(body)
	_modal_refresh = r if r is Callable else Callable()
	Sfx.play("open")
	dim.modulate.a = 0.0
	dim.create_tween().tween_property(dim, "modulate:a", 1.0, 0.15)
	# Size the scroll area to the content, up to 80% of the screen.
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y + 4, size.y * 0.8)
		await get_tree().process_frame
		if is_instance_valid(panel):
			Juice.appear(panel, 0.9)


func _close_modal() -> void:
	_modal_refresh = Callable()
	for c in _overlay.get_children():
		if c.is_queued_for_deletion() or c.has_meta("closing"):
			continue
		c.set_meta("closing", true)
		Sfx.play("close")
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := c.create_tween()
		tw.tween_property(c, "modulate:a", 0.0, 0.12)
		tw.tween_callback(c.queue_free)


func _modal_open() -> bool:
	for c in _overlay.get_children():
		if not c.has_meta("closing"):
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel") and _modal_open():
		_close_modal()
		get_viewport().set_input_as_handled()


func _buy_row(name_text: String, desc: String, on_buy: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n := UiKit.label(name_text, 15)
	info.add_child(n)
	info.add_child(UiKit.label(desc, 12, UiKit.TEXT_DIM))
	row.add_child(info)
	var b := UiKit.button("", on_buy)
	b.custom_minimum_size = Vector2(130, 0)
	row.add_child(b)
	return {"row": row, "name": n, "btn": b}


func _open_upgrades() -> void:
	_open_modal("Upgrades", func(body: VBoxContainer) -> Callable:
		body.add_child(UiKit.label("Global upgrades help every sport. Bought with money.", 13, UiKit.TEXT_DIM))
		var rows := []
		for u in Game.defs.upgrades:
			var r := _buy_row(u.name, u.desc, func() -> Variant:
				var before := Game.state.money
				if not Game.state.buy_upgrade(u.id):
					return false
				return "+1 Lv  -%s" % Num.money(before - Game.state.money))
			body.add_child(r.row)
			r.item = u
			rows.append(r)
		return func():
			var st := Game.state
			for r in rows:
				var lvl := int(st.upgrades.get(r.item.id, 0))
				r.name.text = "%s  (Lv %d)" % [r.item.name, lvl]
				if lvl >= GameDefs.item_max(r.item):
					r.btn.text = "MAX"
					r.btn.disabled = true
				else:
					var c := GameDefs.item_cost(r.item, lvl)
					r.btn.text = Num.money(c)
					r.btn.disabled = st.money < c)


func _open_legends() -> void:
	_open_modal("Legacy Tree", func(body: VBoxContainer) -> Callable:
		var head := HBoxContainer.new()
		var pts := UiKit.label("", 18, UiKit.ACCENT)
		pts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(pts)
		head.add_child(UiKit.label("Drag to pan · wheel to zoom · click a glowing node to buy", 13, UiKit.TEXT_DIM))
		body.add_child(head)
		var view := LegacyTreeView.new()
		view.custom_minimum_size = Vector2(1080, 470)
		view.zoom = 0.8
		body.add_child(view)
		var legend := HBoxContainer.new()
		legend.add_theme_constant_override("separation", 18)
		for pair in [["Owned", LegacyTreeView.COL_OWNED], ["Can buy", LegacyTreeView.COL_AVAILABLE], ["Need more points", LegacyTreeView.COL_REACHABLE], ["Locked", LegacyTreeView.COL_LOCKED]]:
			legend.add_child(UiKit.label("● " + pair[0], 13, pair[1].lightened(0.2)))
		legend.add_child(UiKit.label("Branches open when you retire and specialize.", 13, UiKit.TEXT_DIM))
		body.add_child(legend)
		return func():
			pts.text = "%d Legacy points" % Game.state.legacy_points, 1120.0)


func _open_achievements() -> void:
	_open_modal("Achievements", func(body: VBoxContainer) -> Callable:
		var st := Game.state
		body.add_child(UiKit.label("Every achievement adds +%d%% income to every sport (Hype). Current Hype: +%s" % [int(GameState.HYPE_PER_ACHIEVEMENT * 100), Num.pct(st.hype())], 13, UiKit.TEXT_DIM))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 8)
		body.add_child(grid)
		for a in Game.defs.achievements:
			var got: bool = st.achievements.has(a.id)
			var box := VBoxContainer.new()
			box.custom_minimum_size = Vector2(300, 0)
			box.add_child(UiKit.label(("★ " if got else "☆ ") + a.name, 15, UiKit.ACCENT if got else UiKit.TEXT_DIM))
			var prog := "" if got else "  (%s / %s)" % [Num.fmt(st.achievement_value(a)), Num.fmt(a.target)]
			box.add_child(UiKit.label(a.desc + prog, 12, UiKit.TEXT_DIM))
			grid.add_child(box)
		return Callable(), 700.0)


func _open_stats() -> void:
	_open_modal("Stats", func(body: VBoxContainer) -> Callable:
		var lbl := UiKit.label("", 14)
		body.add_child(lbl)
		body.add_child(UiKit.hsep())
		var h := HBoxContainer.new()
		h.add_child(UiKit.button("Save now", func(): Game.save_game(); _toast("Game saved.", "good")))
		h.add_child(UiKit.button("Wipe save and restart", _confirm_reset))
		body.add_child(h)
		return func():
			var st := Game.state
			var s := st.stats
			lbl.text = "\n".join([
				"Time played: %s" % Num.duration(s.play_time),
				"Lifetime money: %s" % Num.money(st.lifetime_money),
				"Matches: %s  (won %s)" % [Num.fmt(s.matches), Num.fmt(s.wins)],
				"Batting cage hits: %d  (perfect %d)" % [s.hits, s.perfect_hits],
				"Loose balls collected: %d" % s.pickups,
				"Talent scouts met: %d" % s.scouts,
				"Retirements: %d" % s.retirements,
				"",
				"Hype (achievements): +%s income" % Num.pct(st.hype()),
				"Fame multiplier: x%.2f fans" % st.fame_mult(),
				"Offline earnings cap: %s" % Num.duration(st.offline_cap_seconds()),
			]))


func _confirm_reset() -> void:
	_open_modal("Wipe save?", func(body: VBoxContainer) -> Callable:
		body.add_child(UiKit.label("This deletes your save file and starts a brand-new career. It cannot be undone.", 15))
		var h := HBoxContainer.new()
		h.add_child(UiKit.button("Yes, wipe everything", func(): Game.hard_reset()))
		h.add_child(UiKit.button("Cancel", _close_modal))
		body.add_child(h)
		return Callable(), 440.0)


func _confirm_retire(sid: String) -> void:
	var st := Game.state
	var s: Dictionary = Game.defs.sport_by_id[sid]
	var choices := st.locked_branches()
	var picked := {"branch": choices[0] if choices.size() > 0 else ""}
	_open_modal("Retire from %s?" % s.name, func(body: VBoxContainer) -> Callable:
		body.add_child(UiKit.label("You will earn +%d Legacy points for the Legacy Tree." % st.legacy_preview(sid), 18, UiKit.ACCENT))
		body.add_child(UiKit.label("Resets: %s skill, venue (back to the backyard) and equipment.\nKept: diehard fans (they spend %s until you win them back), %s of casual fans, everything in other sports, your money and your Legacy Tree." % [s.name, Num.pct(GameState.DIEHARD_SPEND_AFTER_RETIRE), Num.pct(1.0 - GameState.CASUAL_FADE)], 14))
		var group_buttons := []
		if choices.size() > 0:
			body.add_child(UiKit.hsep())
			body.add_child(UiKit.label("SPECIALIZE IN A NEW SPORT", 13, UiKit.ACCENT))
			body.add_child(UiKit.label("Choose one sport. Its Legacy Tree branch opens, and if you don't own the sport yet, you get it free. You can open %d branch per retirement." % GameState.BRANCH_PICKS_PER_RETIREMENT, 13, UiKit.TEXT_DIM))
			var row := HBoxContainer.new()
			for b in choices:
				var bs: Dictionary = Game.defs.sport_by_id[b]
				var owned: bool = st.sports[b].unlocked
				var btn := UiKit.button("%s%s" % [bs.name, "" if owned else "  (free unlock)"], func():
					picked.branch = b
					for gb in group_buttons:
						gb.button_pressed = gb.get_meta("branch") == b)
				btn.toggle_mode = true
				btn.set_meta("branch", b)
				btn.button_pressed = picked.branch == b
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				group_buttons.append(btn)
				row.add_child(btn)
			body.add_child(row)
		var h := HBoxContainer.new()
		h.add_child(UiKit.button("Retire", func():
			Game.state.retire(sid, picked.branch)
			_close_modal(), "retire"))
		h.add_child(UiKit.button("Not yet", _close_modal))
		body.add_child(h)
		return Callable(), 560.0)


## Debug launch args, e.g.  Godot --path . -- demo view=tree
func _debug_args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		out[kv[0]] = kv[1] if kv.size() > 1 else true
	return out


## DEBUG: put the game in a mid-progress state for testing and screenshots.
## Never saves (the save timer would overwrite a real save, so it is disabled).
func _seed_demo(args: Dictionary) -> void:
	Game.set_process(false)
	Game.set_meta("demo", true)
	var st := Game.state
	st.money = 2.5e6
	st.legacy_points = 24
	st.sports.baseball.reps = GameState.reps_for_level(30)
	st.sports.baseball.venue = 3
	st.sports.baseball.casual = 180000.0
	st.sports.baseball.diehard = 9000.0
	st.sports.baseball.equipment = {"gloves": 14, "machine": 6, "jersey": 4, "hotdog": 3, "socks": 2}
	st.open_branch("golf")
	st.sports.golf.reps = GameState.reps_for_level(14)
	st.sports.golf.venue = 2
	st.sports.golf.casual = 12000.0
	st.upgrades = {"practice_slot": 1, "agent": 3, "retriever": 1}
	st.slot_assign = ["baseball", "golf"]
	for id in ["hub_reps", "hub_money", "hub_fans", "baseball_root", "baseball_t1", "baseball_b1", "golf_root", "hub_couch"]:
		st.tree[id] = true
	for i in 12:
		backyard.spawn_ball("baseball", randf_range(0.6, 1.6))
	backyard.player.position = Vector2(230, 200)
	Game.set_process(true)
	match String(args.get("view", "")):
		"tree": _open_legends()
		"cage":
			backyard.player.frozen = true
			cage.open()
		"retire": _confirm_retire("baseball")
		"golf": sport_panel.select("golf")
		"curling": sport_panel.select("curling")
		"devnote":
			if _dev != null:
				get_tree().create_timer(1.0).timeout.connect(_dev.open)


## Extra context saved with every F1 dev note.
func _dev_context() -> Dictionary:
	var st := Game.state
	var sports := {}
	for sid in st.sports:
		var sp: Dictionary = st.sports[sid]
		sports[sid] = {"unlocked": sp.unlocked, "skill": st.skill(sid), "venue": sp.venue,
			"casual": sp.casual, "diehard": sp.diehard, "times_retired": sp.times_retired}
	var open_modal := ""
	for c in _overlay.get_children():
		if not c.has_meta("closing"):
			var title := c.find_children("*", "Label", true, false)
			open_modal = title[0].text if title.size() > 0 else "modal"
	return {
		"player_position": [backyard.player.position.x, backyard.player.position.y],
		"near_station": backyard.near_station(),
		"selected_sport_tab": sport_panel.sport_id,
		"batting_cage_open": cage.visible,
		"open_modal": open_modal,
		"money": st.money,
		"legacy_points": st.legacy_points,
		"tree_nodes_owned": st.tree.keys(),
		"branches_open": st.branches.keys(),
		"sports": sports,
	}


func _on_climbed(_sid: String, venue: int) -> void:
	Sfx.play("climb")
	Juice.screen_flash(_fx, Color(1, 1, 1, 0.3))
	Juice.burst(_fx, sport_panel.get_global_rect().get_center() - Vector2(0, 140), UiKit.GOOD, 22, 120.0)
	if venue >= 4:
		Juice.shake(_world_box, 8.0)


func _on_retired(_sid: String, points: int, branch: String) -> void:
	Sfx.play("retire")
	Juice.screen_flash(_fx, Color(1, 0.85, 0.3, 0.45), 0.8)
	Juice.float_text(_fx, get_global_rect().get_center(), "+%d Legacy" % points, UiKit.ACCENT, 34)
	Juice.burst(_fx, get_global_rect().get_center(), UiKit.ACCENT, 30, 200.0)
	Juice.pop(_top.legend_btn, 0.25)
	if branch != "":
		sport_panel.select(branch)


func _on_sport_unlocked(sid: String) -> void:
	Sfx.play("unlock")
	Juice.screen_flash(_fx, Color(0.6, 1, 0.6, 0.3))
	backyard.float_text(backyard.station_center(sid), "NEW SPORT!", UiKit.ACCENT)


func _show_offline(summary: Dictionary) -> void:
	_open_modal("While you were away", func(body: VBoxContainer) -> Callable:
		body.add_child(UiKit.label("You were gone %s. Your athlete kept training and playing." % Num.duration(summary.seconds), 15))
		body.add_child(UiKit.label("+%s" % Num.money(summary.money), 26, UiKit.ACCENT))
		body.add_child(UiKit.label("+%s fans" % Num.fmt(summary.fans), 18, UiKit.GOOD))
		if summary.capped:
			body.add_child(UiKit.label("Offline earnings were capped. Buy a Comfy Recliner to extend the cap.", 13, UiKit.TEXT_DIM))
		body.add_child(UiKit.button("Back to practice", _close_modal))
		return Callable(), 460.0)


func _show_welcome() -> void:
	_open_modal("Welcome to Sportfolio", func(body: VBoxContainer) -> Callable:
		body.add_child(UiKit.label("You are one athlete with one goal: get every person on Earth to know and like you. Then everyone off Earth.", 15))
		body.add_child(UiKit.label("• Walk with WASD or the arrow keys. Press E at a station.\n• Step into the Batting Cage and hit pitches for skill. Hit balls land in the yard: go pick them up.\n• Skill wins matches, wins earn fans, fans spend money.\n• Climb from the Backyard to the World Stage, buy new sports, and retire for permanent boosts.\n• Talent scouts sometimes wander into the yard. Go talk to them.", 14))
		body.add_child(UiKit.button("Play ball!", _close_modal))
		return Callable(), 560.0)
