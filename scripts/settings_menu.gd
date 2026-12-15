class_name SettingsMenu
extends Control

signal closed

@onready var master_slider: HSlider = $VBoxContainer/MasterSlider
@onready var music_slider: HSlider = $VBoxContainer/MusicSlider
@onready var sfx_slider: HSlider = $VBoxContainer/SfxSlider
@onready var back_button: Button = $VBoxContainer/BackButton


func _ready() -> void:
	# Fondo oscuro para que no se vea lo que hay detrás
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.09, 0.14, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	move_child(bg, 0)  # detrás de los sliders
	# ... el resto de tu _ready() igual ...
	hide()
	master_slider.value = SettingsManager.get_volume("Master")
	music_slider.value = SettingsManager.get_volume("Music")
	sfx_slider.value = SettingsManager.get_volume("SFX")
	master_slider.value_changed.connect(func(v: float): SettingsManager.set_volume("Master", v))
	music_slider.value_changed.connect(func(v: float): SettingsManager.set_volume("Music", v))
	sfx_slider.value_changed.connect(func(v: float): SettingsManager.set_volume("SFX", v))
	back_button.pressed.connect(close)


func open() -> void:
	show()


func close() -> void:
	SettingsManager.save()
	hide()
	closed.emit()
