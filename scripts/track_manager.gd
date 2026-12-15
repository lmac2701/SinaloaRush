extends Node3D

const SUSHI_SCENE := preload("res://scenes/collectibles/sushi.tscn")
const OBSTACLE_SCENE := preload("res://scenes/world/obstacle.tscn")
const POWERUP_SCENE := preload("res://scenes/collectibles/power_up.tscn")

@export var segment_scene: PackedScene
@export var player: Node3D
@export var segment_length := 40.0  # debe ser ROWS x ROW_LENGTH de TrackPatterns
@export var segments_ahead := 4
@export var despawn_distance := 20.0

@export_group("Pools")
@export var sushi_prewarm := 60
@export var obstacle_prewarm := 6   # por cada tipo
@export var powerup_prewarm := 2    # por cada tipo

@export_group("Ritmo")
@export_range(0.0, 1.0) var powerup_chance := 0.25
@export var intro_segments := 2     # tramos iniciales sin obstáculos
@export var fly_cooldown := 10      # tramos mínimos entre dos patrones densos (con camioneta)
@export var fly_lockout_distance := 1000.0  # metros sin patrón denso tras TOMAR la camioneta

var segments: Array[TrackSegment] = []
var next_z := 0.0
var spawned := 0

var sushi_pool: ObjectPool          # lo usa también player.gd
var obstacle_pools := {}
var powerup_pools: Array[ObjectPool] = []

var _spare: Array[TrackSegment] = []  # tramos reciclados esperando reutilización
var _recent: Array[String] = []
var _hard_streak := 0
var _since_fly := 99
var _recent_fly: Array[String] = []   # últimos patrones densos, para no repetirlos
var _fly_lock_until := 0.0   # distancia (m) a partir de la cual puede volver a salir un patrón denso


func _ready() -> void:
	add_to_group("track_manager")
	GameManager.powerup_started.connect(_on_powerup_started)
	next_z = segment_length  # el primer tramo cubre de z=40 a z=0

	# Revisión de patrones solo mientras desarrollas
	if OS.is_debug_build():
		for p in TrackPatterns.PATTERNS:
			for e in TrackPatterns.validate(p):
				push_error("Patrón '%s': %s" % [p["name"], e])

	sushi_pool = _make_pool(SUSHI_SCENE, sushi_prewarm, "SushiPool")
	for t in 5:  # LOW, HIGH, BLOCK (tráiler), BLOCK2 (bimbo), TRUCK (camión)
		var before := func(n: Node) -> void: n.set("type", t)
		var amount := obstacle_prewarm if t < 2 else mini(obstacle_prewarm, 3)  # los bloques pesan más
		obstacle_pools[t] = _make_pool(OBSTACLE_SCENE, amount, "ObstaclePool%d" % t, before)
	for t in 3:  # tenedor, chile, carro
		var before := func(n: Node) -> void: n.set("type", t)
		powerup_pools.append(_make_pool(POWERUP_SCENE, powerup_prewarm, "PowerUpPool%d" % t, before))


func _make_pool(scene: PackedScene, prewarm: int, pool_name: String, before_add := Callable()) -> ObjectPool:
	var pool := ObjectPool.new()
	pool.name = pool_name
	add_child(pool)
	pool.setup(scene, prewarm, before_add)
	return pool


func _process(_delta: float) -> void:
	if player == null:
		return

	# Reciclar (no liberar) el tramo más viejo cuando queda atrás
	if segments.size() > 0 and segments[0].global_position.z - segment_length > player.global_position.z + despawn_distance:
		var old: TrackSegment = segments.pop_front()
		old.recycle()
		_spare.append(old)

	# Máximo un tramo por frame, para evitar tirones al iniciar
	if next_z > player.global_position.z - segments_ahead * segment_length:
		_spawn_segment()


func _spawn_segment() -> void:
	var seg: TrackSegment
	if _spare.is_empty():
		seg = segment_scene.instantiate() as TrackSegment
		add_child(seg)  # su _ready crea suelo, césped y decorado una sola vez
		seg.setup_pools(sushi_pool, obstacle_pools, powerup_pools)
	else:
		seg = _spare.pop_back()
	seg.global_position = Vector3(0, 0, next_z)

	var dist := -next_z
	var difficulty := GameManager.get_difficulty(dist)
	var intro := spawned < intro_segments
	# Ritmo: tras 2 tramos difíciles seguidos, uno suave (tensión / descanso)
	var max_tier := 0 if intro else (1 if _hard_streak >= 2 else 3)
	# Los patrones densos (únicos con camioneta) no salen en la intro ni seguidos
	var allow_fly := not intro and _since_fly >= fly_cooldown and dist >= _fly_lock_until
	var pattern := TrackPatterns.pick(difficulty, max_tier, _recent + _recent_fly, not intro, allow_fly)
	var is_fly: bool = pattern.get("fly", false)
	_since_fly = 0 if is_fly else _since_fly + 1
	if is_fly:
		_recent_fly.append(pattern["name"])
		if _recent_fly.size() > 4:
			_recent_fly.pop_front()

	_hard_streak = _hard_streak + 1 if int(pattern["tier"]) >= 2 else 0
	_recent.append(pattern["name"])
	if _recent.size() > 2:
		_recent.pop_front()

	var placements := TrackPatterns.build_placements(pattern, randf() < 0.5)
	var zone := ZoneManager.zone_at(dist + segment_length * 0.5)
	seg.build(placements, zone, 0.0 if intro else powerup_chance, is_fly)

	segments.append(seg)
	next_z -= segment_length
	spawned += 1


## Al tomar la camioneta, no se generan más patrones densos (ni más camionetas) por un buen trecho.
func _on_powerup_started(type: String) -> void:
	if type == "fly" and player:
		_fly_lock_until = -player.global_position.z + fly_lockout_distance
