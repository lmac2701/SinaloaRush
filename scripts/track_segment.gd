class_name TrackSegment
extends Node3D

const LENGTH := 40.0
const LANE_WIDTH := 2.0
const SUSHI_HEIGHT := 0.8
const JUMP_SUSHI_HEIGHT := 2.4   # sushi sobre el cono: solo se alcanza saltando
const POWERUP_HEIGHT := 1.0
const POWERUP_WEIGHTS := [50.0, 50.0, 0.0]   # tenedor, chile, carro (0: la camioneta NUNCA sale suelta)
const FLY_POWERUP_TYPE := 2                  # carro volador
const FLY_POWERUP_Z := -2.0                  # fila 0 del patrón denso: queda antes de los obstáculos
const BLOCK_TYPES := [2, 3, 4, 4]            # CajaTrailer, CajaBimbo, camión (x2 = más frecuente)

# --- Camino: mismas piezas y medidas que tenías en la escena ---
const ROAD_SCENE := preload("res://assets/models/Carretera/Carretera.glb")
const ROAD_TILES := 13
const ROAD_SPACING := 3.15
const ROAD_SCALE := 0.33
const ROAD_FIRST_Z := -1.6   # Ground z=-20 + 18.4 (centro de la primera pieza)
const ROAD_Y := 0.01         # Ground y=-0.1 + 0.11

# --- Césped ---
const GRASS_SCENE := preload("res://assets/models/Carretera/cesped.glb")
const GRASS_INNER_X := 3.5
const GRASS_OUTER_X := 14.0
const GRASS_COUNT_PER_SIDE := 45
const GRASS_MIN_SCALE := 1.5
const GRASS_MAX_SCALE := 2.8
const GROUND_WIDTH := 60.0
static var _grass_mesh: Mesh

## Pieza de camino de Mazatlán (CarreteraMaza.glb). Se asigna en el Inspector de track_segment.tscn.
@export var road_maza_scene: PackedScene

var _sushi_pool: ObjectPool
var _obstacle_pools := {}
var _powerup_pools: Array[ObjectPool] = []
var _items: Array[Node3D] = []
var _grass_mm: MultiMesh
var _scenery: SceneryChunk
var _road_normal: MultiMeshInstance3D
var _road_maza: MultiMeshInstance3D


func _ready() -> void:
	_setup_roads()
	_spawn_ground()
	_setup_grass()
	_scenery = SceneryChunk.new()
	add_child(_scenery)


func setup_pools(sushi: ObjectPool, obstacles: Dictionary, powerups: Array[ObjectPool]) -> void:
	_sushi_pool = sushi
	_obstacle_pools = obstacles
	_powerup_pools = powerups


# ---------------------------------------------------------------------------
# CONSTRUCCIÓN / RECICLAJE
# ---------------------------------------------------------------------------

## 'fly' = patrón denso: en vez del premio al azar, coloca la camioneta voladora
## en un carril libre al inicio del tramo (única forma de que salga).
func build(placements: Array[Dictionary], zone: Dictionary, powerup_chance: float, fly := false) -> void:
	recycle()
	# Camino según la zona (zona "road": "maza" = CarreteraMaza)
	var maza: bool = zone.get("road", "normal") == "maza" and _road_maza != null
	if _road_normal:
		_road_normal.visible = not maza
	if _road_maza:
		_road_maza.visible = maza

	var powerup_idx := -1 if fly else _pick_powerup_slot(placements, powerup_chance)
	if fly:
		_spawn_powerup((randi_range(0, 2) - 1) * LANE_WIDTH, FLY_POWERUP_Z, FLY_POWERUP_TYPE)
	for i in placements.size():
		var pl := placements[i]
		var x := (int(pl["lane"]) - 1) * LANE_WIDTH
		var z: float = pl["z"]
		if i == powerup_idx:
			_spawn_powerup(x, z)
			continue
		match pl["kind"]:
			"sushi": _spawn_sushi(x, SUSHI_HEIGHT, z)
			"sushi_high": _spawn_sushi(x, JUMP_SUSHI_HEIGHT, z)
			"low": _spawn_obstacle(0, x, z)
			"high": _spawn_obstacle(1, x, z)
			"block": _spawn_obstacle(BLOCK_TYPES.pick_random(), x, z)
	_randomize_grass(zone)
	_scenery.build(zone.get("style", "campo"))


func recycle() -> void:
	for item in _items:
		ObjectPool.give_back(item)
	_items.clear()


func _spawn_sushi(x: float, y: float, z: float) -> void:
	var s := _sushi_pool.acquire()
	s.global_position = to_global(Vector3(x, y, z))


func _spawn_obstacle(type: int, x: float, z: float) -> void:
	if not _obstacle_pools.has(type):
		push_warning("TrackSegment: no hay pool para el obstáculo tipo %d" % type)
		return
	var pool: ObjectPool = _obstacle_pools[type]
	var o := pool.acquire()
	o.global_position = to_global(Vector3(x, 0.0, z))
	_items.append(o)


func _spawn_powerup(x: float, z: float, type := -1) -> void:
	var pool := _powerup_pools[type if type >= 0 else _pick_powerup_type()]
	var p := pool.acquire()
	p.global_position = to_global(Vector3(x, POWERUP_HEIGHT, z))
	_items.append(p)


