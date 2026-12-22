class_name DevNotes
extends CanvasLayer
## DEBUG BUILDS ONLY. Press F1 to snapshot the screen and leave a note.
## Saves <timestamp>.png + <timestamp>.json into .devnotes/ (project root when
## run from the editor, user://devnotes otherwise) for Claude Code to process.
## main.gd only adds this node when OS.is_debug_build() is true, and the F1
## key is read directly here (no InputMap action), so nothing ships to players.

signal opened
signal closed

const MAX_LOG_LINES := 40

var is_open := false
var context_provider: Callable = Callable()   # returns a Dictionary of extra context

var _shot: Image
var _panel: PanelContainer
var _thumb: TextureRect
var _text: TextEdit
var _status: Label
var _logger: DevLogger


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_logger = DevLogger.new()
	OS.add_logger(_logger)
	_build()


func _exit_tree() -> void:
	if _logger != null:
		OS.remove_logger(_logger)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(520, 0)
	_panel.add_theme_stylebox_override("panel", _style())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	var title := Label.new()
	title.text = "DEV NOTE  (F1)"
	title.add_theme_color_override("font_color", Color("#f1c40f"))
	v.add_child(title)
	_thumb = TextureRect.new()
	_thumb.custom_minimum_size = Vector2(496, 279)
	_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(_thumb)
	_text = TextEdit.new()
	_text.custom_minimum_size = Vector2(496, 90)
	_text.placeholder_text = "What's wrong or what should change? (Enter saves, Shift+Enter new line, Esc cancels)"
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.gui_input.connect(_on_text_input)
	v.add_child(_text)
	var h := HBoxContainer.new()
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.modulate = Color(1, 1, 1, 0.6)
	h.add_child(_status)
	var cancel := Button.new()
	cancel.text = "Cancel (Esc)"
	cancel.pressed.connect(close)
	h.add_child(cancel)
	var send := Button.new()
	send.text = "Save note (Enter)"
	send.pressed.connect(_save)
	h.add_child(send)
	v.add_child(h)
	dim.visible = false
	dim.name = "Dim"
	add_child(dim)
	add_child(_panel)


func _style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#10161f")
	s.border_color = Color("#f1c40f")
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(12)
	return s


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F1 and not is_open:
			open()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_ESCAPE and is_open:
			close()
			get_viewport().set_input_as_handled()


func open() -> void:
	# Grab the last rendered frame BEFORE the overlay becomes visible.
	_shot = get_viewport().get_texture().get_image()
	_thumb.texture = ImageTexture.create_from_image(_shot)
	_text.text = ""
	_status.text = "%dx%d screenshot attached" % [_shot.get_width(), _shot.get_height()]
	get_node("Dim").visible = true
	_panel.visible = true
	_panel.reset_size()
	_panel.position = (get_viewport().get_visible_rect().size - _panel.size) * 0.5
	is_open = true
	_text.grab_focus()
	opened.emit()


func close() -> void:
	is_open = false
	_panel.visible = false
	get_node("Dim").visible = false
	_text.release_focus()
	closed.emit()


func _on_text_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not event.shift_pressed:
		_text.accept_event()
		_save()


static func notes_dir() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://.devnotes")
	return ProjectSettings.globalize_path("user://devnotes")


func _save() -> void:
	var note := _text.text.strip_edges()
	if note == "":
		_status.text = "Type a note first."
		return
	var dir := notes_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	stamp += "_%03d" % (Time.get_ticks_msec() % 1000)
	var png_path := dir.path_join(stamp + ".png")
	var json_path := dir.path_join(stamp + ".json")
	if _shot != null:
		_shot.save_png(png_path)
	var data := {
		"timestamp": Time.get_datetime_string_from_system(false, true),
		"note": note,
		"screenshot": stamp + ".png",
		"scene": get_tree().current_scene.scene_file_path if get_tree().current_scene else "",
		"window_size": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y],
		"engine": Engine.get_version_info().string,
		"recent_log": _logger.recent(),
		"status": "new",
	}
	if context_provider.is_valid():
		data.merge(context_provider.call())
	var f := FileAccess.open(json_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	print("[devnotes] saved ", json_path)
	close()


## Captures engine/script errors and warnings so notes include recent logs.
class DevLogger extends Logger:
	var _lines: Array[String] = []
	var _mutex := Mutex.new()

	func _log_message(message: String, error: bool) -> void:
		if error:
			_push("ERR " + message.strip_edges())

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		var kind := "WARNING" if error_type == ERROR_TYPE_WARNING else "ERROR"
		var msg := rationale if rationale != "" else code
		_push("%s %s (%s:%d in %s)" % [kind, msg, file, line, function])

	func _push(s: String) -> void:
		_mutex.lock()
		_lines.append(s)
		if _lines.size() > MAX_LOG_LINES:
			_lines.pop_front()
		_mutex.unlock()

	func recent() -> Array:
		_mutex.lock()
		var out := _lines.duplicate()
		_mutex.unlock()
		return out
