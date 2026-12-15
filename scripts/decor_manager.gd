extends Node3D

# --- Distancias (metros recorridos) ---
const ARCH_DISTANCE := 128.0
const MAZATLAN_SIGN_BEFORE := 300.0   # el letrero sale tantos metros antes de cada entrada a Mazatlán
const STOP_SIGN_INTERVAL := Vector2(300.0, 600.0)
const PALM_INTERVAL := Vector2(20.0, 50.0)

# --- Posiciones laterales (la calzada mide 6 m: va de x = -3 a 3) ---
const SIGN_X := 4.5
const STOP_SIGN_X := 4.0
const PALM_X := Vector2(4.5, 6.0)
const SPAWN_AHEAD := 120.0
const DESPAWN_BEHIND := 20.0

# --- Ajuste de modelos (rotación en Y en grados, y escala) ---
const ARCH_ROTATION := 0.0
const ARCH_SCALE := 0.35
const SIGN_ROTATION := 0.0
const SIGN_SCALE := 1.0
const STOP_ROTATION := 0.0
const STOP_SCALE := 0.5
const PALM_SCALE := 1.0
const TOLL_ROTATION := 0.0   # el letrero ya mira hacia el jugador (+Z)
const TOLL_SCALE := 1.0
const ROCK_INTERVAL := Vector2(80.0, 160.0)
const ROCK_X := Vector2(8.0, 13.0)       # sobre la playa, después de las palmeras
const ROCK_SCALE := Vector2(0.7, 1.3)

@export var player: Node3D
@export var arch_scene: PackedScene
@export var mazatlan_sign_scene: PackedScene
@export var stop_sign_scene: PackedScene
@export var palm_scene: PackedScene
@export var toll_scene: PackedScene
@export var rocks_scene: PackedScene

var arch_done := false
var sign_idx := 1   # siguiente entrada del calendario que revisa el letrero
var next_stop := 0.0
var next_palm := 0.0  # las palmeras ahora dependen de la zona
var props: Array[Node3D] = []
var palm_pool: ObjectPool
var toll_idx := 1   # siguiente entrada del calendario que revisa la caseta
var next_rock := 0.0
var rocks_pool: ObjectPool

func _ready() -> void:
	next_stop = randf_range(STOP_SIGN_INTERVAL.x, STOP_SIGN_INTERVAL.y)
	if palm_scene:
		palm_pool = ObjectPool.new()
		palm_pool.name = "PalmPool"
		add_child(palm_pool)
		palm_pool.setup(palm_scene, 6)
	if rocks_scene:
		rocks_pool = ObjectPool.new()
		rocks_pool.name = "RocksPool"
		add_child(rocks_pool)
		rocks_pool.setup(rocks_scene, 4)


func _process(_delta: float) -> void:
	if player == null:
		return
	var dist := -player.global_position.z
	var horizon := dist + SPAWN_AHEAD

	if not arch_done and horizon >= ARCH_DISTANCE:
		arch_done = true
		_spawn(arch_scene, 0.0, ARCH_DISTANCE, ARCH_ROTATION, ARCH_SCALE)

	# Letrero de Mazatlán: uno antes de CADA entrada a la zona (el calendario es al azar)
	while true:
		var e := ZoneManager.get_entry(sign_idx)
		var s: float = e["start"]
		if horizon < s - MAZATLAN_SIGN_BEFORE:
			break
		if e["def"]["name"] == "Mazatlán":
			_spawn(mazatlan_sign_scene, SIGN_X, s - MAZATLAN_SIGN_BEFORE, SIGN_ROTATION, SIGN_SCALE)
		sign_idx += 1

	while next_stop <= horizon:
		var side := 1.0 if randf() < 0.5 else -1.0
		_spawn(stop_sign_scene, side * STOP_SIGN_X, next_stop, STOP_ROTATION, STOP_SCALE)
		next_stop += randf_range(STOP_SIGN_INTERVAL.x, STOP_SIGN_INTERVAL.y)

	while next_palm <= horizon:
		# Solo hay palmeras en las zonas que lo piden (Mazatlán); al salir de ella desaparecen
		if ZoneManager.zone_at(next_palm).get("palms", false):
			var side := 1.0 if randf() < 0.5 else -1.0
			_spawn_palm(side, next_palm)
			if randf() < 0.4:
				_spawn_palm(-side, next_palm + randf_range(-3.0, 3.0))
		next_palm += randf_range(PALM_INTERVAL.x, PALM_INTERVAL.y)

	# La caseta (peaje) marca CADA entrada a Mazatlán, centrada sobre el camino
	while true:
		var e := ZoneManager.get_entry(toll_idx)
		var s: float = e["start"]
		if horizon < s:
			break
		if e["def"]["name"] == "Mazatlán":
			_spawn(toll_scene, 0.0, s, TOLL_ROTATION, TOLL_SCALE)
		toll_idx += 1

	# Piedras con musgo solo en las zonas que lo piden (Mazatlán)
	while next_rock <= horizon:
		if ZoneManager.zone_at(next_rock).get("rocks", false):
			var side := 1.0 if randf() < 0.5 else -1.0
			_spawn(rocks_scene, side * randf_range(ROCK_X.x, ROCK_X.y), next_rock,
				randf_range(0.0, 360.0), randf_range(ROCK_SCALE.x, ROCK_SCALE.y), rocks_pool)
		next_rock += randf_range(ROCK_INTERVAL.x, ROCK_INTERVAL.y)
		
	_cleanup()


func _spawn(scene: PackedScene, x: float, distance: float, rot_y: float, scale_factor: float, pool: ObjectPool = null) -> void:
	if scene == null:
		return
	var node: Node3D
	if pool:
		node = pool.acquire()  # reutiliza una palmera ya creada
	else:
		node = scene.instantiate() as Node3D
		add_child(node)
	node.global_position = Vector3(x, 0.0, -distance)
	node.rotation_degrees.y = rot_y
	node.scale = Vector3.ONE * scale_factor
	var lowest := _lowest_point(node)
	if lowest != INF:
		node.global_position.y -= lowest
	props.append(node)


func _spawn_palm(side: float, distance: float) -> void:
	var x := side * randf_range(PALM_X.x, PALM_X.y)
	_spawn(palm_scene, x, distance, randf_range(0.0, 360.0), PALM_SCALE * randf_range(0.9, 1.15), palm_pool)


func _cleanup() -> void:
	for i in range(props.size() - 1, -1, -1):
		if props[i].global_position.z > player.global_position.z + DESPAWN_BEHIND:
			ObjectPool.give_back(props[i])
			props.remove_at(i)
			
func _lowest_point(node: Node3D) -> float:
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	var lowest := INF
	for child in meshes:
		var mesh := child as MeshInstance3D
		var box := mesh.global_transform * mesh.get_aabb()
		lowest = minf(lowest, box.position.y)
	return lowest
