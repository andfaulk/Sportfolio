extends Node
## Global singleton: owns the GameState, ticks it, saves and loads.

const SAVE_PATH := "user://save.json"
const AUTOSAVE_SECONDS := 30.0

var defs: GameDefs
var state: GameState
var offline_summary: Dictionary = {}
var _save_timer := 0.0


func _ready() -> void:
	defs = GameDefs.new()
	state = GameState.new(defs)
	load_game()
	get_tree().set_auto_accept_quit(false)


func _process(delta: float) -> void:
	state.tick(delta)
	_save_timer += delta
	if _save_timer >= AUTOSAVE_SECONDS:
		_save_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
		get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


func save_game() -> void:
	if has_meta("demo"):
		return   # debug demo state must never overwrite a real save
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Could not write save: %s" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(state.to_dict()))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data: Variant = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Save file unreadable; starting fresh.")
		return
	state.from_dict(data)
	var elapsed := Time.get_unix_time_from_system() - float(data.get("saved_at", Time.get_unix_time_from_system()))
	offline_summary = state.simulate_offline(elapsed)


## Wipe the save and restart from scratch.
func hard_reset() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	state = GameState.new(defs)
	offline_summary = {}
	get_tree().reload_current_scene()