func _pick_powerup_slot(placements: Array[Dictionary], chance: float) -> int:
	if randf() > chance:
		return -1
	var slots: Array[int] = []
	for i in placements.size():
		var pl := placements[i]
		var z: float = pl["z"]
		if pl["kind"] == "sushi" and z < -8.0 and z > -32.0:
			slots.append(i)
	if slots.is_empty():
		return -1
	return slots.pick_random()


func _pick_powerup_type() -> int:
	var total := 0.0
	for w in POWERUP_WEIGHTS:
		total += w
	var roll := randf() * total
	for i in POWERUP_WEIGHTS.size():
		roll -= POWERUP_WEIGHTS[i]
		if roll <= 0.0:
			return i
	return 0


# ---------------------------------------------------------------------------
# CAMINO (MultiMesh: 13 piezas en 1 nodo = 3 draw calls en vez de 39)
# ---------------------------------------------------------------------------

func _setup_roads() -> void:
	# Quita las 13 piezas sueltas de la escena (Carretera2..Carretera14)
	var ground := get_node_or_null("Ground")
	if ground:
		for c in ground.get_children():
			if String(c.name).begins_with("Carretera"):
				c.queue_free()
	_road_normal = _make_road(ROAD_SCENE)
	if road_maza_scene:
		_road_maza = _make_road(road_maza_scene)
		if _road_maza:
			_road_maza.visible = false


func _make_road(scene: PackedScene) -> MultiMeshInstance3D:
	var data := _extract_mesh(scene)
	if data.is_empty():
		push_warning("TrackSegment: no encontré malla en la escena del camino")
		return null
	var mesh_xf: Transform3D = data["xform"]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = data["mesh"]
	mm.instance_count = ROAD_TILES
	# Igual que tus piezas: giradas 90° en Y y a escala 0.33
	var basis := Basis(Vector3.UP, deg_to_rad(90.0)).scaled(Vector3.ONE * ROAD_SCALE)
	for i in ROAD_TILES:
		var tile := Transform3D(basis, Vector3(0.0, ROAD_Y, ROAD_FIRST_Z - i * ROAD_SPACING))
		mm.set_instance_transform(i, tile * mesh_xf)  # mesh_xf conserva escala/posición propias del .glb
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-6.0, -2.0, -44.0), Vector3(12.0, 10.0, 48.0))
	add_child(mmi)
	return mmi


## Busca la primera malla de un .glb y devuelve {"mesh", "xform"} (xform = su transformación en el .glb).
static func _extract_mesh(scene: PackedScene) -> Dictionary:
	var inst := scene.instantiate()
	var found := {}
	var stack: Array = [[inst, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var entry: Array = stack.pop_back()
		var n: Node = entry[0]
		var xf: Transform3D = entry[1]
		if n is Node3D:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			found = {"mesh": (n as MeshInstance3D).mesh, "xform": xf}
			break
		for c in n.get_children():
			stack.append([c, xf])
	inst.free()
	return found


# ---------------------------------------------------------------------------
# SUELO Y CÉSPED
# ---------------------------------------------------------------------------

func _spawn_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(GROUND_WIDTH, LENGTH + 0.2)
	plane.material = ZoneManager.get_ground_material()
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position = Vector3(0, -0.03, -LENGTH / 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _get_grass_mesh() -> Mesh:
	if _grass_mesh == null:
		var inst := GRASS_SCENE.instantiate()
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is MeshInstance3D:
				_grass_mesh = (n as MeshInstance3D).mesh
				break
			stack.append_array(n.get_children())
		inst.free()
		# La textura de cesped_0.png se conserva como "brillo"; el color lo pone la zona
		if _grass_mesh and _grass_mesh.get_surface_count() > 0:
			var gm := _grass_mesh.surface_get_material(0) as BaseMaterial3D
			if gm and gm.albedo_texture:
				ZoneManager.set_grass_texture(gm.albedo_texture)
	return _grass_mesh


func _setup_grass() -> void:
	var mesh := _get_grass_mesh()
	if mesh == null:
		return
	_grass_mm = MultiMesh.new()
	_grass_mm.transform_format = MultiMesh.TRANSFORM_3D
	_grass_mm.mesh = mesh
	_grass_mm.instance_count = GRASS_COUNT_PER_SIDE * 2
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _grass_mm
	mmi.material_override = ZoneManager.get_grass_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _randomize_grass(zone: Dictionary) -> void:
	if _grass_mm == null:
		return
	var density: float = zone.get("grass_density", 1.0)
	_grass_mm.visible_instance_count = int(_grass_mm.instance_count * density)
	for n in GRASS_COUNT_PER_SIDE:
		for s in 2:
			var side := -1.0 if s == 0 else 1.0
			var t := pow(randf(), 1.6)
			var x: float = lerp(GRASS_INNER_X, GRASS_OUTER_X, t)
			var z := -randf() * LENGTH
			var sc := randf_range(GRASS_MIN_SCALE, GRASS_MAX_SCALE)
			var basis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * sc)
			_grass_mm.set_instance_transform(n * 2 + s, Transform3D(basis, Vector3(side * x, 0.0, z)))
