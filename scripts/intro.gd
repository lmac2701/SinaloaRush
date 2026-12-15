extends Control

const NEXT_SCENE := "res://scenes/ui/cinematic.tscn"
const FADE_IN := 1.2
const HOLD := 1.8
const FADE_OUT := 1.2
const INPUT_GRACE_MS := 600    # ignora toques en los primeros 0.6 s
const MIN_SHOW_MS := 2500      # el avance automático nunca ocurre antes de esto

@onready var team_image: TextureRect = $TeamImage

var changing := false
var start_ms := 0


func _ready() -> void:
	start_ms = Time.get_ticks_msec()
	team_image.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(team_image, "modulate:a", 1.0, FADE_IN)
	tween.tween_interval(HOLD)
	tween.tween_property(team_image, "modulate:a", 0.0, FADE_OUT)
	tween.tween_callback(_auto_next)


func _input(event: InputEvent) -> void:
	var touched: bool = event is InputEventScreenTouch and event.pressed
	# Teclas solo en PC: en Android llegan eventos de teclas que no son del jugador
	var key: bool = OS.has_feature("pc") and event is InputEventKey and event.pressed and not event.echo
	if not (touched or key):
		return
	if Time.get_ticks_msec() - start_ms < INPUT_GRACE_MS:
		print("[intro] toque ignorado (gracia): ", event.as_text())
		return
	get_viewport().set_input_as_handled()
	_go_next("toque")


func _auto_next() -> void:
	var left := MIN_SHOW_MS - (Time.get_ticks_msec() - start_ms)
	if left > 0:
		await get_tree().create_timer(left / 1000.0).timeout
	_go_next("tiempo")


func _go_next(reason := "") -> void:
	if changing:
		return
	changing = true
	print("[intro] salta por: ", reason, " a los ", Time.get_ticks_msec() - start_ms, " ms")
	get_tree().change_scene_to_file(NEXT_SCENE)
