class_name ZoneManager
extends Node
## Zonas del mapa (campo, Mazatlán...). Mezcla colores de suelo, matas, cielo y
## niebla por DISTANCIA recorrida. La transición se prepara con mucha
## anticipación, antes de que el tramo con el cambio sea visible.

const TRANSITION_LENGTH := 60.0   # metros que dura la mezcla (centrada en 'start')
const PREPARE_DISTANCE := 300.0   # se prepara la mezcla cuando falten estos metros
const SKY_LOOKAHEAD := 60.0       # el cielo cambia un poco antes, para coincidir con lo que se ve lejos

# Las zonas se ALTERNAN (Campo, Mazatlán, Campo...) con tramos de largo al azar.
# El calendario se genera sobre la marcha (ver _ensure) y se reinicia en cada partida.
# Largos en metros; se redondean a múltiplos de 40 (= un tramo de pista).
const FIRST_CAMPO_LENGTH := Vector2(640.0, 960.0)
const CAMPO_LENGTH := Vector2(480.0, 880.0)
const MAZATLAN_LENGTH := Vector2(400.0, 720.0)
const LENGTH_STEP := 40.0
const SCHEDULE_MARGIN := 1500.0   # el calendario siempre cubre estos metros por delante

const CAMPO := {
	"name": "Campo", "announce": false, "style": "campo",
	"palms": false, "grass_density": 1.0,
	"ground": Color(0.354, 0.627, 0.191), "grass": Color(0.24, 0.50, 0.14),
	"sky_top": Color(0.2901961, 0.5647059, 0.8509804),
	"sky_horizon": Color(0.77254903, 0.8627451, 0.9254902),
	"sky_ground": Color(0.41960785, 0.56078434, 0.3529412),
}
const MAZATLAN := {
	"name": "Mazatlán", "announce": true, "style": "mazatlan",
	"palms": true, "grass_density": 0.3,
	"ground": Color("e8d3a2"), "grass": Color("c8a96a"),
	"sky_top": Color("3d9be0"), "sky_horizon": Color("ffeccc"), "sky_ground": Color("e0c994"),
	"road": "maza",   # usa CarreteraMaza en toda la zona
	"rocks": true,    # piedras con musgo en los lados
}

const ZONE_SHADER_CODE := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec4 color_from : source_color = vec4(0.35, 0.63, 0.19, 1.0);
uniform vec4 color_to : source_color = vec4(0.91, 0.83, 0.64, 1.0);
uniform float blend_start = 0.0;
uniform float blend_end = 1.0;
uniform float variation : hint_range(0.0, 0.5) = 0.07;
uniform float cell_size = 2.0;
uniform bool per_instance = false;
uniform bool use_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 v_world;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world = per_instance ? MODEL_MATRIX[3].xyz : w;
}

