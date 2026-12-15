extends Node

const PATH := "res://assets/audio/"
const TRACKS := {
	"menu": "menu.ogg",
	"game": "musica.wav",
}
const VOLUME_DB := -14.0
const FADE := 1.0

var streams := {}
var player: AudioStreamPlayer
var current := ""
var tween: Tween
var pending_track := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # sigue sonando aunque pauses
	player = AudioStreamPlayer.new()
	player.bus = "Music"
	player.volume_db = -80.0
	add_child(player)
	player.finished.connect(_on_finished)

	for key in TRACKS:
		var path: String = PATH + TRACKS[key]
		if ResourceLoader.exists(path):
			var s: AudioStream = load(path)
			_enable_loop(s)
			streams[key] = s
		else:
			push_warning("Falta la música: " + path)


func _enable_loop(s: AudioStream) -> void:
	if s is AudioStreamOggVorbis:
		s.loop = true
	elif s is AudioStreamMP3:
		s.loop = true
	elif s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = s.get_length() * s.mix_rate


# Seguro extra: si la canción termina por cualquier razón, vuelve a empezar
func _on_finished() -> void:
	if current != "":
		player.play()


func play(track: String) -> void:
	if track == current and player.playing:
		return
	if not streams.has(track):
		return
	current = track
	pending_track = track
	if tween:
		tween.kill()
	tween = create_tween()
	if player.playing:
		tween.tween_property(player, "volume_db", -80.0, FADE * 0.5)
	tween.tween_callback(_start_pending)
	tween.tween_property(player, "volume_db", VOLUME_DB, FADE)


func _start_pending() -> void:
	player.stream = streams[pending_track]
	player.volume_db = -80.0
	player.stream_paused = false
	player.play()


func stop() -> void:
	current = ""
	if tween:
		tween.kill()
	tween = create_tween()
	tween.tween_property(player, "volume_db", -80.0, FADE * 0.5)
	tween.tween_callback(_finish_stop)
	
func pause() -> void:
	player.stream_paused = true


func resume() -> void:
	player.stream_paused = false


func _finish_stop() -> void:
	player.stop()
	player.stream_paused = false
