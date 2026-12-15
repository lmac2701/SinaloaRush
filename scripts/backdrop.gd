class_name Backdrop
extends Node3D
## Fondo lejano: sierra en 2 capas y nubes. Solo shaders y primitivas, sin imágenes.
## Las nubes se acercan lentamente (cada una a distinto ritmo = parallax) y se reciclan.

const CLOUD_COUNT := 7
const CLOUD_NEAR := 90.0
const CLOUD_FAR := 320.0

const MOUNTAIN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 top_color : source_color = vec4(0.5, 0.62, 0.76, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.75, 0.82, 0.9, 1.0);
uniform float seed = 0.0;
uniform float height = 0.4;
void fragment() {
	float x = UV.x * 24.0 + seed;
	float h = height + 0.10 * sin(x) + 0.06 * sin(x * 2.3 + 1.7) + 0.03 * sin(x * 5.1 + 0.4);
	float edge = 1.0 - h;
	ALPHA = smoothstep(edge - 0.004, edge + 0.004, UV.y);
	ALBEDO = mix(top_color.rgb, bottom_color.rgb, clamp((UV.y - edge) * 3.0, 0.0, 1.0));
}
"""

const CLOUD_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform vec4 cloud_color : source_color = vec4(1.0, 1.0, 1.0, 0.95);
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d1 = length((p - vec2(-0.45, 0.1)) * vec2(1.0, 1.9));
	float d2 = length((p - vec2(0.0, -0.1)) * vec2(0.8, 1.7));
	float d3 = length((p - vec2(0.45, 0.1)) * vec2(1.0, 1.9));
	float d = min(d1, min(d2 * 0.9, d3));
	ALBEDO = cloud_color.rgb * (1.0 - 0.12 * UV.y);
	ALPHA = (1.0 - smoothstep(0.28, 0.4, d)) * cloud_color.a;
}
"""

@export var player: Node3D

var _layers: Array[MeshInstance3D] = []
var _layer_dist: Array[float] = []
var _cloud_node: MultiMeshInstance3D
var _cloud_mm: MultiMesh
var _clouds: Array[Dictionary] = []


func _ready() -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Node3D
	_make_mountains()
	_make_clouds()


func _make_mountains() -> void:
	var shader := Shader.new()
	shader.code = MOUNTAIN_SHADER
	# [distancia, color alto, color bajo, semilla, altura relativa]
	var defs := [
		[320.0, Color("a9bfd6"), Color("cfdbe8"), 0.0, 0.42],  # capa lejana, más clara
		[250.0, Color("7f9bb8"), Color("b4c6d8"), 7.0, 0.30],  # capa cercana, más oscura
	]
	for d in defs:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("top_color", d[1])
		mat.set_shader_parameter("bottom_color", d[2])
		mat.set_shader_parameter("seed", d[3])
		mat.set_shader_parameter("height", d[4])
		var quad := QuadMesh.new()
		quad.size = Vector2(700.0, 90.0)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_layers.append(mi)
		_layer_dist.append(d[0])


func _make_clouds() -> void:
	var shader := Shader.new()
	shader.code = CLOUD_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 0.4)  # tamaño unitario; la escala va por instancia
	_cloud_mm = MultiMesh.new()
	_cloud_mm.transform_format = MultiMesh.TRANSFORM_3D
	_cloud_mm.mesh = quad
	_cloud_mm.instance_count = CLOUD_COUNT
	_cloud_node = MultiMeshInstance3D.new()
	_cloud_node.multimesh = _cloud_mm
	_cloud_node.material_override = mat
	_cloud_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# El nodo sigue al jugador, así el AABB fijo siempre cubre las nubes
	_cloud_node.custom_aabb = AABB(Vector3(-600.0, 0.0, -400.0), Vector3(1200.0, 200.0, 500.0))
	add_child(_cloud_node)
	for i in CLOUD_COUNT:
		_clouds.append(_new_cloud(randf_range(CLOUD_NEAR, CLOUD_FAR)))


func _new_cloud(rel: float) -> Dictionary:
	return {
		"rel": rel,                         # distancia por delante del jugador
		"x": randf_range(-180.0, 180.0),
		"y": randf_range(45.0, 85.0),
		"s": randf_range(35.0, 70.0),       # ancho
		"f": randf_range(0.04, 0.14),       # fracción de la velocidad con la que se acerca (parallax)
		"drift": randf_range(0.5, 2.0),     # deriva lateral
	}


func _process(delta: float) -> void:
	if player == null:
		return
	var pz := player.global_position.z
	for i in _layers.size():
		_layers[i].global_position = Vector3(0.0, 39.0, pz - _layer_dist[i])
	_cloud_node.global_position = Vector3(0.0, 0.0, pz)

	var speed := GameManager.get_current_speed()
	for i in CLOUD_COUNT:
		var c := _clouds[i]
		c["rel"] -= speed * c["f"] * delta
		c["x"] += c["drift"] * delta
		if c["rel"] < CLOUD_NEAR or absf(c["x"]) > 260.0:
			c = _new_cloud(CLOUD_FAR + randf_range(0.0, 40.0))  # se recicla al fondo
			_clouds[i] = c
		var s: float = c["s"]
		var basis := Basis.from_scale(Vector3(s, s, 1.0))
		_cloud_mm.set_instance_transform(i, Transform3D(basis, Vector3(c["x"], c["y"], -c["rel"])))
