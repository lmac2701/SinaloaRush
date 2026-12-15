extends Node3D

const FAR_DISTANCE := 10.0
const CLOSE_DISTANCE := 3.0
const DISTANCE_SMOOTHING := 3.0
const LANE_SMOOTHING := 6.0
const CHEF_FLY_PACE := 0.5
const ANIM_FILES := {	
	"idle": preload("res://assets/models/sushero/ChefIdle.fbx"),
}

@export var player: Node3D

var current_distance := FAR_DISTANCE

var anim_player: AnimationPlayer
var run_anim := ""
var current_anim := ""


func _ready() -> void:
	if player:
		global_position = Vector3(player.global_position.x, 0.0, player.global_position.z + FAR_DISTANCE)
		anim_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player:
		for anim_name in anim_player.get_animation_list():
			if anim_name != "RESET" and not ANIM_FILES.has(str(anim_name)):
				run_anim = anim_name
				break
		_load_extra_animations()
		anim_player.get_animation(run_anim).loop_mode = Animation.LOOP_LINEAR
		GameManager.game_over.connect(_on_game_over)
		_play(run_anim)


func _process(delta: float) -> void:
	if player == null:
		return
	if GameManager.has_powerup("fly"):
		current_distance += (GameManager.get_current_speed() - GameManager.speed * CHEF_FLY_PACE) * delta
	else:
		var target := CLOSE_DISTANCE if GameManager.chef_close else FAR_DISTANCE
		current_distance = lerpf(current_distance, target, DISTANCE_SMOOTHING * delta)
	var x := lerpf(global_position.x, player.global_position.x, LANE_SMOOTHING * delta)
	global_position = Vector3(x, 0.0, player.global_position.z + current_distance)
	if anim_player:
		if current_anim == run_anim:
			anim_player.speed_scale = clampf(GameManager.get_current_speed() / GameManager.START_SPEED, 1.0, 2.0)
		else:
			anim_player.speed_scale = 1.0


func _load_extra_animations() -> void:
	var root := anim_player.get_node(anim_player.root_node)
	var skeletons := root.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		push_warning("El chef no tiene Skeleton3D")
		return
	var skeleton_path := root.get_path_to(skeletons[0])
	var lib := anim_player.get_animation_library("")

	for key in ANIM_FILES:
		if lib.has_animation(key):
			continue
		var found := _extract_animation(ANIM_FILES[key])
		if found == null:
			push_warning("No se encontró animación en: " + key)
			continue
		var copy := found.duplicate() as Animation
		for i in range(copy.get_track_count() - 1, -1, -1):
			var bone := copy.track_get_path(i).get_concatenated_subnames()
			if bone == "":
				continue
			if bone.ends_with("Hips") and copy.track_get_type(i) in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]:
				copy.remove_track(i)
				continue
			copy.track_set_path(i, NodePath("%s:%s" % [skeleton_path, bone]))
		copy.loop_mode = Animation.LOOP_LINEAR if key == "idle" else Animation.LOOP_NONE
		lib.add_animation(key, copy)


func _extract_animation(res: Resource) -> Animation:
	if res is Animation:
		return res
	if res is AnimationLibrary:
		for anim_name in (res as AnimationLibrary).get_animation_list():
			if anim_name != "RESET":
				return (res as AnimationLibrary).get_animation(anim_name)
	if res is PackedScene:
		var instance := (res as PackedScene).instantiate()
		var source := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var result: Animation = null
		if source:
			for anim_name in source.get_animation_list():
				if anim_name != "RESET":
					result = source.get_animation(anim_name)
					break
		instance.free()
		return result
	return null


func _play(anim_name: String) -> void:
	if anim_player and anim_player.has_animation(anim_name):
		current_anim = anim_name
		anim_player.play(anim_name, 0.15)


func _on_game_over() -> void:
	_play("idle")
