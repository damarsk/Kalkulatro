extends Node
## Pemutar BGM global yang bertahan selama pergantian layar.

const MAIN_TRACK: AudioStreamWAV = preload("res://audio/music/main.wav")
const SHOP_TRACK: AudioStreamWAV = preload("res://audio/music/chill.wav")

var _player: AudioStreamPlayer
var _current_track: AudioStreamWAV


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "MusicPlayer"
	_player.bus = "Music"
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_player.finished.connect(_on_track_finished)
	add_child(_player)


func play_main() -> void:
	_play_track(MAIN_TRACK)


func play_shop() -> void:
	_play_track(SHOP_TRACK)


func stop() -> void:
	_current_track = null
	_player.stop()


func _play_track(track: AudioStreamWAV) -> void:
	# Paksa mode maju/forward walaupun nilai mode import berbeda.
	track.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_current_track = track
	_player.stop()
	_player.stream = track
	_player.play()


func _on_track_finished() -> void:
	if _current_track != null:
		_player.play()
