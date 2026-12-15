
extends CanvasLayer

@onready var label: Label = $SushiLabel
@onready var game_over_panel: Control = $GameOverPanel
@onready var retry_button: Button = $GameOverPanel/RetryButton
@onready var score_label: Label = $ScoreLabel
@onready var result_label: Label = $GameOverPanel/ResultLabel
@onready var best_label: Label = $GameOverPanel/BestLabel
@onready var chef_warning: Label = $ChefWarning
@onready var powerup_label: Label = $PowerUpLabel

@onready var pause_button: Button = $PauseButton
@onready var pause_panel: Control = $PausePanel
@onready var resume_button: Button = $PausePanel/ResumeButton
@onready var restart_button: Button = $PausePanel/RestartButton
@onready var main_menu_button: Button = $PausePanel/MainMenuButton

@onready var settings_button: Button = $PausePanel/SettingsButton
@onready var settings_menu: SettingsMenu = $SettingsMenu
@onready var game_over_bg: Control = get_node_or_null("GameOverBackground")
@onready var zone_label: Label = $ZoneLabel

# Elementos que desaparecerán al terminar la partida
@onready var texture_rect_2: TextureRect = $TextureRect2
@onready var texture_rect_3: TextureRect = $TextureRect3
@onready var IconoSushi: Sprite2D = $IconoSushi


const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const POWERUP_TYPES := ["magnet", "chili", "fly"]
const ICON_SIZE := 100

@export var sushi_icon: Texture2D
@export var game_over_icon_size := 64

@export_group("Game over")
@export var hide_markers_on_game_over := true

var powerup_rows := {}
var powerup_box: VBoxContainer
var sushi_result_label: Label
var zone_tween: Tween


func _ready() -> void:
	GameManager.sushi_changed.connect(_on_sushi_changed)
	_on_sushi_changed(GameManager.sushis)

	game_over_panel.hide()

	# El fondo se configura manualmente desde Godot
	if game_over_bg:
		game_over_bg.hide()

	GameManager.game_over.connect(_on_game_over)

	retry_button.pressed.connect(_on_retry_pressed)

	pause_panel.hide()

	pause_button.pressed.connect(_pause)
	resume_button.pressed.connect(_resume)
	restart_button.pressed.connect(_on_restart_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)

	$GameOverPanel/GameOverMenuButton.pressed.connect(_on_main_menu_pressed)

	settings_button.pressed.connect(_on_settings_pressed)
	settings_menu.closed.connect(pause_panel.show)

	_build_powerup_rows()
	_build_game_over_sushis()

	zone_label.hide()
	zone_label.modulate.a = 0.0

	GameManager.zone_changed.connect(_on_zone_changed)
	
	MusicManager.play("game")


func _on_sushi_changed(total: int) -> void:
	label.text = "%d" % total


## Fila de sushis en el game over
func _build_game_over_sushis() -> void:
	var row := HBoxContainer.new()
	row.name = "SushisResultado"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)

	if sushi_icon:
		var rect := TextureRect.new()
		rect.texture = sushi_icon
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.custom_minimum_size = Vector2(game_over_icon_size, game_over_icon_size)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(rect)

	sushi_result_label = result_label.duplicate() as Label
	sushi_result_label.name = "SushisCantidad"
	sushi_result_label.text = "0"
	sushi_result_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	row.add_child(sushi_result_label)

	game_over_panel.add_child(row)
	game_over_panel.move_child(row, result_label.get_index() + 1)


## Al terminar la partida
func _on_game_over() -> void:
	MusicManager.stop()
	zone_label.hide()
	pause_button.hide()

	# Actualizar resultados
	result_label.text = "Puntos: %d" % GameManager.get_score()
	sushi_result_label.text = "%d" % GameManager.sushis
	best_label.text = "Mejor: %d" % GameManager.best_score

	# Ocultar elementos de la partida
	if hide_markers_on_game_over:
		label.hide()
		score_label.hide()
		texture_rect_2.hide()
		texture_rect_3.hide()

	# Esperar para permitir que termine la animación
	await get_tree().create_timer(1.2).timeout

	# Mostrar ambos elementos al mismo tiempo
	if game_over_bg:
		game_over_bg.show()

	game_over_panel.show()
func _on_retry_pressed() -> void:
	GameManager.reset()
	get_tree().reload_current_scene()


func _process(_delta: float) -> void:
	score_label.text = "Puntos: %d" % GameManager.get_score()

	chef_warning.visible = GameManager.chef_close and not GameManager.is_game_over

	if powerup_box == null:
		return

	powerup_box.visible = not get_tree().paused and not GameManager.is_game_over

	for type in powerup_rows:
		var active := GameManager.has_powerup(type)
		powerup_rows[type]["row"].visible = active

		if active:
			powerup_rows[type]["label"].text = "%d s" % ceili(GameManager.get_time_left(type))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if settings_menu.visible:
			settings_menu.close()
		elif get_tree().paused:
			_resume()
		else:
			_pause()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_pause()


func _pause() -> void:
	if GameManager.is_game_over or get_tree().paused:
		return

	get_tree().paused = true
	MusicManager.pause()
	pause_panel.show()
	pause_button.hide()


func _resume() -> void:
	get_tree().paused = false
	MusicManager.resume()
	pause_panel.hide()
	pause_button.show()


func _on_restart_pressed() -> void:
	MusicManager.resume()
	get_tree().paused = false
	GameManager.reset()
	get_tree().reload_current_scene()


func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	GameManager.reset()
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_settings_pressed() -> void:
	pause_panel.hide()
	settings_menu.open()


## Generar indicadores de poderes
func _build_powerup_rows() -> void:
	powerup_label.hide()

	powerup_box = VBoxContainer.new()
	var box := powerup_box

	box.position = powerup_label.position
	box.add_theme_constant_override("separation", 6)
	add_child(box)

	for type in POWERUP_TYPES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.visible = false

		row.add_child(PowerUpIcon.new(type, ICON_SIZE))

		var l := Label.new()
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 64)
		l.add_theme_constant_override("outline_size", 12)
		l.add_theme_font_override("font", preload("res://assets/fonts/Robot Crush.otf"))

		row.add_child(l)
		box.add_child(row)

		powerup_rows[type] = {"row": row, "label": l}


## Aviso de cambio de zona
func _on_zone_changed(zone_name: String) -> void:
	if GameManager.is_game_over:
		return

	if zone_tween and zone_tween.is_valid():
		zone_tween.kill()

	zone_label.text = "¡Pirata llega a %s!" % zone_name
	zone_label.modulate.a = 0.0
	zone_label.show()

	zone_tween = create_tween()
	zone_tween.tween_property(zone_label, "modulate:a", 1.0, 0.5)
	zone_tween.tween_interval(2.5)
	zone_tween.tween_property(zone_label, "modulate:a", 0.0, 0.8)
	zone_tween.tween_callback(zone_label.hide)
