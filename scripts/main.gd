extends Control
## Root scene: lays out the lab, top bar, slide-out sport panel, minigames and
## modals, and wires their events to the game state.

const REFRESH_HZ := 10.0
const PANEL_W := 440.0
const DATA_COL := Color("#4dd0e1")

var lab: LabHub
var sport_panel: SportPanel
var cage: BattingCage
var walk: WalkTrainer
var vision: VisionTrainer

var _top: Dictionary = {}
var _world_box: Control
var _toasts: VBoxContainer
var _dim: ColorRect          # darkens the lab behind an open minigame
var _ticker: Label
var _ticker_i := 0
var _overlay: Control
var _fx: Control
var _modal_refresh: Callable = Callable()
var _last_money := 0.0
var _dev: DevNotes = null
var _refresh_t := 0.0
var _manual_cd := 0.0
var _panel_open := false
var _panel_tw: Tween = null
var _goal: Dictionary = {}       # "Next goal" box widgets

# Talent scout letters (our golden cookie): one arrives in the mailbox every
# few minutes and expires if you don't open it in time.
const MAIL_FIRST := 45.0
const MAIL_MIN := 120.0
const MAIL_MAX := 240.0
const MAIL_EXPIRES := 90.0
const SCOUT_LETTERS := [
	["Coach Dee, Riverside Scouting", "Saw your robot hit one over the fence. Do robots need agents? Let's talk."],
	["M. Okafor, Big Sky Sports Agency", "Word is there's a robot in a lab somewhere. Word is also that it's good."],
	["Hollow Creek Booster Club", "Our mascot quit. Does your robot do mascot work?"],
	["J. Park, Sunday Highlights", "We'd love footage of your robot for the weekend show."],
	["Grandma's bridge club", "We want to sponsor your robot. We have coupons. So many coupons."],
]
var _mail_timer := MAIL_FIRST
var _mail_left := 0.0       # > 0 while a letter is waiting
var _mail_letter := 0
var _mail_offer: Dictionary = {}   # rolled when the letter arrives, shown in it


func _ready() -> void:
	if OS.is_debug_build() and _debug_args().get("view", "") == "fresh":
		# DEBUG: a brand-new career (never saved), for checking the early game.
		Game.set_meta("demo", true)
		Game.state = GameState.new(Game.defs)
		Game.offline_summary = {}
		# stage=N: jump to milestone N of the unlock path (for checking each step).
		var stage := int(_debug_args().get("stage", "0"))
		for i in mini(stage, Game.defs.milestones.size()):
			for f in Game.defs.milestones[i].unlocks:
				Game.state.features[f] = true
			Game.state.milestone = i + 1
		if stage > 0:
			Game.state.data = 30.0
			Game.state.data_lifetime = 30.0
			Game.state.stats.play_time = 5.0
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

	# The lab fills the screen; the sport panel slides over it from the right
	# only when you open it (top bar "Sports" button or Tab).
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.clip_contents = true
	root.add_child(body)
	var world := _build_world()
	world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.add_child(world)
	sport_panel = SportPanel.new()
	sport_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	sport_panel.offset_left = 0.0
	sport_panel.offset_right = PANEL_W
	sport_panel.offset_top = 0.0
	sport_panel.offset_bottom = 0.0
	sport_panel.visible = false
	sport_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN   # never spill off the right edge
	sport_panel.request_retire.connect(_confirm_retire)
	sport_panel.request_shop.connect(_open_shop)
	sport_panel.request_close.connect(set_panel_open.bind(false))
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
	st.milestone_reached.connect(_on_milestone)
	if OS.is_debug_build() and _debug_args().has("demo") and _debug_args().get("view", "") != "fresh":
		_seed_demo(_debug_args())
		return
	if Game.offline_summary.get("seconds", 0.0) > 0.0:
		_show_offline(Game.offline_summary)
		Game.offline_summary = {}
	elif st.stats.play_time < 1.0:
		_show_welcome()
	if OS.is_debug_build():
		# DEBUG with view=fresh: open=shop|panel shows that screen at the chosen stage.
		match String(_debug_args().get("open", "")):
			"shop": _open_shop("")
			"panel": show_panel("baseball")


