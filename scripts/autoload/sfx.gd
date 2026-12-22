extends Node
## Sound-effect hook points. Call Sfx.play("key"). If
## res://assets/sfx/<key>.ogg (or .wav) exists it plays; otherwise silent.
## Every key used in the game is listed in assets/ASSET_LIST.md.

const POOL_SIZE := 8

var volume_db := -6.0
var _players: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _next := 0


func _ready() -> void:
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(key: String, pitch_jitter: float = 0.05) -> void:
	var stream := _stream(key)
	if stream == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


func _stream(key: String) -> AudioStream:
	if _cache.has(key):
		return _cache[key]
	var s: AudioStream = null
	for ext in ["ogg", "wav", "mp3"]:
		var path := "res://assets/sfx/%s.%s" % [key, ext]
		if ResourceLoader.exists(path):
			s = load(path)
			break
	_cache[key] = s
	return s
