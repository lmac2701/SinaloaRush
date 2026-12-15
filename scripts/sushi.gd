extends Area3D

const MAGNET_RANGE := 12.0
const MAGNET_SPEED := 25.0
const DESPAWN_BEHIND := 10.0

var player: Node3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	player = get_tree().get_first_node_in_group("player") as Node3D


# --- Contrato del ObjectPool ---
func pool_acquire() -> void:
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT


func pool_release() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	rotate_y(2.0 * delta)
	if not is_instance_valid(player):
		return
	if global_position.z > player.global_position.z + DESPAWN_BEHIND:
		ObjectPool.give_back(self)
		return
	if GameManager.has_powerup("magnet"):
		var target := player.global_position + Vector3(0, 0.9, 0)
		if global_position.distance_to(target) <= MAGNET_RANGE:
			global_position = global_position.move_toward(target, MAGNET_SPEED * delta)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameManager.add_sushi()
		# Diferido: no se cambia el estado de física dentro de la señal de colisión
		ObjectPool.give_back.call_deferred(self)