func _setup_input() -> void:
	var map := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"interact": [KEY_E, KEY_ENTER], "swing": [KEY_SPACE], "cancel": [KEY_ESCAPE],
		"toggle_panel": [KEY_TAB],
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
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)
	# Only data bits show at the start; everything else appears as it unlocks.
	_top.data = UiKit.label("", 22, DATA_COL)
	_top.data.tooltip_text = "Data bits: what your robot has learned. Spend them on Software in the Shop."
	_top.data.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(_top.data)
	_top.money = UiKit.label("", 22, UiKit.ACCENT)
	h.add_child(_top.money)
	_top.income = UiKit.label("", 15, UiKit.GOOD)
	_top.income.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_top.income)
	var pop := VBoxContainer.new()
	pop.add_theme_constant_override("separation", 0)
	_top.pop = UiKit.label("", 14)
	pop.add_child(_top.pop)
	_top.pop_bar = UiKit.bar(Color("#9b59b6"), 6)
	_top.pop_bar.custom_minimum_size = Vector2(120, 6)
	pop.tooltip_text = "Popularity: share of everyone on Earth who knows your robot."
	pop.mouse_filter = Control.MOUSE_FILTER_PASS
	pop.add_child(_top.pop_bar)
	h.add_child(pop)
	_top.pop_box = pop
	for k in ["money", "income", "pop_box"]:
		_top[k].visible = false
	_top.slots = UiKit.label("", 13, UiKit.TEXT_DIM)
	_top.slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top.slots.clip_text = true   # long status text must never push the buttons off screen
	_top.slots.custom_minimum_size.x = 60
	_top.slots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_top.slots)
	_top.panel_btn = UiKit.button("Sports", func(): set_panel_open(not _panel_open), "")
	_top.panel_btn.toggle_mode = true
	_top.panel_btn.tooltip_text = "Show or hide the sports panel (Tab)"
	h.add_child(_top.panel_btn)
	_top.shop_btn = UiKit.button("Shop", _open_shop.bind(""), "open")
	h.add_child(_top.shop_btn)
	_top.legend_btn = UiKit.button("Firmware", _open_legends)
	h.add_child(_top.legend_btn)
	_top.mail_btn = UiKit.button("Mail", _open_mail, "open")
	h.add_child(_top.mail_btn)
	_top.ach_btn = UiKit.button("Achievements", _open_achievements)
	h.add_child(_top.ach_btn)
	h.add_child(UiKit.button("Stats", _open_stats))
	for k in ["panel_btn", "shop_btn", "legend_btn", "mail_btn", "ach_btn"]:
		_top[k].visible = false
	return panel


