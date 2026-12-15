extends Area3D

enum Type { LOW, HIGH, BLOCK, BLOCK2, TRUCK }

@export var type: Type = Type.LOW

# AJUSTA esta ruta a donde pusiste camion.glb
const TRUCK_PATH := "res://assets/models/Carretera/camion.glb"
# El camión tiene ~21 superficies: sin sombra ahorra bastante en móvil
const TRUCK_CAST_SHADOWS := false

const MODELS := {
	Type.LOW: preload("res://assets/models/Carretera/Cono.glb"),
	Type.HIGH: preload("res://assets/models/Carretera/SeñalConstruccion.glb"),
	Type.BLOCK: preload("res://assets/models/Carretera/CajaTrailer.glb"),
	Type.BLOCK2: preload("res://assets/models/Carretera/CajaBimbo.glb"),
}
const MODEL_SCALES := {
	Type.LOW: 1.5,
	Type.HIGH: 0.9,
	Type.BLOCK: 0.8,
	Type.BLOCK2: 0.55,
	Type.TRUCK: 0.8,   # medido: 1.68 x 2.16 x 6.06 m
}
const MODEL_ROTATIONS := {
	Type.LOW: 0.0,
	Type.HIGH: 0.0,
	Type.BLOCK: 0.0,    # el giro lo decide _aabb_under() según la forma del modelo
	Type.BLOCK2: 0.0,
	Type.TRUCK: 0.0,   # su frente ya mira a +Z (hacia el jugador)
}
# Desplazamiento del modelo (antes de escalar): el camión tiene el origen
# 1.17 m sobre su base y 0.47 m descentrado en Z (medido del .glb)
const MODEL_OFFSETS := {
	Type.TRUCK: Vector3(0.0, 1.17, 0.47),
}

const BLOCK_HEIGHT := 2.6
const TRUCK_HEIGHT := 2.2
const PLATFORM_THICKNESS := 0.2
const PLATFORM_FRONT_INSET := 0.3
const PLATFORM_SIDE_INSET := 0.1

static var _truck_scene: PackedScene


func _ready() -> void:
	var size := Vector3(1.8, 0.8, 0.8)
	var center_y := 0.4

	match type:
		Type.LOW:
			size = Vector3(1.8, 0.8, 0.8)
			center_y = 0.4
		Type.HIGH:
			size = Vector3(1.8, 1.0, 0.8)
			center_y = 1.5
		Type.BLOCK, Type.BLOCK2:
			size = Vector3(1.8, BLOCK_HEIGHT, 7)
			center_y = size.y / 2
		Type.TRUCK:
			size = Vector3(1.8, TRUCK_HEIGHT, 6.7)
			center_y = size.y / 2

	var s: float = MODEL_SCALES[type]
	var model := _get_scene().instantiate() as Node3D
	model.scale = Vector3.ONE * s
	model.rotation_degrees.y = MODEL_ROTATIONS[type]
	# Cajas y camión: siempre con el lado largo a lo largo de la pista (eje Z), nunca atravesados
	if type == Type.BLOCK or type == Type.BLOCK2 or type == Type.TRUCK:
		var box := _aabb_under(model, model)
		if box.size.x > box.size.z:
			model.rotation_degrees.y += 90.0
	model.position = MODEL_OFFSETS.get(type, Vector3.ZERO) * s
	if type == Type.TRUCK and not TRUCK_CAST_SHADOWS:
		for g in model.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)
	# Apoya el modelo en el suelo (y = 0) sin depender de dónde esté su origen en el .glb.
	# Cajas y camión también se centran en X/Z para coincidir con la colisión.
	if type != Type.HIGH:
		var b := _aabb_under(model, self)
		if b.size != Vector3.ZERO:
			model.position.y -= b.position.y
			if type != Type.LOW:
				model.position.x -= b.get_center().x
				model.position.z -= b.get_center().z

	var shape := BoxShape3D.new()
	shape.size = size * Vector3(0.9, 1.0, 0.9)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = center_y
	add_child(collision)
	if type == Type.BLOCK or type == Type.BLOCK2 or type == Type.TRUCK:
		_add_top_platform(size * Vector3(0.9, 1.0, 0.9))
	body_entered.connect(_on_body_entered)


## Caja delimitadora de las mallas de 'model', medida en el espacio del nodo 'stop'
## (stop = model: sin su escala/rotación; stop = self: tal como queda dentro del obstáculo).
func _aabb_under(model: Node3D, stop: Node) -> AABB:
	var result := AABB()
	var first := true
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := m as MeshInstance3D
		if mesh.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = mesh
		while n != null and n != stop:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var box := xf * mesh.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


func _get_scene() -> PackedScene:
	if type == Type.TRUCK:
		if _truck_scene == null and ResourceLoader.exists(TRUCK_PATH):
			_truck_scene = load(TRUCK_PATH)
		if _truck_scene:
			return _truck_scene
		push_warning("Falta el camión en " + TRUCK_PATH + ": se usa CajaTrailer")
		return MODELS[Type.BLOCK]
	return MODELS[type]


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameManager.hit()


func _add_top_platform(zone_size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(
		zone_size.x - PLATFORM_SIDE_INSET * 2.0,
		PLATFORM_THICKNESS,
		zone_size.z - PLATFORM_FRONT_INSET
	)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	# La altura depende del tipo (zone_size.y): bloques 2.6 m, camión 2.2 m
	body.position = Vector3(0.0, zone_size.y - PLATFORM_THICKNESS / 2.0, -PLATFORM_FRONT_INSET / 2.0)
	add_child(body)


# --- Contrato del ObjectPool ---
func pool_acquire() -> void:
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT


func pool_release() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
