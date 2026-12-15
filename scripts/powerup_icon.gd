class_name PowerUpIcon
extends Control

const OUTLINE := Color("1b1d2a")
const OUTLINE_W := 3.5

var kind := "magnet"
var time := 0.0


func _init(k := "magnet", px := 100.0) -> void:
	kind = k
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if is_visible_in_tree():
		time += delta
		queue_redraw()  # para el latido suave


func _draw() -> void:
	var s := size.x / 100.0 * (1.0 + 0.04 * sin(time * 5.0))
	var rot := deg_to_rad(35.0) if kind == "magnet" else 0.0
	draw_set_transform(size / 2.0, rot, Vector2(s, s))
	match kind:
		"magnet": _draw_fork()
		"chili": _draw_chili()
		"fly": _draw_truck()


# Dibuja primero todos los contornos y luego los rellenos
func _fill_parts(parts: Array) -> void:
	for p in parts:
		var poly: PackedVector2Array = p[0]
		for o in Geometry2D.offset_polygon(poly, OUTLINE_W, Geometry2D.JOIN_ROUND):
			draw_colored_polygon(o, OUTLINE)
	for p in parts:
		var poly: PackedVector2Array = p[0]
		draw_colored_polygon(poly, p[1])


# ---------------------------------------------------------------------------
# TENEDOR
# ---------------------------------------------------------------------------

func _draw_fork() -> void:
	var silver := Color("e8ecf1")
	var parts := []
	for i in 4:
		var x0 := -17.5 + i * 10.0
		parts.append([PackedVector2Array([
			Vector2(x0, -46), Vector2(x0 + 5, -46),
			Vector2(x0 + 5, -16), Vector2(x0, -16),
		]), silver])
	# Base que une los dientes
	parts.append([PackedVector2Array([
		Vector2(-17.5, -18), Vector2(17.5, -18), Vector2(17.5, -8),
		Vector2(4, 4), Vector2(-4, 4), Vector2(-17.5, -8),
	]), silver])
	# Mango
	parts.append([PackedVector2Array([
		Vector2(-3.5, 2), Vector2(3.5, 2), Vector2(5, 46), Vector2(-5, 46),
	]), silver])
	_fill_parts(parts)
	# Brillo en el mango
	draw_line(Vector2(-1.2, 8), Vector2(-1.8, 40), Color(1, 1, 1, 0.8), 2.0)


# ---------------------------------------------------------------------------
# CHILE
# ---------------------------------------------------------------------------

func _chili_at(t: float) -> Array:
	var p0 := Vector2(-18, -30)
	var p1 := Vector2(-32, 12)
	var p2 := Vector2(26, 42)
	var pos := p0.lerp(p1, t).lerp(p1.lerp(p2, t), t)
	var dir := ((p1 - p0) * (1.0 - t) + (p2 - p1) * t).normalized()
	var n := Vector2(-dir.y, dir.x)
	var w := 14.0 * pow(1.0 - t, 0.75) * clampf(0.55 + t * 3.0, 0.0, 1.0)
	return [pos, n, w]


func _draw_chili() -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 21:
		var c := _chili_at(i / 20.0)
		left.append(c[0] + c[1] * c[2])
		right.append(c[0] - c[1] * c[2])
	right.reverse()
	right.remove_at(0)  # evita un punto repetido en la punta
	left.append_array(right)

	var parts := []
	parts.append([left, Color("e63946")])
	# Tallo verde
	parts.append([PackedVector2Array([
		Vector2(-26, -31), Vector2(-11, -31), Vector2(-13, -24), Vector2(-24, -24),
	]), Color("3fa34d")])
	parts.append([PackedVector2Array([
		Vector2(-21, -30), Vector2(-16, -30), Vector2(-9, -43), Vector2(-14, -44),
	]), Color("3fa34d")])
	_fill_parts(parts)

	# Brillo en el lomo
	var hl := PackedVector2Array()
	for i in range(3, 15):
		var c := _chili_at(i / 20.0)
		hl.append(c[0] + c[1] * c[2] * 0.5)
	draw_polyline(hl, Color(1, 1, 1, 0.45), 3.0, true)


# ---------------------------------------------------------------------------
# CAMIONETA
# ---------------------------------------------------------------------------

func _draw_truck() -> void:
	var parts := []
	# Carrocería baja
	parts.append([PackedVector2Array([
		Vector2(-44, -6), Vector2(44, -6), Vector2(44, 14), Vector2(-44, 14),
	]), Color("4a5560")])
	# Cabina
	parts.append([PackedVector2Array([
		Vector2(-28, -6), Vector2(-22, -24), Vector2(18, -24), Vector2(30, -6),
	]), Color("5d6a76")])
	# Ventanas
	parts.append([PackedVector2Array([
		Vector2(-22, -9), Vector2(-18, -21), Vector2(-3, -21), Vector2(-3, -9),
	]), Color("a9d6f5")])
	parts.append([PackedVector2Array([
		Vector2(1, -9), Vector2(1, -21), Vector2(15, -21), Vector2(23, -9),
	]), Color("a9d6f5")])
	# Faro delantero
	parts.append([PackedVector2Array([
		Vector2(38, -2), Vector2(44, -2), Vector2(44, 5), Vector2(38, 5),
	]), Color("ffd23f")])
	_fill_parts(parts)

	# Ruedas
	for x in [-26.0, 26.0]:
		draw_circle(Vector2(x, 15), 12.5, OUTLINE)
		draw_circle(Vector2(x, 15), 9.0, Color("23262e"))
		draw_circle(Vector2(x, 15), 4.0, Color("c3c8cf"))
