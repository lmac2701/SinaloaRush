class_name ObjectPool
extends Node3D
## Pool genérico de nodos 3D: se crean una vez, se esconden al devolverlos y se
## reutilizan. Si el nodo tiene pool_acquire()/pool_release() se llaman; si no,
## se oculta y se desactiva con process_mode (un Area3D/StaticBody3D
## desactivado sale del espacio de física).

var scene: PackedScene
var _free: Array[Node3D] = []
var _before_add := Callable()  # configura el nodo ANTES de entrar al árbol (p. ej. "type")


func setup(p_scene: PackedScene, prewarm := 0, before_add := Callable()) -> void:
	scene = p_scene
	_before_add = before_add
	for i in prewarm:
		_free.append(_create())


## Entrega un nodo libre (o crea uno si el pool se quedó corto).
func acquire() -> Node3D:
	var item: Node3D = _free.pop_back() if not _free.is_empty() else _create()
	if item.has_method("pool_acquire"):
		item.call("pool_acquire")
	else:
		item.visible = true
		item.process_mode = Node.PROCESS_MODE_INHERIT
	return item


func release(item: Node3D) -> void:
	if not is_instance_valid(item) or _free.has(item):
		return  # evita devolverlo dos veces
	_hide(item)
	_free.append(item)


## Devuelve un nodo a su pool; si no vino de uno, lo libera normalmente.
static func give_back(item: Node3D) -> void:
	if item.has_meta("pool"):
		var pool = item.get_meta("pool")
		if pool is ObjectPool:
			pool.release(item)
			return
	item.queue_free()


func _create() -> Node3D:
	var item := scene.instantiate() as Node3D
	item.set_meta("pool", self)
	if _before_add.is_valid():
		_before_add.call(item)
	add_child(item)
	_hide(item)
	return item


func _hide(item: Node3D) -> void:
	if item.has_method("pool_release"):
		item.call("pool_release")
	else:
		item.visible = false
		item.process_mode = Node.PROCESS_MODE_DISABLED
