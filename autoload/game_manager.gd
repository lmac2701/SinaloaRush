extends Node

signal sushi_changed(total: int)
signal game_over
signal player_hit
signal zone_changed(zone_name: String)
signal powerup_started(type: String)
signal powerup_ended(type: String)

var sushis := 0
var is_game_over := false

const START_SPEED := 10.0
const MAX_SPEED := 22.0
const ACCELERATION := 0.15
const SUSHI_POINTS := 10
const SAVE_PATH := "user://save.cfg"
const COMBO_WINDOW_MS := 600

var _combo := 0
var _last_sushi_ms := 0
var speed := START_SPEED
var distance := 0.0
var best_score := 0

const CHEF_CLOSE_TIME := 10.0
const INVULNERABLE_TIME := 1.5
const HIT_SLOWDOWN := 4.0

var chef_close := false
var chef_timer := 0.0
var invulnerable_timer := 0.0

const POWERUP_DURATIONS := {"magnet": 8.0, "chili": 8.0, "fly": 6.0}
const POWERUP_NAMES := {"magnet": "Tenedor", "chili": "Chile", "fly": "Carro volador"}

var powerup_timers := {"magnet": 0.0, "chili": 0.0, "fly": 0.0}

const FLY_SPEED_MULTIPLIER := 1.6

const DIFFICULTY_MAX_DISTANCE := 2000.0

var speed_boost := 1.0

var _last_zone := ""
var _last_zone_distance := -9999.0

func _ready() -> void:
	_load_best()


func _process(delta: float) -> void:
	if is_game_over:
		return
	speed = minf(speed + ACCELERATION * delta, MAX_SPEED)
	speed_boost = lerpf(speed_boost, FLY_SPEED_MULTIPLIER if has_powerup("fly") else 1.0, 2.0 * delta)
	distance += get_current_speed() * delta
	if invulnerable_timer > 0.0:
		invulnerable_timer -= delta
	if chef_close:
		chef_timer -= delta
		if chef_timer <= 0.0:
			chef_close = false
	for type in powerup_timers:
		if powerup_timers[type] > 0.0:
			powerup_timers[type] -= delta
			if powerup_timers[type] <= 0.0:
				powerup_timers[type] = 0.0
				_on_powerup_end(type)


func get_score() -> int:
	return int(distance) + sushis * SUSHI_POINTS


func _save_best() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("score", "best", best_score)
	cfg.save(SAVE_PATH)


func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_score = cfg.get_value("score", "best", 0)


func add_sushi(amount := 1) -> void:
	sushis += amount
	# Racha: si recoges sushis seguidos, el sonido sube de tono (hasta +50 %)
	var now := Time.get_ticks_msec()
	_combo = _combo + 1 if now - _last_sushi_ms <= COMBO_WINDOW_MS else 0
	_last_sushi_ms = now
	AudioManager.play("sushi", 0.02, minf(_combo * 0.03, 0.5))
	sushi_changed.emit(sushis)


func reset() -> void:
	sushis = 0
	speed = START_SPEED
	distance = 0.0
	chef_close = false
	chef_timer = 0.0
	invulnerable_timer = 0.0
	is_game_over = false
	sushi_changed.emit(sushis)
	for type in powerup_timers:
		powerup_timers[type] = 0.0
	speed_boost = 1.0

func end_game() -> void:
	if is_game_over:
		return
	is_game_over = true
	if get_score() > best_score:
		best_score = get_score()
		_save_best()
	game_over.emit()	


func hit() -> void:
	if is_game_over or invulnerable_timer > 0.0:
		return
	if has_powerup("fly"):
		return  # volando no hay daño ni se acerca el chef
	if chef_close:
		end_game()
		return
	chef_close = true
	chef_timer = CHEF_CLOSE_TIME * (1.0 + get_difficulty(distance))
	invulnerable_timer = INVULNERABLE_TIME
	speed = maxf(speed - HIT_SLOWDOWN, START_SPEED)
	player_hit.emit()


func activate_powerup(type: String) -> void:
	powerup_timers[type] = POWERUP_DURATIONS[type]
	powerup_started.emit(type)
	if type == "fly":
		chef_close = false
		chef_timer = 0.0


func has_powerup(type: String) -> bool:
	return powerup_timers[type] > 0.0


func get_time_left(type: String) -> float:
	return powerup_timers[type]


func _on_powerup_end(type: String) -> void:
	if type == "fly":
		invulnerable_timer = INVULNERABLE_TIME
	powerup_ended.emit(type)

func get_current_speed() -> float:
	return speed * speed_boost
	
func announce_zone(zone_name: String) -> void:
	# Ignora anuncios repetidos de la misma zona (p. ej. dos nodos que la anuncian)
	if zone_name == _last_zone and distance - _last_zone_distance < 500.0:
		return
	_last_zone = zone_name
	_last_zone_distance = distance
	zone_changed.emit(zone_name)
	
func get_difficulty(dist: float) -> float:
	return clampf(dist / DIFFICULTY_MAX_DISTANCE, 0.0, 1.0)
