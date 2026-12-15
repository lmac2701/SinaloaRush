class_name SceneryChunk
extends Node3D
## Decorado lateral de un tramo (40 m): cerros, cactus, casitas, edificios y mar.
## Se rellena en cada reciclaje con build(style). Solo MultiMesh + un plano de agua.

const LENGTH := 40.0
const WATER_X := 14.0   # la orilla queda a 14 m del centro
const SEA_SIDE := -1.0  # -1 = mar a la izquierda (junto a la franja azul de CarreteraMaza), 1 = derecha

const WATER_SHADER_CODE := """
shader_type spatial;
render_mode unshaded;
uniform vec4 shallow_color : source_color = vec4(0.30, 0.82, 0.80, 1.0);
uniform vec4 deep_color : source_color = vec4(0.04, 0.42, 0.62, 1.0);
uniform float shore_x = 14.0;
varying vec3 v_world;
void vertex() { v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float ax = abs(v_world.x);
	float depth = smoothstep(0.0, 1.0, (ax - shore_x) / 45.0);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, depth);
	col += 0.06 * (sin(v_world.z * 0.6 + TIME * 1.2 + ax * 0.3) * 0.5 + 0.5);
	float shore = shore_x + 1.0 + sin(v_world.z * 0.5 + TIME * 1.5) * 0.7;
	float foam = 1.0 - smoothstep(0.0, 0.9, abs(ax - shore));
	ALBEDO = mix(col, vec3(1.0), foam * 0.85);
}
"""

# Colores pastel de los edificios de Mazatlán
const BUILDING_COLORS := [
	Color("f4a6b7"), Color("ffd166"), Color("7bdff2"),
	Color("f7a072"), Color("b8e0a8"), Color("fff1d6"),
]

static var _mat: StandardMaterial3D
static var _water_mat: ShaderMaterial
static var _water_mesh: PlaneMesh
static var _sphere: SphereMesh
static var _box: BoxMesh
static var _capsule: CapsuleMesh

var _hills: MultiMeshInstance3D
var _blocks: MultiMeshInstance3D
var _cacti: MultiMeshInstance3D
var _water: MeshInstance3D


func _ready() -> void:
	_hills = _make_mm(_get_sphere(), 8)
	_blocks = _make_mm(_get_box(), 16)
	_cacti = _make_mm(_get_capsule(), 10)
	_water = MeshInstance3D.new()
	_water.mesh = _get_water_mesh()
	_water.material_override = _get_water_material()
	_water.position = Vector3(SEA_SIDE * (WATER_X + 50.0), 0.0, -LENGTH / 2.0)
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.visible = false
	add_child(_water)


func build(style: String) -> void:
	var h := 0
	var b := 0
	var c := 0
	match style:
		"mazatlan":
			# Edificios de colores en el lado izquierdo; el mar queda a la derecha
			for i in 7:
				var z := -(i + randf_range(0.15, 0.85)) * LENGTH / 7.0
				var s := Vector3(randf_range(6.0, 10.0), randf_range(7.0, 22.0), randf_range(3.5, 5.0))
				_put(_blocks, b, Vector3(-SEA_SIDE * randf_range(19.0, 30.0), s.y * 0.5, z), s, BUILDING_COLORS.pick_random())
				b += 1
			# Cerros lejanos (como el Crestón) detrás de los edificios
			for i in 2:
				var s := Vector3(randf_range(34.0, 44.0), randf_range(14.0, 22.0), randf_range(26.0, 34.0))
				_put(_hills, h, Vector3(-SEA_SIDE * randf_range(48.0, 60.0), 0.0, -randf_range(5.0, 35.0)), s, Color(0.32, 0.47, 0.42))
				h += 1
		_:  # "campo"
			for i in 4:
				var side := -1.0 if i % 2 == 0 else 1.0
				var s := Vector3(randf_range(18.0, 28.0), randf_range(5.0, 9.0), randf_range(14.0, 20.0))
				var col := Color(0.33, 0.52, 0.22).lerp(Color(0.5, 0.5, 0.27), randf())
				_put(_hills, h, Vector3(side * randf_range(34.0, 44.0), 0.0, -randf_range(5.0, 35.0)), s, col)
				h += 1
			for i in 8:  # cactus tipo órgano
				var side := -1.0 if randf() < 0.5 else 1.0
				var s := Vector3(randf_range(0.7, 1.0), randf_range(1.0, 2.0), randf_range(0.7, 1.0))
				_put(_cacti, c, Vector3(side * randf_range(15.0, 30.0), s.y, -randf() * LENGTH), s, Color(0.2, 0.45, 0.25))
				c += 1
			for i in 2:  # casitas
				var side := -1.0 if randf() < 0.5 else 1.0
				_put(_blocks, b, Vector3(side * randf_range(22.0, 32.0), 1.5, -randf_range(5.0, 35.0)),
					Vector3(5.0, 3.0, 5.0), Color("d9b38c").lerp(Color("c9794f"), randf()))
				b += 1
	# Se reservó el máximo y solo se dibujan los que se usan
	_hills.multimesh.visible_instance_count = h
	_blocks.multimesh.visible_instance_count = b
	_cacti.multimesh.visible_instance_count = c
	_water.visible = style == "mazatlan"


func _put(mmi: MultiMeshInstance3D, i: int, pos: Vector3, s: Vector3, color: Color, yaw := 0.0) -> void:
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(s)
	mmi.multimesh.set_instance_transform(i, Transform3D(basis, pos))
	mmi.multimesh.set_instance_color(i, color)


func _make_mm(mesh: Mesh, max_count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D  # formato y colores ANTES de instance_count
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = max_count
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _get_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# AABB fijo: evita recalcularlo en cada reciclaje
	mmi.custom_aabb = AABB(Vector3(-80.0, -5.0, -LENGTH - 10.0), Vector3(160.0, 60.0, LENGTH + 20.0))
	add_child(mmi)
	return mmi


static func _get_material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true  # usa el color de cada instancia
		_mat.roughness = 1.0
	return _mat


static func _get_sphere() -> SphereMesh:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radial_segments = 12
		_sphere.rings = 6
	return _sphere


static func _get_box() -> BoxMesh:
	if _box == null:
		_box = BoxMesh.new()
	return _box


static func _get_capsule() -> CapsuleMesh:
	if _capsule == null:
		_capsule = CapsuleMesh.new()
		_capsule.radial_segments = 8
		_capsule.rings = 4
	return _capsule


static func _get_water_mesh() -> PlaneMesh:
	if _water_mesh == null:
		_water_mesh = PlaneMesh.new()
		_water_mesh.size = Vector2(100.0, LENGTH + 0.4)
	return _water_mesh


static func _get_water_material() -> ShaderMaterial:
	if _water_mat == null:
		var sh := Shader.new()
		sh.code = WATER_SHADER_CODE
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = sh
		_water_mat.set_shader_parameter("shore_x", WATER_X)
	return _water_mat
