extends Camera3D

@export var target: Node3D
@export var distance_behind := 6.0
@export var fov_boost := 10.0  # grados extra de FOV a máxima velocidad

var base_y := 0.0
var base_fov := 75.0


func _ready() -> void:
	base_y = global_position.y
	base_fov = fov


func _process(delta: float) -> void:
	if target:
		global_position.z = target.global_position.z + distance_behind
		global_position.y = lerpf(global_position.y, base_y + target.global_position.y * 0.6, 4.0 * delta)
	# El FOV se abre con la velocidad: sensación de rapidez sin tocar los controles
	var top := GameManager.MAX_SPEED * GameManager.FLY_SPEED_MULTIPLIER
	var t := clampf((GameManager.get_current_speed() - GameManager.START_SPEED) / (top - GameManager.START_SPEED), 0.0, 1.0)
	fov = lerpf(fov, base_fov + t * fov_boost, 3.0 * delta)
