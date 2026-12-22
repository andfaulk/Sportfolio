class_name SportPanel
extends PanelContainer
## Slide-out panel for the selected sport. Kept short on purpose (dev note:
## "too many words, too many sections"): a section only appears once its
## feature is unlocked, and each section is one or two lines plus a button.
## Details live in tooltips. Rebuilt when you switch sport or unlock something.

signal request_retire(sport_id: String)
signal request_shop(tab: String)
signal request_close

const SKILL_COL := Color("#4dd0e1")

var sport_id := "baseball"

var _tabs: HBoxContainer
var _tab_buttons: Dictionary = {}
var _body: VBoxContainer
var _refs: Dictionary = {}
var _layout_key := ""     # what the current layout was built for; rebuild when it changes


func _ready() -> void:
	custom_minimum_size = Vector2(440, 0)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	add_child(outer)
	_tabs = HBoxContainer.new()
	outer.add_child(_tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	scroll.add_child(_body)
	Game.state.retired.connect(func(_a, _b, _c): _rebuild())
	Game.state.match_played.connect(_on_match)
	_rebuild()


## Features, owned sports and cores decide the layout. Any change rebuilds it.
func _current_key() -> String:
	var st := Game.state
	var owned := []
	for s in Game.defs.sports:
		if st.sports[s.id].unlocked:
			owned.append(s.id)
	return "%s|%s|%d|%s" % [",".join(st.features.keys()), ",".join(owned), st.slots_owned(), ",".join(st.tracks())]


func _show_practice_tab() -> bool:
	return Game.state.slots_owned() > 0 and Game.state.tracks().size() > 1


func _rebuild() -> void:
	_layout_key = _current_key()
	if sport_id == "practice" and not _show_practice_tab():
		sport_id = "baseball"
	_build_tabs()
	_build()


## One tab per sport you own, plus Practice once there's a choice to make.
func _build_tabs() -> void:
	for c in _tabs.get_children():
		c.queue_free()
	_tab_buttons.clear()
	var ids := []
	for s in Game.defs.sports:
		if Game.state.sports[s.id].unlocked:
			ids.append([s.id, s.name])
	if _show_practice_tab():
		ids.append(["practice", "Practice"])
	for pair in ids:
		var b := UiKit.button(pair[1], select.bind(pair[0]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.custom_minimum_size.x = 60
		b.toggle_mode = true
		b.button_pressed = pair[0] == sport_id
		_tabs.add_child(b)
		_tab_buttons[pair[0]] = b
	var x := UiKit.button("×", func(): request_close.emit(), "")
	x.tooltip_text = "Hide the panel (Tab or Esc)"
	x.custom_minimum_size.x = 34
	_tabs.add_child(x)


func select(sid: String) -> void:
	var changed := sid != sport_id
	sport_id = sid
	for k in _tab_buttons:
		_tab_buttons[k].button_pressed = k == sid
	_build()
	if changed:
		Juice.appear(_body, 0.97)


func _build() -> void:
	for c in _body.get_children():
		c.queue_free()
	_refs.clear()
	if sport_id == "practice":
		_build_practice()
		return
	var st := Game.state
	var s: Dictionary = Game.defs.sport_by_id[sport_id]
	if not st.sports[sport_id].unlocked:
		_body.add_child(UiKit.label(s.name, 24))
		_body.add_child(UiKit.button("Buy %s in the Shop" % s.name, func(): request_shop.emit("sports"), "open"))
		return
	_body.add_child(UiKit.label(s.name, 24))

	var skill := UiKit.section("Skill")
	_refs.skill = UiKit.label("", 16)
	skill.add_child(_refs.skill)
	_refs.skill_bar = UiKit.bar(SKILL_COL)
	skill.add_child(_refs.skill_bar)
	_body.add_child(skill)

	if st.has("games"):
		var games := UiKit.section("Games")
		_refs.match = UiKit.label("", 15)
		games.add_child(_refs.match)
		_refs.match_bar = UiKit.bar(UiKit.ACCENT, 8)
		games.add_child(_refs.match_bar)
		_refs.play = UiKit.button("", _on_play, "whistle")
		_refs.play.custom_minimum_size = Vector2(0, 40)
		games.add_child(_refs.play)
		_body.add_child(games)

	if st.has("venues"):
		var venue := UiKit.section("Venue")
		_refs.venue = UiKit.label("", 15)
		venue.add_child(_refs.venue)
		_refs.climb = UiKit.button("", _on_climb)
		venue.add_child(_refs.climb)
		_body.add_child(venue)

	if st.has("money"):
		var fans := UiKit.section("Fans")
		_refs.fans = UiKit.label("", 15)
		fans.add_child(_refs.fans)
		_refs.fans_bar = UiKit.bar(Color("#9b59b6"), 8)
		fans.add_child(_refs.fans_bar)
		_body.add_child(fans)
		_refs.parts = UiKit.button("", func(): request_shop.emit(sport_id), "open")
		_body.add_child(_refs.parts)

	if st.has("firmware"):
		var fw := UiKit.section("Firmware")
		_refs.retire = UiKit.button("", func(): request_retire.emit(sport_id), "open")
		_refs.retire.tooltip_text = "Wipes this sport's skill, venue and parts for Firmware points.\nKeeps your money, other sports and most fans."
		fw.add_child(_refs.retire)
		_body.add_child(fw)
	refresh()


func _on_climb() -> Variant:
	if not Game.state.climb(sport_id):
		return false
	_build.call_deferred()
	return "Welcome to the %s!" % Game.defs.venue(Game.state.sports[sport_id].venue).name


func _on_play() -> Variant:
	if not Game.state.start_match(sport_id):
		return false
	refresh()
	return "Play ball!"


# ===========================================================================
# Practice tab: choose which sports the processor cores train
# ===========================================================================

func _build_practice() -> void:
	_body.add_child(UiKit.label("Practice", 24))
	_refs.slots = UiKit.label("", 16, UiKit.ACCENT)
	_body.add_child(_refs.slots)
	_refs.prac_rows = []
	for id in Game.state.tracks():
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 3)
		var btn := UiKit.button("", _toggle_practice.bind(id))
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(0, 40)
		box.add_child(btn)
		var bar := UiKit.bar(SKILL_COL, 8)
		box.add_child(bar)
		_body.add_child(box)
		_refs.prac_rows.append({"sid": id, "box": box, "btn": btn, "bar": bar})
	refresh()


func _toggle_practice(sid: String) -> Variant:
	var st := Game.state
	var r := st.toggle_core(sid)
	if r == "busy":
		st.notify.emit("All cores are busy. Turn one off first, or buy another core.", "info")
		return false
	refresh()
	return "Practicing!" if r == "on" else "Stopped"


func _refresh_practice() -> void:
	var st := Game.state
	var used := st.slots_owned() - st.slot_assign.count("")
	_refs.slots.text = "Cores in use: %d / %d" % [used, st.slots_owned()]
	for r in _refs.prac_rows:
		var sid: String = r.sid
		var on := st.slot_assign.has(sid)
		var name := st.track_name(sid)
		r.btn.button_pressed = on
		r.btn.text = "%s  ·  Lv %d  ·  %s" % [name, st.skill(sid), ("+%s bits/s ✓" % Num.fmt(st.reps_rate(sid))) if on else "off"]
		r.bar.value = st.skill_progress(sid)
		r.box.modulate.a = 1.0 if on else 0.55


func refresh() -> void:
	if not is_inside_tree():
		return
	if _current_key() != _layout_key:
		_rebuild()
		Juice.appear(_body, 0.95)
		return
	var st := Game.state
	if sport_id == "practice":
		if _refs.has("prac_rows"):
			_refresh_practice()
		return
	if not _refs.has("skill"):
		return
	var sp: Dictionary = st.sports[sport_id]
	var lvl := st.skill(sport_id)
	var rate := st.reps_rate(sport_id)
	_refs.skill.text = "Level %d   ·   %s / %s bits%s" % [lvl, Num.fmt(sp.reps), Num.fmt(GameState.reps_for_level(lvl + 1)),
		("   ·   +%s/s" % Num.fmt(rate)) if rate > 0.0 else ""]
	_refs.skill_bar.value = st.skill_progress(sport_id)

	if _refs.has("match"):
		_refs.match.text = "Win chance %s   ·   %s" % [Num.pct(st.win_chance(sport_id)), sp.results if sp.results != "" else "no games yet"]
		_refs.match_bar.value = sp.match_timer / st.match_time(sport_id)
		var prize := "Win: +%s fans" % Num.fmt(st.fans_per_win(sport_id))
		if st.has("money"):
			prize += ", +%s" % Num.money(st.win_purse(sport_id))
		_refs.play.tooltip_text = prize
		if st.has_league():
			_refs.play.text = "League games play on their own"
			_refs.play.disabled = true
		elif sp.playing:
			_refs.play.text = "Game in progress..."
			_refs.play.disabled = true
		else:
			_refs.play.text = "Play a pickup game"
			_refs.play.disabled = false

	if _refs.has("venue"):
		var v: Dictionary = Game.defs.venue(sp.venue)
		_refs.venue.text = v.name
		if sp.venue >= Game.defs.max_venue():
			_refs.climb.text = "Top venue reached"
			_refs.climb.disabled = true
		else:
			var nv: Dictionary = Game.defs.venue(sp.venue + 1)
			var req := st.venue_skill_req(sport_id)
			_refs.climb.text = "Climb to %s  ·  Skill %d%s  ·  %s" % [nv.name, req, " ✓" if lvl >= req else "", Num.money(st.venue_cost(sport_id))]
			_refs.climb.disabled = not st.can_climb(sport_id)

	if _refs.has("fans"):
		var fans: float = sp.casual + sp.diehard
		var cap := st.casual_cap(sport_id) + st.diehard_cap(sport_id)
		_refs.fans.text = "%s fans   ·   %s/s" % [Num.fmt(fans), Num.money(st.income(sport_id))]
		_refs.fans_bar.value = minf(1.0, fans / cap)
		_refs.fans.tooltip_text = "%s diehard fans%s" % [Num.fmt(sp.diehard), "" if sp.diehard_spend >= 1.0 else " (sulking: spend %s)" % Num.pct(sp.diehard_spend)]
		var owned := 0
		for item in Game.defs.equipment.get(sport_id, []):
			owned += int(sp.equipment.get(item.id, 0))
		_refs.parts.text = "Robot parts (%d)  ·  Shop" % owned

	if _refs.has("retire"):
		var v: String = "v%d.0" % (sp.times_retired + 1)
		if st.can_retire(sport_id):
			_refs.retire.text = "Upgrade firmware %s  ·  +%d FP" % [v, st.legacy_preview(sport_id)]
			_refs.retire.disabled = false
		else:
			_refs.retire.text = "Firmware %s  ·  upgrade at %s" % [v, Game.defs.venue(GameState.RETIRE_MIN_VENUE).name]
			_refs.retire.disabled = true


func _on_match(sid: String, won: bool, _fans: float) -> void:
	if sid != sport_id or not _refs.has("match"):
		return
	Juice.flash(_refs.match, Color(0.8, 1.6, 0.8) if won else Color(1.6, 0.8, 0.8))
	if won and _refs.has("fans"):
		Juice.pop(_refs.fans, 0.04)
