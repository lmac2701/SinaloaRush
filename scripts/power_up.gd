extends Area3D

enum Type { MAGNET, CHILI, FLY }

const MODELS := {
	Type.MAGNET: preload("res://assets/Particulas/tenedor/tenedor/power_up_tenedor.tscn"),
	Type.CHILI: preload("res://assets/Particulas/chile/chile/power_up_chile.tscn"),
	Type.FLY: preload("res://assets/models/Coleccionables/Camioneta.glb"),
}

const SCALES := {
	Type.MAGNET: 2.0,  # antes 2.0 (el aura ya viene escalada para esto)
	Type.CHILI: 2.0,   # antes 6.0: la escena ya trae el chile a 3x
	Type.FLY: 1.0,
}

@export var type: Type = Type.MAGNET

var time := 0.0
var visual: Node3D


func _ready() -> void:
	visual = Node3D.new()
	add_child(visual)

	var model := MODELS[type].instantiate() as Node3D
	model.scale = Vector3.ONE * SCALES[type]
	visual.add_child(model)

	var shape := SphereShape3D.new()
	shape.radius = 0.7
	var collision := CollisionShape3D.new()
	collision.shape = shape
	add_child(collision)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	time += delta
	visual.rotate_y(2.5 * delta)
	visual.position.y = sin(time * 3.0) * 0.12


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		AudioManager.play(["powerup_magnet", "powerup_chili", "powerup_fly"][type])
		GameManager.activate_powerup(["magnet", "chili", "fly"][type])
		# Se esconde, pero sigue "perteneciendo" a su tramo: el tramo lo devuelve
		# al pool cuando se recicla (así no se devuelve dos veces).
		pool_release.call_deferred()

# --- Contrato del ObjectPool ---
func pool_acquire() -> void:
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT


func pool_release() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