void fragment() {
	float t = smoothstep(blend_start, blend_end, -v_world.z);
	vec3 c = mix(color_from.rgb, color_to.rgb, t);
	vec2 cell = mod(floor(v_world.xz / cell_size), 61.0);
	float n = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	c *= 1.0 - variation * n;
	if (use_tex) {
		// La textura aporta el detalle (brillo); el color lo decide la zona
		vec3 tx = texture(albedo_tex, UV).rgb;
		c *= clamp(dot(tx, vec3(0.299, 0.587, 0.114)) * 1.6, 0.2, 1.4);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
"""

@export var player: Node3D
@export var world_environment: WorldEnvironment
@export var use_fog := true
@export var fog_density := 0.0035

static var _shader: Shader
static var _ground_mat: ShaderMaterial
static var _grass_mat: ShaderMaterial
static var _sched: Array[Dictionary] = []   # [{"def", "start", "end"}]

var _current := 0
var _prepared := false
var _announced := false
var _last_sky_t := -1.0
var _sky: ProceduralSkyMaterial
var _env: Environment


# ---------------------------------------------------------------------------
# API estática (la usan TrackManager, TrackSegment y DecorManager)
# ---------------------------------------------------------------------------

## Zona que corresponde a una distancia en metros.
static func zone_at(distance: float) -> Dictionary:
	_ensure(distance)
	for i in range(_sched.size() - 1, -1, -1):
		if distance >= float(_sched[i]["start"]):
			return _sched[i]["def"]
	return _sched[0]["def"]


## Entrada i del calendario: {"def": zona, "start": m, "end": m}. La crea si falta.
static func get_entry(i: int) -> Dictionary:
	if _sched.is_empty():
		_add_zone(CAMPO, FIRST_CAMPO_LENGTH, 0.0)
	while _sched.size() <= i:
		_add_next()
	return _sched[i]


## Borra el calendario y crea uno nuevo (se llama al empezar la partida).
static func reset_schedule() -> void:
	_sched.clear()
	_ensure(0.0)


static func _ensure(distance: float) -> void:
	if _sched.is_empty():
		_add_zone(CAMPO, FIRST_CAMPO_LENGTH, 0.0)
	while float(_sched[_sched.size() - 1]["end"]) <= distance + SCHEDULE_MARGIN:
		_add_next()


static func _add_next() -> void:
	var last: Dictionary = _sched[_sched.size() - 1]
	var last_def: Dictionary = last["def"]
	if last_def["style"] == "campo":
		_add_zone(MAZATLAN, MAZATLAN_LENGTH, last["end"])
	else:
		_add_zone(CAMPO, CAMPO_LENGTH, last["end"])


static func _add_zone(zone_def: Dictionary, length_range: Vector2, start: float) -> void:
	var length := snappedf(randf_range(length_range.x, length_range.y), LENGTH_STEP)
	_sched.append({"def": zone_def, "start": start, "end": start + length})


static func get_ground_material() -> ShaderMaterial:
	if _ground_mat == null:
		_ground_mat = _make_material(false, 0.07)
	return _ground_mat


static func get_grass_material() -> ShaderMaterial:
	if _grass_mat == null:
		_grass_mat = _make_material(true, 0.2)
	return _grass_mat

static func set_grass_texture(tex: Texture2D) -> void:
	var m := get_grass_material()
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("use_tex", true)


## Metros donde empieza la PRIMERA vez que aparece una zona (-1 si no existe).
static func zone_start(zone_name: String) -> float:
	get_entry(1)  # garantiza que ya existan Campo y la primera Mazatlán
	for e in _sched:
		if e["def"]["name"] == zone_name:
			return e["start"]
	return -1.0

static func _make_material(per_instance: bool, variation: float) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = ZONE_SHADER_CODE
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("per_instance", per_instance)
	m.set_shader_parameter("variation", variation)
	return m


# ---------------------------------------------------------------------------

func _ready() -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Node3D
	if world_environment == null:
		world_environment = get_node_or_null("../WorldEnvironment") as WorldEnvironment
	if world_environment:
		_env = world_environment.environment
		if _env and _env.sky:
			_sky = _env.sky.sky_material as ProceduralSkyMaterial
		if _env and use_fog:
			_env.fog_enabled = true
			_env.fog_density = fog_density
			_env.fog_sky_affect = 0.0  # la niebla no aplana el degradado del cielo
	# Los recursos y el calendario son estáticos y sobreviven a reload_current_scene():
	# se reinician aquí (calendario nuevo en cada partida)
	reset_schedule()
	var first: Dictionary = get_entry(0)["def"]
	_set_blend(first, first, 0.0, 1.0)
	_apply_sky(first, first, 0.0)


func _process(_delta: float) -> void:
	if player == null:
		return
	var next_i := _current + 1
	var dist := -player.global_position.z
	var cur: Dictionary = get_entry(_current)["def"]
	var nxt: Dictionary = get_entry(next_i)["def"]
	var start: float = get_entry(next_i)["start"]
	var t0 := start - TRANSITION_LENGTH * 0.5
	var t1 := start + TRANSITION_LENGTH * 0.5

	# 1) Preparar la mezcla con mucha anticipación (aún no se ve nada distinto)
	if not _prepared and dist >= t0 - PREPARE_DISTANCE:
		_prepared = true
		_set_blend(cur, nxt, t0, t1)
	if not _prepared:
		return

	# 2) Cielo y niebla, mezclados por distancia
	var sky_t := smoothstep(t0, t1, dist + SKY_LOOKAHEAD)
	if not is_equal_approx(sky_t, _last_sky_t):
		_last_sky_t = sky_t
		_apply_sky(cur, nxt, sky_t)

	# 3) Anuncio de zona: solo al entrar (primeros 40 m), ni antes ni después
	if not _announced and dist >= start:
		_announced = true
		if nxt.get("announce", false) and dist < start + 40.0:
			GameManager.announce_zone(nxt["name"])

	# 4) Cerrar la transición cuando ya quedó atrás: el suelo queda en el color nuevo
	if dist >= t1 + 30.0:
		_current = next_i
		_prepared = false
		_announced = false
		_last_sky_t = -1.0
		_set_blend(nxt, nxt, 0.0, 1.0)


func _set_blend(a: Dictionary, b: Dictionary, z_start: float, z_end: float) -> void:
	var g := get_ground_material()
	g.set_shader_parameter("color_from", a["ground"])
	g.set_shader_parameter("color_to", b["ground"])
	g.set_shader_parameter("blend_start", z_start)
	g.set_shader_parameter("blend_end", z_end)
	var t := get_grass_material()
	t.set_shader_parameter("color_from", a["grass"])
	t.set_shader_parameter("color_to", b["grass"])
	t.set_shader_parameter("blend_start", z_start)
	t.set_shader_parameter("blend_end", z_end)


func _apply_sky(a: Dictionary, b: Dictionary, t: float) -> void:
	var a_top: Color = a["sky_top"]
	var b_top: Color = b["sky_top"]
	var a_hor: Color = a["sky_horizon"]
	var b_hor: Color = b["sky_horizon"]
	var a_gnd: Color = a["sky_ground"]
	var b_gnd: Color = b["sky_ground"]
	var horizon := a_hor.lerp(b_hor, t)
	if _sky:
		_sky.sky_top_color = a_top.lerp(b_top, t)
		_sky.sky_horizon_color = horizon
		_sky.ground_horizon_color = horizon
		_sky.ground_bottom_color = a_gnd.lerp(b_gnd, t)
	if _env and use_fog:
		_env.fog_light_color = horizon
