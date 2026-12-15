class_name TutorialHint
extends CanvasLayer

const HOLD := 1                # segundos que se queda cada flecha
const FADE := 0.3
const ONLY_FIRST_TIME := false    # true = solo la primera vez que juegas
const SAVE_PATH := "user://seen_tutorial.flag"

const FILL := Color("ffd23f67")     # amarillo
const OUTLINE := Color("1b1d2a")  # contorno oscuro
const DIM := Color(0, 0, 0, 0.35) # oscurecido del fondo


class Gesture extends Control:
	var dir := Vector2.RIGHT
	var double := false
	var t := 0.0

	func _init(d: Vector2, dbl: bool) -> void:
		dir = d
		double = dbl
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		modulate.a = 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _shape(length: float, thick: float, head: float, head_w: float) -> PackedVector2Array:
		var half := length / 2.0
		var hl := half - head
		var th := thick / 2.0
		if double:
			return PackedVector2Array([
				Vector2(-half, 0), Vector2(-hl, -head_w), Vector2(-hl, -th),
				Vector2(hl, -th), Vector2(hl, -head_w), Vector2(half, 0),
				Vector2(hl, head_w), Vector2(hl, th), Vector2(-hl, th),
				Vector2(-hl, head_w),
			])
		return PackedVector2Array([
			Vector2(half, 0), Vector2(hl, -head_w), Vector2(hl, -th),
			Vector2(-half, -th), Vector2(-half, th), Vector2(hl, th),
			Vector2(hl, head_w),
		])

	func _draw() -> void:
		var base := minf(size.x, size.y)
		var length := base * (0.75 if double else 0.5)
		var pulse := 1.0 + 0.05 * sin(t * 7.0) if double else 1.0
		var move := 0.0 if double else sin(t * 6.0) * base * 0.03

		draw_set_transform(size / 2.0 + dir * move, dir.angle(), Vector2(pulse, 1.0))
		var pts := _shape(length, base * 0.07, base * 0.16, base * 0.17)
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, OUTLINE, base * 0.022, true)
		draw_colored_polygon(pts, FILL)


func _ready() -> void:
	if ONLY_FIRST_TIME:
		if FileAccess.file_exists(SAVE_PATH):
			queue_free()
			return
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		f.store_string("1")
		f.close()

	var dim := ColorRect.new()
	dim.color = DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.modulate.a = 0.0
	add_child(dim)

	var gestures: Array[Gesture] = [
		Gesture.new(Vector2.RIGHT, true),  # izquierda y derecha
		Gesture.new(Vector2.UP, false),    # saltar
		Gesture.new(Vector2.DOWN, false),  # agacharse
	]
	for g in gestures:
		add_child(g)

	var seq := create_tween()
	seq.tween_property(dim, "modulate:a", 1.0, FADE)
	for g in gestures:
		seq.tween_property(g, "modulate:a", 1.0, FADE)
		seq.tween_interval(HOLD)
		seq.tween_property(g, "modulate:a", 0.0, FADE)
	seq.tween_property(dim, "modulate:a", 0.0, FADE)
	seq.tween_callback(queue_free)