func _build_world() -> Control:
	_world_box = Control.new()
	_world_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_world_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_world_box.clip_contents = true

	lab = LabHub.new()
	lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lab.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lab.activity_chosen.connect(_open_activity)
	_world_box.add_child(lab)

	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toasts.offset_left = -320
	_toasts.offset_right = -12
	_toasts.offset_top = 12
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_box.add_child(_toasts)

	_build_goal_box()

	var tick_bg := ColorRect.new()
	tick_bg.color = Color(0, 0, 0, 0.6)
	tick_bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tick_bg.offset_top = -28
	tick_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_box.add_child(tick_bg)
	_top.ticker_bg = tick_bg
	tick_bg.visible = false
	_ticker = UiKit.label("", 14, Color("#ffe082"))
	_ticker.autowrap_mode = TextServer.AUTOWRAP_OFF
	_ticker.position = Vector2(0, 4)
	tick_bg.add_child(_ticker)

	# Minigames open in the middle of the lab over a dimmed backdrop.
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.55)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.visible = false
	_world_box.add_child(_dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_box.add_child(cc)
	cage = BattingCage.new()
	cage.swung.connect(_on_cage_swing)
	walk = WalkTrainer.new()
	walk.earned.connect(_on_minigame_bits)
	vision = VisionTrainer.new()
	vision.earned.connect(_on_minigame_bits)
	for g in [cage, walk, vision]:
		g.visible = false
		g.closed.connect(_on_minigame_closed)
		cc.add_child(g)
	return _world_box


# ===========================================================================
# Loop
# ===========================================================================

func _process(delta: float) -> void:
	_manual_cd = maxf(0.0, _manual_cd - delta)
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 1.0 / REFRESH_HZ
		_refresh()
	_tick_ticker(delta)
	_tick_mail(delta)


func _refresh() -> void:
	var st := Game.state
	_top.data.text = "%s bits" % Num.fmt(st.data)
	_reveal(_top.money, st.has("money"))
	_reveal(_top.income, st.has("money"))
	_reveal(_top.pop_box, st.has("venues"))
	_reveal(_top.ticker_bg, st.has("money"))
	_reveal(_top.panel_btn, st.has("games"))
	_reveal(_top.shop_btn, st.has("shop"))
	_reveal(_top.legend_btn, st.has("firmware") or st.legacy_points > 0)
	_reveal(_top.mail_btn, st.has("mail"))
	_reveal(_top.ach_btn, st.achievements.size() > 0)
	_refresh_goal()
	lab.refresh()
	_top.money.text = Num.money(st.money)
	_top.income.text = "+%s/s" % Num.money(st.total_income())
	_top.pop.text = "%s fans  ·  %s" % [Num.fmt(st.unique_fans()), Num.pct(st.popularity(), 4)]
	_top.pop_bar.value = st.popularity()
	var parts := []
	if st.slots_owned() > 0:
		var slot_names := []
		for sid in st.slot_assign:
			slot_names.append(st.track_name(sid) if sid != "" else "—")
		parts.append("Cores: %s" % ", ".join(slot_names))
	var buffs := []
	for k in st.buffs:
		buffs.append("x%s %s %ds" % [Num.fmt(st.buffs[k].mult), "bits" if k == "reps" else k, int(st.buffs[k].time)])
	if buffs.size() > 0:
		parts.append("⚡ " + ", ".join(buffs))
	_top.slots.text = "    ".join(parts)
	_top.legend_btn.text = "Firmware (%d)" % st.legacy_points if st.legacy_points > 0 else "Firmware"
	# Pulse the money counter on big jumps (lump sums, offline, scouts).
	if st.money > _last_money * 1.05 + 1.0 and _last_money > 0.0:
		Juice.pop(_top.money, 0.1)
	_last_money = st.money
	_top.ach_btn.text = "Achievements"
	_top.ach_btn.tooltip_text = "%d of %d earned" % [st.achievements.size(), Game.defs.achievements.size()]
	sport_panel.refresh()
	if _modal_refresh.is_valid():
		_modal_refresh.call()


## Show or hide a control. Something newly unlocked pops in, never just appears.
func _reveal(c: Control, show: bool) -> void:
	if c.visible == show:
		return
	c.visible = show
	if show:
		Juice.appear(c, 0.6)
		Juice.pop(c, 0.3)


# ===========================================================================
# Next goal: always says what to do next and what it unlocks
# ===========================================================================

func _build_goal_box() -> void:
	# Top center of the lab, clear of the toasts.
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.offset_top = 10
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.modulate.a = 0.95
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	v.add_child(UiKit.label("NEXT GOAL", 12, UiKit.ACCENT))
	_goal.text = UiKit.label("", 16)
	v.add_child(_goal.text)
	_goal.bar = UiKit.bar(DATA_COL, 8)
	_goal.bar.custom_minimum_size = Vector2(260, 8)
	v.add_child(_goal.bar)
	_goal.reward = UiKit.label("", 13, UiKit.GOOD)
	v.add_child(_goal.reward)
	_goal.box = p
	_world_box.add_child(p)


func _refresh_goal() -> void:
	var st := Game.state
	var m := st.next_milestone()
	if m.is_empty():
		_goal.box.visible = false
		return
	var val := st.achievement_value(m)
	var target := float(m.target)
	var progress := "%s / %s" % [Num.fmt(val), Num.fmt(target)]
	if m.type == "lifetime_money":
		progress = "%s / %s" % [Num.money(val), Num.money(target)]
	elif m.type in ["venue", "venue_any"]:
		progress = ""
	_goal.text.text = String(m.goal) + ("   " + progress if progress != "" else "")
	_goal.bar.value = clampf(val / target, 0.0, 1.0)
	_goal.reward.text = "Unlocks: %s" % m.reward


func _on_milestone(m: Dictionary) -> void:
	Sfx.play("unlock")
	Juice.screen_flash(_fx, Color(0.3, 0.9, 1.0, 0.25))
	var at: Vector2 = _goal.box.get_global_rect().get_center()
	Juice.burst(_fx, at, DATA_COL, 24, 140.0)
	Juice.float_text(_fx, at + Vector2(0, 40), "UNLOCKED: %s" % String(m.reward).to_upper(), UiKit.ACCENT, 26)
	Juice.pop(_goal.box, 0.3)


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

func _minigame_open() -> bool:
	return cage.visible or walk.visible or vision.visible


## A card in the lab was clicked: open its minigame, or run a quick drill for
## sports that don't have a minigame yet.
func _open_activity(id: String) -> void:
	if _minigame_open():
		return
	var game: Control = {"walking": walk, "vision": vision, "batting": cage}.get(id, null)
	if game != null:
		set_panel_open(false)
		_dim.visible = true
		_dim.modulate.a = 0.0
		create_tween().tween_property(_dim, "modulate:a", 1.0, 0.15)
		game.open()
		Juice.appear(game)
		return
	if _manual_cd > 0.0:
		return
	_manual_cd = 0.6
	Sfx.play("practice_%s" % id, 0.12)
	var gained := Game.state.manual_practice(id, 1.0)
	_on_minigame_bits(gained, lab.robot_global())


func _on_minigame_closed() -> void:
	var tw := create_tween()
	tw.tween_property(_dim, "modulate:a", 0.0, 0.15)
	tw.tween_callback(func(): _dim.visible = _minigame_open())


func _on_minigame_bits(gained: float, at: Vector2) -> void:
	Juice.float_text(_fx, at, "+%s bits" % Num.fmt(gained), DATA_COL, 16)
	Juice.pop(_top.data, 0.05)


## One swing in the cage: always exactly one swing, bits scaled by timing.
func _on_cage_swing(quality: float, tier: String) -> void:
	var st := Game.state
	var gained := st.manual_practice("baseball", quality)
	var center := cage.get_global_rect().get_center()
	var perfect := tier == "perfect"
	if tier != "whiff":
		Sfx.play("hit_perfect" if perfect else ("foul" if tier == "foul" else "hit_good"), 0.08)
	Juice.float_text(_fx, center + Vector2(0, -60), "+%s bits" % Num.fmt(gained), UiKit.ACCENT if perfect else DATA_COL, 22 if perfect else 16)
	if tier in ["perfect", "great", "good"]:
		st.stats.hits += 1
	if perfect:
		st.stats.perfect_hits += 1
		Juice.shake(cage, 5.0)
		Juice.burst(_fx, center, UiKit.ACCENT, 16, 90.0)


# ===========================================================================
# Mail (talent scout letters)
# ===========================================================================

func _tick_mail(delta: float) -> void:
	if not Game.state.has("mail"):
		return
	if _mail_left > 0.0:
		_mail_left -= delta
		_top.mail_btn.text = "Mail! %ds" % ceili(_mail_left)
		_top.mail_btn.modulate = Color(1.3, 1.15, 0.6) if int(_mail_left * 2.0) % 2 == 0 else Color.WHITE
		if _mail_left <= 0.0:
			_mail_left = 0.0
			_mail_timer = randf_range(MAIL_MIN, MAIL_MAX)
			_top.mail_btn.text = "Mail"
			_top.mail_btn.modulate = Color.WHITE
			_toast("A scout's letter went unanswered. They'll write again.", "info")
		return
	_mail_timer -= delta
	if _mail_timer <= 0.0:
		_mail_left = MAIL_EXPIRES
		_mail_letter = randi() % SCOUT_LETTERS.size()
		_mail_offer = Game.state.roll_scout()
		Sfx.play("mail")
		Juice.pop(_top.mail_btn, 0.3)
		_toast("You've got mail! A scout has an offer.", "gold")


func _open_mail() -> void:
	if _mail_left <= 0.0:
		_open_modal("Mail", func(body: VBoxContainer) -> Callable:
			body.add_child(UiKit.label("No letters right now. Scouts write every few minutes.", 15))
			return Callable(), 460.0)
		return
	var letter: Array = SCOUT_LETTERS[_mail_letter]
	_open_modal("A letter for you", func(body: VBoxContainer) -> Callable:
		body.add_child(UiKit.label("From: %s" % letter[0], 13, UiKit.TEXT_DIM))
		var text := UiKit.label(letter[1], 16)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 420
		body.add_child(text)
		body.add_child(UiKit.label("THE OFFER", 13, UiKit.ACCENT))
		body.add_child(UiKit.label(String(_mail_offer.get("offer", "")), 18, UiKit.GOOD))
		body.add_child(UiKit.button("Accept", func() -> Variant:
			if _mail_left <= 0.0:
				_close_modal()
				return false
			_mail_left = 0.0
			_mail_timer = randf_range(MAIL_MIN, MAIL_MAX)
			_top.mail_btn.text = "Mail"
			_top.mail_btn.modulate = Color.WHITE
			var reward := Game.state.claim_scout(_mail_offer)
			Sfx.play("scout")
			Juice.screen_flash(_fx, Color(1, 0.85, 0.2, 0.25))
			_close_modal()
			return reward, "open"))
		return Callable(), 480.0)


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
	# Fill in the content once now, so the window is sized to it (not to empty labels).
	if _modal_refresh.is_valid():
		_modal_refresh.call()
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
	elif event.is_action_pressed("cancel") and _panel_open and not _minigame_open():
		set_panel_open(false)
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	# Tab toggles the sport panel. Handled here (before the GUI) because Tab
	# would otherwise just move keyboard focus between buttons.
	if event.is_action_pressed("toggle_panel") and not event.is_echo():
		if _modal_open() or _minigame_open() or (_dev != null and _dev.is_open) or not Game.state.has("games"):
			return
		set_panel_open(not _panel_open)
		get_viewport().set_input_as_handled()


## Slide the sport panel in or out over the right side of the lab.
func set_panel_open(open: bool) -> void:
	if open == _panel_open:
		return
	_panel_open = open
	_top.panel_btn.set_pressed_no_signal(open)
	Sfx.play("open" if open else "close")
	if _panel_tw != null and _panel_tw.is_valid():
		_panel_tw.kill()
	_panel_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var left := -PANEL_W if open else 0.0
	if open:
		sport_panel.visible = true
		sport_panel.refresh()
	_panel_tw.tween_property(sport_panel, "offset_left", left, 0.22)
	_panel_tw.tween_property(sport_panel, "offset_right", left + PANEL_W, 0.22)
	# Toasts move out from under the panel.
	_panel_tw.tween_property(_toasts, "offset_right", -12.0 - (PANEL_W if open else 0.0), 0.22)
	_panel_tw.tween_property(_toasts, "offset_left", -320.0 - (PANEL_W if open else 0.0), 0.22)
	if not open:
		_panel_tw.chain().tween_callback(func(): sport_panel.visible = _panel_open)


## Open the panel on a sport (or "practice") tab.
func show_panel(tab: String) -> void:
	sport_panel.select(tab)
	set_panel_open(true)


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


func _open_shop(tab: String = "") -> void:
	_open_modal("Shop", func(body: VBoxContainer) -> Callable:
		var shop := ShopView.new()
		if tab != "":
			shop.tab = tab
		shop.sport_bought.connect(func(sid): _close_modal(); show_panel(sid))
		body.add_child(shop)
		return shop.refresh, 820.0)


func _open_legends() -> void:
	_open_modal("Firmware Tree", func(body: VBoxContainer) -> Callable:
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
		legend.add_child(UiKit.label("Branches open with firmware upgrades.", 13, UiKit.TEXT_DIM))
		body.add_child(legend)
		return func():
			pts.text = "%d Firmware points" % Game.state.legacy_points, 1120.0)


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
			# Only stats for things you've unlocked.
			var lines := [
				"Time played: %s" % Num.duration(s.play_time),
				"Data bits learned: %s" % Num.fmt(st.data_lifetime),
				"Walks finished: %d  (falls %d)" % [s.get("walk_finishes", 0), s.get("falls", 0)],
			]
			if st.has("vision"):
				lines.append("Vision locks: %d" % s.get("locks", 0))
			if st.has("batting"):
				lines.append("Swings: %s  (hits %d, perfect %d)" % [Num.fmt(st.sports.baseball.get("swings", 0)), s.hits, s.perfect_hits])
			if st.has("games"):
				lines.append("Games: %s  (won %s)" % [Num.fmt(s.matches), Num.fmt(s.wins)])
			if st.has("money"):
				lines.append("Money earned: %s" % Num.money(st.lifetime_money))
				lines.append("Achievement bonus: +%s income" % Num.pct(st.hype()))
			if st.has("mail"):
				lines.append("Scout letters answered: %d" % s.scouts)
			if st.has("dog"):
				lines.append("Times you pet the dog: %d" % s.get("pets", 0))
			if st.has("firmware"):
				lines.append("Firmware upgrades: %d" % s.retirements)
			lines.append("Offline earnings cap: %s" % Num.duration(st.offline_cap_seconds()))
			lbl.text = "\n".join(lines))


