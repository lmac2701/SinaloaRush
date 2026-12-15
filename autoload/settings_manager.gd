extends Node

const SAVE_PATH := "user://settings.cfg"

var volumes := {"Master": 1.0, "Music": 1.0, "SFX": 1.0}


func _ready() -> void:
	_load()
	for bus in volumes:
		_apply(bus)
	if OS.has_feature("pc"):
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP


func set_volume(bus: String, value: float) -> void:
	volumes[bus] = clampf(value, 0.0, 1.0)
	_apply(bus)


func get_volume(bus: String) -> float:
	return volumes[bus]


func save() -> void:
	var cfg := ConfigFile.new()
	for bus in volumes:
		cfg.set_value("audio", bus, volumes[bus])
	cfg.save(SAVE_PATH)


func _apply(bus: String) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(volumes[bus], 0.0001)))
	AudioServer.set_bus_mute(idx, volumes[bus] <= 0.001)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	for bus in volumes:
		volumes[bus] = cfg.get_value("audio", bus, 1.0)
