extends Character

const HEAD_BONE_NAME = "Bone_005_24"
const MAX_YAW_DEG = 25.0
const MAX_PITCH_DEG = 15.0
const HEAD_TRACK_SPEED = 8.0
const WEIGHT_BLEND_SPEED = 6.0
const HEAD_TARGET_Y_OFFSET = -0.15
const SUSTAIN_HOLD_RATIO = 0.45

var _skeleton: Skeleton = null
var _head_bone_idx = -1
var _head_weight = 0.0
var _current_head_quat = Quat.IDENTITY
var _has_head_quat = false
var _sustain_remaining = 0.0
var _sustain_paused = false

func on_ready():
	.on_ready()
	_skeleton = _find_skeleton(get_node_or_null("Bone_63"))
	if !_skeleton:
		_skeleton = _find_skeleton(self)
	if _skeleton:
		_head_bone_idx = _skeleton.find_bone(HEAD_BONE_NAME)

func _find_skeleton(node) -> Skeleton:
	if !node:
		return null
	if node is Skeleton:
		return node
	for child in node.get_children():
		var found = _find_skeleton(child)
		if found:
			return found
	return null

func set_up_anim_info():
	anim_player_list = [$AnimationPlayer]
	
	anim_dicts = {
		"Idle": ["Idle"],
		Conductor.Directions.LEFT: ["Left"],
		Conductor.Directions.DOWN: ["Down"],
		Conductor.Directions.UP: ["Up"],
		Conductor.Directions.RIGHT: ["Right"]
	}

func _sync_anim_players(anim):
	var cur_anim_dict = anim_dicts[anim]
	var speed = 2.1 if cur_anim_dict[0] == "Idle" else 1.0
	if anim_player_list.size() > 0:
		anim_player_list[0].playback_speed = 1.0
	anim_player_list[0].play(cur_anim_dict[0], 0.08, speed)

func play_anim(anim, hold_or_sustain_time = 0, overriding_time = false, uninterrupted = false):
	if !uninterrupted_anim:
		_sustain_paused = false
		_sustain_remaining = hold_or_sustain_time if (!overriding_time && hold_or_sustain_time > 0) else 0.0
	.play_anim(anim, hold_or_sustain_time, overriding_time, uninterrupted)

func stop():
	.stop()
	_sustain_remaining = 0.0
	_sustain_paused = false
	if anim_player_list.size() > 0:
		anim_player_list[0].playback_speed = 1.0
	if _skeleton && _head_bone_idx != -1:
		_head_weight = 0.0
		_has_head_quat = false
		_skeleton.set_bone_global_pose_override(_head_bone_idx, Transform(), 0.0, false)

func _process(delta):
	._process(delta)
	_update_sustain_loop(delta)
	_update_head_tracking(delta)

func _update_sustain_loop(delta):
	if anim_player_list.empty():
		return
	var anim_player: AnimationPlayer = anim_player_list[0]
	var cur_anim = anim_player.assigned_animation
	if cur_anim == "" || cur_anim == "Idle":
		_sustain_remaining = 0.0
		_sustain_paused = false
		anim_player.playback_speed = 1.0
		return
	
	if _sustain_remaining > 0.0:
		_sustain_remaining -= delta
		var hold_pos = anim_player.current_animation_length * SUSTAIN_HOLD_RATIO
		if !_sustain_paused && anim_player.current_animation_position >= hold_pos:
			_sustain_paused = true
			anim_player.seek(hold_pos, true)
			anim_player.playback_speed = 0.0
	elif _sustain_paused:
		_sustain_paused = false
		anim_player.playback_speed = 1.0

func _update_head_tracking(delta):
	if !_skeleton || _head_bone_idx == -1:
		return
	
	var cam = get_viewport().get_camera()
	var can_track = anim_player_list.size() > 0 && anim_player_list[0].assigned_animation != "Idle_Tired"
	var target_weight = 1.0 if (can_track && cam != null) else 0.0
	
	_head_weight = lerp(_head_weight, target_weight, clamp(WEIGHT_BLEND_SPEED * delta, 0.0, 1.0))
	
	if _head_weight <= 0.001 && target_weight == 0.0:
		_head_weight = 0.0
		_has_head_quat = false
		_skeleton.set_bone_global_pose_override(_head_bone_idx, Transform(), 0.0, false)
		return
	
	# Evaluar primero la pose limpia (sin nuestro override) para evitar retroalimentación
	_skeleton.set_bone_global_pose_override(_head_bone_idx, Transform(), 0.0, false)
	var bone_pose: Transform = _skeleton.get_bone_global_pose(_head_bone_idx)
	var base_quat: Quat = bone_pose.basis.get_rotation_quat()
	
	if !_has_head_quat:
		_current_head_quat = base_quat
		_has_head_quat = true
	
	var target_quat: Quat = base_quat
	if can_track && cam:
		var target_world = cam.global_transform.origin + Vector3(0, HEAD_TARGET_Y_OFFSET, 0)
		var cam_local = _skeleton.to_local(target_world)
		var to_cam = cam_local - bone_pose.origin
		if to_cam.length_squared() > 0.0001:
			var local_dir = bone_pose.basis.xform_inv(to_cam.normalized()).normalized()
			var yaw = clamp(atan2(local_dir.x, local_dir.z), deg2rad(-MAX_YAW_DEG), deg2rad(MAX_YAW_DEG))
			var pitch = clamp(-asin(clamp(local_dir.y, -1.0, 1.0)), deg2rad(-MAX_PITCH_DEG), deg2rad(MAX_PITCH_DEG))
			var delta_rot = Quat(Vector3.UP, yaw) * Quat(Vector3.RIGHT, pitch)
			target_quat = base_quat * delta_rot
	
	_current_head_quat = _current_head_quat.slerp(target_quat, clamp(HEAD_TRACK_SPEED * delta, 0.0, 1.0))
	var override_basis = Basis(_current_head_quat).scaled(bone_pose.basis.get_scale())
	var override_pose = Transform(override_basis, bone_pose.origin)
	
	_skeleton.set_bone_global_pose_override(_head_bone_idx, override_pose, _head_weight, true)