func _confirm_reset() -> void:
	_open_modal("Wipe save?", func(body: VBoxContainer) -> Callable:
		body.add_child(UiKit.label("This deletes your save file and starts over with a brand-new robot. It cannot be undone.", 15))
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
	_open_modal("Upgrade %s firmware to v%d.0?" % [s.name, int(st.sports[sid].times_retired) + 2], func(body: VBoxContainer) -> Callable:
		body.add_child(UiKit.label("You will earn +%d Firmware points for the Firmware Tree." % st.legacy_preview(sid), 18, UiKit.ACCENT))
		body.add_child(UiKit.label("Wipes: the robot's %s skill, venue (back to the start) and %s parts.\nKept: diehard fans (they spend %s until the robot wins them back), %s of casual fans, everything in other sports, your money and your Firmware Tree." % [s.name, s.name, Num.pct(GameState.DIEHARD_SPEND_AFTER_RETIRE), Num.pct(1.0 - GameState.CASUAL_FADE)], 14))
		var group_buttons := []
		if choices.size() > 0:
			body.add_child(UiKit.hsep())
			body.add_child(UiKit.label("CHOOSE THE NEW FIRMWARE'S FOCUS", 13, UiKit.ACCENT))
			body.add_child(UiKit.label("Choose one sport. Its Firmware Tree branch opens, and if you don't own the sport yet, you get it free. You can open %d branch per firmware upgrade." % GameState.BRANCH_PICKS_PER_RETIREMENT, 13, UiKit.TEXT_DIM))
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
		h.add_child(UiKit.button("Flash firmware", func():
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
	st.data = 5000.0
	st.data_lifetime = 9000.0
	st.milestone = st.defs.milestones.size()
	for m in st.defs.milestones:
		for f in m.unlocks:
			st.features[f] = true
	st.sports.baseball.reps = GameState.reps_for_level(30)
	st.sports.baseball.venue = 3
	st.sports.baseball.casual = 180000.0
	st.sports.baseball.diehard = 9000.0
	st.sports.baseball.equipment = {"gloves": 14, "machine": 6, "jersey": 4, "hotdog": 3, "socks": 2}
	st.open_branch("golf")
	st.sports.golf.reps = GameState.reps_for_level(14)
	st.sports.golf.venue = 2
	st.sports.golf.casual = 12000.0
	st.upgrades = {"practice_slot": 2, "agent": 3, "league": 1, "gyro": 2, "actuators": 1, "lens": 1}
	st.slot_assign = ["baseball", "golf"]
	st.systems.walking = GameState.reps_for_level(9)
	st.systems.vision = GameState.reps_for_level(7)
	for id in ["hub_reps", "hub_money", "hub_fans", "baseball_root", "baseball_t1", "baseball_b1", "golf_root", "hub_couch"]:
		st.tree[id] = true
	Game.set_process(true)
	match String(args.get("view", "")):
		"tree": _open_legends()
		"cage":
			_open_activity("batting")
			cage.auto_swing = args.has("autoswing")
		"walk":
			_open_activity("walking")
			walk.auto_play = args.has("auto")
		"vision":
			_open_activity("vision")
			vision.auto_play = args.has("auto")
		"retire": _confirm_retire("baseball")
		"shop": _open_shop("baseball")
		"panel": show_panel("baseball")
		"golf": show_panel("golf")
		"curling": show_panel("curling")
		"practice": show_panel("practice")
		"stats": _open_stats()
		"mail":
			_mail_timer = 0.1
			get_tree().create_timer(0.5).timeout.connect(_open_mail)
		"pet":
			get_tree().create_timer(1.0).timeout.connect(lab._pet_dog)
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
		"selected_sport_tab": sport_panel.sport_id,
		"minigame_open": "batting" if cage.visible else ("walking" if walk.visible else ("vision" if vision.visible else "")),
		"walk_position": walk.sim.x if walk.visible else -1.0,
		"robot_thought": lab.thought(),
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
	Juice.float_text(_fx, get_global_rect().get_center(), "FIRMWARE UPDATED  +%d FP" % points, UiKit.ACCENT, 34)
	Juice.burst(_fx, get_global_rect().get_center(), UiKit.ACCENT, 30, 200.0)
	Juice.pop(_top.legend_btn, 0.25)
	if branch != "":
		sport_panel.select(branch)


func _on_sport_unlocked(sid: String) -> void:
	Sfx.play("unlock")
	Juice.screen_flash(_fx, Color(0.6, 1, 0.6, 0.3))
	Juice.float_text(_fx, lab.robot_global(), "NEW SPORT: %s!" % Game.defs.sport_by_id[sid].name, UiKit.ACCENT, 24)


func _show_offline(summary: Dictionary) -> void:
	_open_modal("While you were away", func(body: VBoxContainer) -> Callable:
		body.add_child(UiKit.label("You were gone %s." % Num.duration(summary.seconds), 15))
		body.add_child(UiKit.label("+%s bits" % Num.fmt(summary.get("bits", 0.0)), 22, DATA_COL))
		if Game.state.has("money"):
			body.add_child(UiKit.label("+%s" % Num.money(summary.money), 26, UiKit.ACCENT))
			body.add_child(UiKit.label("+%s fans" % Num.fmt(summary.fans), 18, UiKit.GOOD))
		if summary.capped:
			body.add_child(UiKit.label("Capped at %s." % Num.duration(Game.state.offline_cap_seconds()), 13, UiKit.TEXT_DIM))
		body.add_child(UiKit.button("Back to the lab", _close_modal))
		return Callable(), 460.0)


func _show_welcome() -> void:
	_open_modal("Welcome to Sportfolio", func(body: VBoxContainer) -> Callable:
		body.add_child(UiKit.label("You are a robot. You know nothing about sports. Yet.", 16))
		body.add_child(UiKit.label("Not even walking. Let's start there:\nclick the Gait Trainer.", 15, UiKit.TEXT_DIM))
		body.add_child(UiKit.button("Power on!", _close_modal))
		return Callable(), 460.0)
