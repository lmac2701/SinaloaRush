
extends Control
## Menú principal - Sinaloa Rush (Godot 4.x)

signal iniciar_juego

@export_file("*.tscn") var escena_juego := "res://scenes/main.tscn"

@onready var dim: Control = $Dim
@onready var best_label: Label = $VBoxContainer/BestLabel
@onready var settings_menu = $SettingsMenu
@onready var play_button: BaseButton = $VBoxContainer2/PlayButton
@onready var settings_button: BaseButton = $VBoxContainer2/SettingsButton
@onready var quit_button: BaseButton = $VBoxContainer2/QuitButton


func _ready() -> void:
	# Orden de dibujo
	move_child(dim, -1)
	move_child(settings_menu, -1)

	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.hide()
	settings_menu.hide()

	play_button.pressed.connect(_on_play_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

	# La capa oscura se muestra/oculta con ajustes
	settings_menu.visibility_changed.connect(_on_settings_visibility_changed)

	# En iOS y web se oculta el botón de salir
	if OS.has_feature("ios") or OS.has_feature("web"):
		quit_button.hide()
		
	MusicManager.stop()
	set_mejor_puntaje(GameManager.best_score)


func _on_play_pressed() -> void:
	iniciar_juego.emit()

	if escena_juego == "" or not ResourceLoader.exists(escena_juego):
		push_warning("MainMenu: no encuentro la escena de juego: '%s'" % escena_juego)
		return

	LoadingScreen.go_to(get_tree(), escena_juego)


func _on_settings_pressed() -> void:
	dim.show()
	settings_menu.show()


func _on_settings_visibility_changed() -> void:
	dim.visible = settings_menu.visible


func _on_quit_pressed() -> void:
	get_tree().quit()


## Mostrar el récord en el menú
func set_mejor_puntaje(valor: int) -> void:
	best_label.text = "Mejor Puntuación: %d" % valor
