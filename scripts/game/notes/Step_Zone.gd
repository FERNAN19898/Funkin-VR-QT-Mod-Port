extends Spatial

signal ready_to_hit(dir, sustain_length)
signal good_hit(dir, note_diff, global_origin)
signal miss
signal sustain_part_hit(dir, delta)
signal sustain_part_miss(delta)
signal overtap

const JUST_PRESSED_TIME = 0.035

const MAX_DIST_FROM_ZONE_CENTER = 0.15
#const HITBOX_LOCAL_BOTTOM_RIGHT = Vector3(-0.155, -0.075, -0.2)
const HITBOX_LOCAL_BOTTOM_RIGHT = Vector3(-0.145, -0.05, -0.15)
const POS_ADJUSTMENT = Vector3(0, -0.10, 0)
const SIZE_ADJUSTMENT = Vector3(0, 0.11, 0)
const DOWNSTROKE_ARM_VEL = 0.12
const DOWNSTROKE_HIT_VEL = -0.35
const STICK_STRUM_THRESHOLD = 0.55
var HALF_NOTE_DEPTH = 0.0425

# ---------- Level Function References ----------

var note_good_hit_callback: FuncRef
var note_miss_callback: FuncRef
var sustain_hit_callback: FuncRef
var sustain_miss_callback: FuncRef
var opponent_hit_callback: FuncRef
var hurt_hit_callback: FuncRef

# ---------- Level-Specific Variables ----------

export(bool) var must_press = false
export(bool) var step_zone_moves = false
export(bool) var test_step_zone = false

onready var note_models = [
	$Left_Lane/Note_Model,
	$Down_Lane/Note_Model,
	$Up_Lane/Note_Model,
	$Right_Lane/Note_Model
]
onready var sustain_parts = [
	$Left_Lane/Sustain_Part,
	$Down_Lane/Sustain_Part,
	$Up_Lane/Sustain_Part,
	$Right_Lane/Sustain_Part
]
onready var physical_note_list = $Note_List
onready var miss_sound_player = get_node_or_null("Miss_Sound_Player")

var particles = []

var _hurt_note_templates: Array = []
var _hurt_material_cache: Dictionary = {}
var _note_pools: Array = [[], [], [], []]
var _hurt_note_pools: Array = [[], [], [], []]
var _sustain_pools: Array = [[], [], [], []]
var _cached_botplay: bool = false

# Format in non-inverted order: PRA(strum_time, num_of_notes, dir, sustain_length, (dir, sustain_length, ...), ...)
var notes: PoolRealArray
var notes_in_play = []

# Only needed for player
var lanes
onready var lane_tween = get_node_or_null("Lane_Tween")

# Max of two zones
var zones_left_hand_in: Array = [-1, -1]
var zones_right_hand_in: Array = [-1, -1]
var _prev_left_hand_pos: Vector3 = Vector3.ZERO
var _prev_right_hand_pos: Vector3 = Vector3.ZERO
var _has_prev_hand_pos: bool = false
var _left_downstroke_armed: bool = false
var _right_downstroke_armed: bool = false
var _prev_left_stick_dirs: Array = [false, false, false, false]
var _prev_right_stick_dirs: Array = [false, false, false, false]

# ---------- Game Processing ----------

func _ready():
	on_ready()

func on_ready():
	adapt_to_video_driver()
	_init_note_pools()
	
	if must_press:
		player_setup()
	else:
		opponent_setup()

func _exit_tree():
	_free_pooled_nodes(_note_pools)
	_free_pooled_nodes(_hurt_note_pools)
	_free_pooled_nodes(_sustain_pools)
	for tmpl in _hurt_note_templates:
		if is_instance_valid(tmpl):
			tmpl.free()
	_hurt_note_templates.clear()
	_hurt_material_cache.clear()

func _free_pooled_nodes(pools: Array):
	for pool in pools:
		for node in pool:
			if is_instance_valid(node) && !node.is_inside_tree():
				node.free()
		pool.clear()

func _init_note_pools():
	_hurt_note_templates = []
	_hurt_material_cache.clear()
	for dir in range(4):
		var hurt_tmpl = note_models[dir].duplicate()
		hurt_tmpl.visible = false
		_apply_hurt_note_colors(hurt_tmpl)
		_hurt_note_templates.append(hurt_tmpl)
		
		for _i in range(10):
			var n = note_models[dir].duplicate()
			n.visible = false
			_note_pools[dir].append(n)
		for _i in range(6):
			var hn = hurt_tmpl.duplicate()
			hn.visible = false
			_hurt_note_pools[dir].append(hn)
		for _i in range(4):
			var s = sustain_parts[dir].duplicate()
			s.visible = false
			_sustain_pools[dir].append(s)

func player_setup():
	if !test_step_zone:
		note_good_hit_callback = funcref(get_parent(), "on_note_good_hit")
		note_miss_callback = funcref(get_parent(), "on_note_miss")
		sustain_hit_callback = funcref(get_parent(), "on_sustain_part_hit")
		sustain_miss_callback = funcref(get_parent(), "on_sustain_part_miss")
		if get_parent().has_method("on_hurt_note_hit"):
			hurt_hit_callback = funcref(get_parent(), "on_hurt_note_hit")
	
	translation = Settings.get_setting("step_zone", "location")
	rotation_degrees.x = Settings.get_setting("step_zone", "angle")
	
	var new_scale = Settings.get_setting("step_zone", "scale")
	scale = Vector3(new_scale, new_scale, new_scale)
	
	lanes = []
	
	for judgement_note in [$Left, $Down, $Up, $Right]:
		var hitbox_pos = judgement_note.global_transform.origin + (HITBOX_LOCAL_BOTTOM_RIGHT * scale.x) + (POS_ADJUSTMENT * scale.x)
		var hitbox_size = (HITBOX_LOCAL_BOTTOM_RIGHT.abs() * scale.x * 2) + (SIZE_ADJUSTMENT.abs() * scale.x)
#			hitbox_size += Vector3(0, 0, EXTRA_DEPTH * scale.x) if !(judgement_note == $Left || judgement_note == $Right) else Vector3(0, 0, (0.1 + EXTRA_DEPTH) * scale.x)
		
		if get_node_or_null("../" + judgement_note.name + "_Box"):
			var visual_box: Spatial = get_node("../" + judgement_note.name + "_Box")
			visual_box.global_transform.origin = hitbox_pos
			visual_box.scale = hitbox_size
		
		var lane_plane
		var lane_corner
		var lane_color: Color
		match judgement_note.name:
			"Left":
				lane_plane = $Left_Lane/Left_Plane
				lane_corner = $Left_Lane/Corner
				lane_color = $Left_Lane/Left_Plane.material_override.get_shader_param("color")
				
			"Down":
				lane_plane = $Down_Lane/Down_Plane
				lane_corner = $Down_Lane/Corner
				lane_color = $Down_Lane/Down_Plane.material_override.get_shader_param("color")
				
			"Up":
				lane_plane = $Up_Lane/Up_Plane
				lane_corner = $Up_Lane/Corner
				lane_color = $Up_Lane/Up_Plane.material_override.get_shader_param("color")
			
			"Right":
				lane_plane = $Right_Lane/Right_Plane
				lane_corner = $Right_Lane/Corner
				lane_color = $Right_Lane/Right_Plane.material_override.get_shader_param("color")
		
		lanes.append({
			judgement_origin = judgement_note.global_transform.origin,
			plane = lane_plane,
			corner = lane_corner,
			color = lane_color,
			
			just_pressed = false,
			# TODO: remove this shit
			just_pressed_time = 0, # The amount of time the game registers a just-press
			just_pressed_buffer = 0, # The amount of time in which you're allowed to do a just-press. 0 = not allowed to just-press
			continued_press = false,
			
			hitbox = AABB(hitbox_pos, hitbox_size)
		})

func opponent_setup():
	opponent_hit_callback = funcref(get_parent(), "on_opponent_hit")

func update(delta):
	_cached_botplay = Settings.has_setting("qt_gameplay", "botplay") && Settings.get_setting("qt_gameplay", "botplay")
	if !notes.empty():
		note_spawn_process()
	
	if !notes_in_play.empty():
		note_movement_process(delta)
		
	if must_press:
		player_process(delta)
	else:
		opponent_process()

func _get_scroll_distance() -> float:
	return Settings.PLAYER_SCROLL_DISTANCE if must_press else Settings.SCROLL_DISTANCE

func _get_scroll_time() -> float:
	return Settings.PLAYER_SCROLL_TIME if must_press else Settings.SCROLL_TIME

func note_spawn_process():
	var speed = Conductor.get_actual_scroll_speed()
	var spawn_lead = _get_scroll_time() / speed
	while !notes.empty() && Conductor.song_position >= notes[len(notes) - 1] - spawn_lead:
		var strum_time = notes[len(notes) - 1]
		notes.remove(len(notes) - 1)
		
		var num_of_notes = int(notes[len(notes) - 1])
		notes.remove(len(notes) - 1)
		
		for i in range(num_of_notes):
			var direction = int(notes[len(notes) - 1])
			notes.remove(len(notes) - 1)
			
			var sustain_length = notes[len(notes) - 1]
			notes.remove(len(notes) - 1)
			
			var note_type = int(round(notes[len(notes) - 1]))
			notes.remove(len(notes) - 1)
			
			spawn_note(direction, strum_time, sustain_length, note_type)

func note_movement_process(delta):
	var idxs_to_delete = PoolIntArray()
	var speed = Conductor.get_actual_scroll_speed()
	var scroll_dist = _get_scroll_distance()
	var scroll_delta = scroll_dist / _get_scroll_time() * speed * delta
	
	for idx in len(notes_in_play):
		var note = notes_in_play[idx]
		
		# Make the note move
		if must_press:
			if "note_model" in note:
				note.note_model.translation.z -= scroll_delta
			
			if "sustain_part" in note:
				note.sustain_part.translation.z -= scroll_delta
		else:
			if "note_model" in note:
				note.note_model.translation.y += scroll_delta
			
			if "sustain_part" in note:
				note.sustain_part.translation.y += scroll_delta
		
		# Check if it needs to be shown
		if "note_model" in note && !note.get("shown", false):
			var visible_check = note.note_model.translation.z <= scroll_dist if must_press else note.note_model.translation.y >= -scroll_dist
			
			if visible_check:
				note.shown = true
				if !note.get("is_invisible", false):
					note.note_model.visible = true
					particles[note.direction].restart()
				
				if "sustain_part" in note:
					note.sustain_part.visible = true
		
		# Check if we need to delete it
		if note.deletion_timer is float:
			if note.deletion_timer <= 0:
				if "note_model" in note:
					_release_note_model(note.direction, note.get("is_hurt", false), note.note_model)
				if "sustain_part" in note:
					_release_sustain_part(note.direction, note.sustain_part)
				
				idxs_to_delete.append(idx)
			else:
				note.deletion_timer -= delta
	
	# We invert idxs_to_delete bc if we start deleting from the start of the list, the order will be messed up
	# and delete the wrong notes
	idxs_to_delete.invert()
	
	for idx in idxs_to_delete:
		notes_in_play.remove(idx)

func player_process(delta):
	player_zone_process(delta)
	if !test_step_zone:
		player_note_process(delta)

func player_zone_process(delta):
	var cur_left_pos = Player.left_hand.global_transform.origin
	var cur_right_pos = Player.right_hand.global_transform.origin
	var left_downstroke_hit = false
	var right_downstroke_hit = false
	if _has_prev_hand_pos:
		var inv_dt = 1.0 / max(delta, 0.001)
		var left_vel_y = (cur_left_pos.y - _prev_left_hand_pos.y) * inv_dt
		var right_vel_y = (cur_right_pos.y - _prev_right_hand_pos.y) * inv_dt
		if left_vel_y >= DOWNSTROKE_ARM_VEL:
			_left_downstroke_armed = true
		elif _left_downstroke_armed && left_vel_y <= DOWNSTROKE_HIT_VEL:
			left_downstroke_hit = true
			_left_downstroke_armed = false
		if right_vel_y >= DOWNSTROKE_ARM_VEL:
			_right_downstroke_armed = true
		elif _right_downstroke_armed && right_vel_y <= DOWNSTROKE_HIT_VEL:
			right_downstroke_hit = true
			_right_downstroke_armed = false
	else:
		_has_prev_hand_pos = true
	_prev_left_hand_pos = cur_left_pos
	_prev_right_hand_pos = cur_right_pos
	
	for dir in Conductor.Directions.size():
		if lanes[dir].just_pressed_time > 0:
			lanes[dir].just_pressed_time -= delta
			
			# TODO: Replace these with tween flashes
			lanes[dir].plane.material_override.set_shader_param("color",
													 Color.white.linear_interpolate(lanes[dir].color, lanes[dir].just_pressed_time / JUST_PRESSED_TIME))
			lanes[dir].corner.material_override.albedo_color = lanes[dir].plane.material_override.get_shader_param("color")
		else:
			lanes[dir].just_pressed_time = 0
			lanes[dir].just_pressed = false
			
			# TODO: Replace these with tween flashes
			lanes[dir].plane.material_override.set_shader_param("color", lanes[dir].color)
			lanes[dir].corner.material_override.albedo_color = lanes[dir].color
		
		if lanes[dir].just_pressed_buffer > 0:
			lanes[dir].just_pressed_buffer -= delta
		else:
			lanes[dir].just_pressed_buffer = 0
	
	var stick_strum_active = Player.is_joystick_strum_active()
	var left_stick_now = [false, false, false, false]
	var right_stick_now = [false, false, false, false]
	var left_stick_just = [false, false, false, false]
	var right_stick_just = [false, false, false, false]
	
	if stick_strum_active:
		var ls = Player.get_stick_vector(false, 0.15)
		var rs = Player.get_stick_vector(true, 0.15)
		left_stick_now = [
			ls.x <= -STICK_STRUM_THRESHOLD,
			ls.y <= -STICK_STRUM_THRESHOLD,
			ls.y >= STICK_STRUM_THRESHOLD,
			ls.x >= STICK_STRUM_THRESHOLD
		]
		right_stick_now = [
			rs.x <= -STICK_STRUM_THRESHOLD,
			rs.y <= -STICK_STRUM_THRESHOLD,
			rs.y >= STICK_STRUM_THRESHOLD,
			rs.x >= STICK_STRUM_THRESHOLD
		]
		for d in range(4):
			left_stick_just[d] = left_stick_now[d] && !_prev_left_stick_dirs[d]
			right_stick_just[d] = right_stick_now[d] && !_prev_right_stick_dirs[d]
		_prev_left_stick_dirs = left_stick_now
		_prev_right_stick_dirs = right_stick_now
	else:
		_prev_left_stick_dirs = [false, false, false, false]
		_prev_right_stick_dirs = [false, false, false, false]
	
	zones_left_hand_in = []
	zones_right_hand_in = []
	
	for child in get_children():
		var dir
		
		match child.name:
			"Left_Lane":
				dir = Conductor.Directions.LEFT
			"Down_Lane":
				dir = Conductor.Directions.DOWN
			"Up_Lane":
				dir = Conductor.Directions.UP
			"Right_Lane":
				dir = Conductor.Directions.RIGHT
			_:
				continue
		
		if dir == null:
			continue
	
		var left_hand_within_zone = lanes[dir].hitbox.has_point(cur_left_pos)
		var right_hand_within_zone = lanes[dir].hitbox.has_point(cur_right_pos)
		var physical_active = GDScriptX.xor(left_hand_within_zone, right_hand_within_zone)
		var stick_held = stick_strum_active && (left_stick_now[dir] || right_stick_now[dir])
		var stick_hit = stick_strum_active && (left_stick_just[dir] || right_stick_just[dir])
		
		if physical_active:
			if left_hand_within_zone:
				zones_left_hand_in.append(dir)
			else:
				zones_right_hand_in.append(dir)
		elif stick_held:
			if left_stick_now[dir] && !(dir in zones_left_hand_in):
				zones_left_hand_in.append(dir)
			if right_stick_now[dir] && !(dir in zones_right_hand_in):
				zones_right_hand_in.append(dir)
		
		if physical_active || stick_held:
			var stroke_triggered = false
			if physical_active:
				stroke_triggered = left_downstroke_hit if left_hand_within_zone else right_downstroke_hit
			
			var should_trigger = (physical_active && (!lanes[dir].continued_press || stroke_triggered)) || stick_hit
			if should_trigger:
				if lanes[dir].just_pressed_time == 0 || stroke_triggered || stick_hit:
					lanes[dir].just_pressed = true
					lanes[dir].just_pressed_time = JUST_PRESSED_TIME
			
			lanes[dir].continued_press = true
			
			var zone_anim_player: AnimationPlayer
			match dir:
				Conductor.Directions.LEFT:  zone_anim_player = $Left/AnimationPlayer
				Conductor.Directions.DOWN:  zone_anim_player = $Down/AnimationPlayer
				Conductor.Directions.UP:    zone_anim_player = $Up/AnimationPlayer
				Conductor.Directions.RIGHT: zone_anim_player = $Right/AnimationPlayer
			
			if !zone_anim_player.current_animation == "Confirm":
				zone_anim_player.stop()
				zone_anim_player.play("Press")
			
		else:
			lanes[dir].continued_press = false
	
	# ASSUMPTION: zones_left_hand_in and zones_right_hand_in both have a length that is 2 or less
	
	if len(zones_left_hand_in) > 2:
		zones_left_hand_in = [zones_left_hand_in[0], zones_left_hand_in[1]]
	while len(zones_left_hand_in) < 2:
		zones_left_hand_in.append(-1)
	
	if len(zones_right_hand_in) > 2:
		zones_right_hand_in = [zones_right_hand_in[0], zones_right_hand_in[1]]
	while len(zones_right_hand_in) < 2:
		zones_right_hand_in.append(-1)

func player_note_process(delta):
#	var valid_lane_press = [false, false, false, false]
	
	for note in notes_in_play:
#		var dir = note.direction
#
#		if dir in zones_left_hand_in || dir in zones_right_hand_in:
		if "sustain_part" in note:
			player_sustained_note_check(note, delta)
		else:
			player_regular_note_check(note)

# Player Process Helper Functions

func within_safe_zone(strum_time, sustain_length = 0):
	return Conductor.song_position >= strum_time - Conductor.SAFE_ZONE * 0.75 && \
		   Conductor.song_position <= strum_time + sustain_length + Conductor.SAFE_ZONE

func within_hurt_zone(strum_time):
	return Conductor.song_position >= strum_time - Conductor.SAFE_ZONE * 0.3 && \
		   Conductor.song_position <= strum_time + Conductor.SAFE_ZONE * 0.35

func player_regular_note_check(note):
	if note.deletion_timer == null:
		var is_hurt = note.get("is_hurt", false)
		var is_botplay = _cached_botplay
		
		if is_botplay:
			if !is_hurt && Conductor.song_position >= note.strum_time:
				note_good_hit_callback.call_func(note.direction, 0.0, lanes[note.direction].judgement_origin)
				note.deletion_timer = 0.0
			elif is_hurt && Conductor.song_position >= note.strum_time + Conductor.SAFE_ZONE:
				note.deletion_timer = float(_get_scroll_time() / Conductor.get_actual_scroll_speed())
			return
		
		var in_hit_window = within_hurt_zone(note.strum_time) if is_hurt else within_safe_zone(note.strum_time)
		if in_hit_window && lanes[note.direction].just_pressed:
			lanes[note.direction].just_pressed = false
			lanes[note.direction].just_pressed_time = 0
			if is_hurt:
				if hurt_hit_callback:
					hurt_hit_callback.call_func(note.direction)
				else:
					note_miss_callback.call_func()
			else:
				note_good_hit_callback.call_func(note.direction, abs(note.strum_time - Conductor.song_position), lanes[note.direction].judgement_origin)
			note.deletion_timer = 0.0
		
		elif Conductor.song_position >= note.strum_time + (Conductor.SAFE_ZONE * 0.35 if is_hurt else Conductor.SAFE_ZONE):
			if !is_hurt:
				note_miss_callback.call_func()
			note.deletion_timer = float(_get_scroll_time() / Conductor.get_actual_scroll_speed()) # These should always be floats but it can't hurt to be sure

func player_sustained_note_check(note, delta):
	if note.deletion_timer == null:
		var is_botplay = _cached_botplay
		if is_botplay:
			if "note_model" in note:
				if Conductor.song_position >= note.strum_time:
					note_good_hit_callback.call_func(note.direction, 0.0, lanes[note.direction].judgement_origin)
					_release_note_model(note.direction, note.get("is_hurt", false), note.note_model)
					note.erase("note_model")
			else:
				sustain_hit_callback.call_func(note.direction, delta)
				if Conductor.song_position >= note.strum_time + note.sustain_length:
					note.deletion_timer = 0.0
				elif note.sustain_part.translation.z >= 0:
					note.sustain_part.get_node("Sustain_Length").scale.y = note.sustain_part.translation.z
			return
		
		# First, we check whether or not we hit the note part of the sustained note...
		if "note_model" in note:
			if within_safe_zone(note.strum_time) && lanes[note.direction].just_pressed:
				lanes[note.direction].just_pressed = false
				lanes[note.direction].just_pressed_time = 0
				note_good_hit_callback.call_func(note.direction, abs(note.strum_time - Conductor.song_position), lanes[note.direction].judgement_origin)
	#			emit_signal("good_hit", note.direction, abs(note.strum_time - Conductor.song_position), lanes[note.direction].judgement_origin)
				
				_release_note_model(note.direction, note.get("is_hurt", false), note.note_model)
				note.erase("note_model")
			
	#		elif !within_safe_zone(note.strum_time) && Conductor.song_position >= note.strum_time + Conductor.SAFE_ZONE:
			elif Conductor.song_position >= note.strum_time + Conductor.SAFE_ZONE:
				note_miss_callback.call_func()
	#			emit_signal("miss")
				
				_release_note_model(note.direction, note.get("is_hurt", false), note.note_model)
				note.erase("note_model")
		
		# ...then we check to see if we hit the sustain part of the sustained note
		else:
			if within_safe_zone(note.strum_time, note.sustain_length):
				if lanes[note.direction].continued_press:
					sustain_hit_callback.call_func(note.direction, delta)
	#				emit_signal("sustain_part_hit", note.direction, delta)
					
					if Conductor.song_position >= note.strum_time + note.sustain_length:
						note.deletion_timer = 0.0
					elif note.sustain_part.translation.z >= 0:
#						note.sustain_part.scale.z = (note.original_sustain_part_length + HALF_NOTE_DEPTH) - (note.original_sustain_part_length - note.sustain_part.translation.z)
						note.sustain_part.get_node("Sustain_Length").scale.y = note.sustain_part.translation.z
				else:
					sustain_miss_callback.call_func(delta)
	#				emit_signal("sustain_part_miss", delta)
			
	#		elif !within_safe_zone(note.strum_time, note.sustain_length) && Conductor.song_position >= note.strum_time + note.sustain_length + Conductor.SAFE_ZONE:
			elif Conductor.song_position >= note.strum_time + note.sustain_length + Conductor.SAFE_ZONE:
				sustain_miss_callback.call_func(delta)
	#			emit_signal("sustain_part_miss", delta)
				note.deletion_timer = float(_get_scroll_time() / Conductor.get_actual_scroll_speed())

func opponent_process():
	for note in notes_in_play:
		if "sustain_part" in note:
			if note.sustain_part.translation.y >= -note.original_sustain_part_length:
				note.sustain_part.get_node("Sustain_Length").scale.y = abs(note.sustain_part.translation.y)
			
			if Conductor.song_position >= note.strum_time && "note_model" in note:
				if !note.get("is_hurt", false):
					opponent_hit_callback.call_func(note.direction, note.sustain_length, note.get("no_anim", false))
#				emit_signal("opponent_hit", note.direction, note.sustain_length)
				
				_release_note_model(note.direction, note.get("is_hurt", false), note.note_model)
				note.erase("note_model")
		
		if Conductor.song_position >= note.strum_time + note.sustain_length:
			if !"sustain_part" in note && !note.get("is_hurt", false):
				opponent_hit_callback.call_func(note.direction, 0, note.get("no_anim", false))
			
			note.deletion_timer = 0.0

# ---------- Note Creation ----------

# ASSUMPTION: variable notes is empty
func generate_notes(chart):
	# First, we generate notes into a temp list
	var tmp_note_list = []
	var most_recent_note = PoolRealArray()
	
	for section in chart.sections:
		for note in section["sectionNotes"]:
			var strum_time = note[0] / 1000.0
			var sustain_length = note[2] / 1000.0
			
			var direction = int(note[1])
			if direction > 3:
				direction -= 4
			
			var raw_type = str(note[3]) if note.size() > 3 else ""
			var note_type = 0.0
			match raw_type:
				"Hurt Note":
					note_type = 1.0
				"No Animation":
					note_type = 2.0
				"Invisible Hurt Note":
					note_type = 3.0
			
			var should_add_to_list
			
			if must_press:
				should_add_to_list = (section["mustHitSection"] && int(note[1]) <= 3) || (!section["mustHitSection"] && int(note[1]) > 3)
			else:
				should_add_to_list = (!section["mustHitSection"] && int(note[1]) <= 3) || (section["mustHitSection"] && int(note[1]) > 3)
			
			if should_add_to_list:
				if !most_recent_note.empty():
					if most_recent_note[0] == strum_time:
						most_recent_note[1] += 1.0
						most_recent_note.append_array(PoolRealArray([float(direction), sustain_length, note_type]))
					else:
						tmp_note_list.append(most_recent_note)
						most_recent_note = PoolRealArray([strum_time, 1.0, float(direction), sustain_length, note_type])
				else:
					most_recent_note = PoolRealArray([strum_time, 1.0, float(direction), sustain_length, note_type])
	# Have to manually add the last note
	tmp_note_list.append(most_recent_note)
	
	# Then we sort the temp list and add its values into the actual list
	var strum_times = []
	
	for tmp_note in tmp_note_list:
		strum_times.append(tmp_note[0])
	
	strum_times.sort()
	
	while !tmp_note_list.empty():
		var idx = 0
		
		while strum_times[0] != tmp_note_list[idx][0]:
			idx += 1
		
		notes.append_array(tmp_note_list[idx])
		
		strum_times.remove(0)
		tmp_note_list.remove(idx)
	
	notes.invert()
	set_process(true)

func _acquire_note_model(dir: int, is_hurt: bool) -> Spatial:
	var pool: Array = _hurt_note_pools[dir] if is_hurt else _note_pools[dir]
	var node: Spatial
	if !pool.empty():
		node = pool.pop_back()
	else:
		node = _hurt_note_templates[dir].duplicate() if is_hurt else note_models[dir].duplicate()
	node.visible = false
	return node

func _release_note_model(dir: int, is_hurt: bool, node: Spatial):
	if !is_instance_valid(node):
		return
	node.visible = false
	if node.get_parent() == physical_note_list:
		physical_note_list.remove_child(node)
	var pool: Array = _hurt_note_pools[dir] if is_hurt else _note_pools[dir]
	pool.append(node)

func _acquire_sustain_part(dir: int) -> Spatial:
	var pool: Array = _sustain_pools[dir]
	var node: Spatial
	if !pool.empty():
		node = pool.pop_back()
	else:
		node = sustain_parts[dir].duplicate()
	node.visible = false
	return node

func _release_sustain_part(dir: int, node: Spatial):
	if !is_instance_valid(node):
		return
	node.visible = false
	if node.get_parent() == physical_note_list:
		physical_note_list.remove_child(node)
	_sustain_pools[dir].append(node)

func spawn_note(dir, strum_time_, sustain_length_ = 0, note_type = 0):
	var is_hurt = (note_type == 1 || note_type == 3)
	var no_anim = (note_type == 2)
	var is_invisible = (note_type == 3)
	
	var speed = Conductor.get_actual_scroll_speed()
	var scroll_vel = (_get_scroll_distance() / _get_scroll_time()) * speed
	var start_dist = (strum_time_ - Conductor.song_position) * scroll_vel
	
	# Reuse pooled note models and sustain parts to avoid per-note allocations
	var new_note_model = _acquire_note_model(dir, is_hurt)
	var new_sustain_part = _acquire_sustain_part(dir) if (sustain_length_ > 0 && !is_hurt) else null
	var original_sustain_part_length = sustain_length_ * scroll_vel if (sustain_length_ > 0 && !is_hurt) else 0
	
	# Find the lane it's supposed to be in
	var spawn_lane
	match dir:
		Conductor.Directions.LEFT:
			spawn_lane = $Left_Lane
		Conductor.Directions.DOWN:
			spawn_lane = $Down_Lane
		Conductor.Directions.UP:
			spawn_lane = $Up_Lane
		Conductor.Directions.RIGHT:
			spawn_lane = $Right_Lane
	
	# Add the note model and move it to its starting position
	physical_note_list.add_child(new_note_model)
	new_note_model.global_transform.origin = spawn_lane.global_transform.origin
	
	if must_press:
		new_note_model.translation.z = start_dist
	else:
		new_note_model.translation.y = -start_dist
	
	if sustain_length_ > 0 && !is_hurt:
		physical_note_list.add_child(new_sustain_part)
		new_sustain_part.global_transform.origin = new_note_model.global_transform.origin
		
		if must_press:
			new_sustain_part.translation.z += original_sustain_part_length
		else:
			new_sustain_part.translation.y -= original_sustain_part_length
		new_sustain_part.get_node("Sustain_Length").scale.y = original_sustain_part_length
	
	var note_data = {
		direction = dir,
		strum_time = strum_time_,
		sustain_length = sustain_length_,
		is_hurt = is_hurt,
		no_anim = no_anim,
		is_invisible = is_invisible,
		shown = false,
		note_model = new_note_model,
		deletion_timer = null
	}
	if sustain_length_ > 0 && !is_hurt:
		note_data.sustain_part = new_sustain_part
		note_data.original_sustain_part_length = original_sustain_part_length
	
	notes_in_play.append(note_data)

func _get_cached_hurt_material(orig_mat: ShaderMaterial) -> ShaderMaterial:
	if _hurt_material_cache.has(orig_mat):
		return _hurt_material_cache[orig_mat]
	var hurt_mat = orig_mat.duplicate()
	_set_hurt_shader_params(hurt_mat)
	_hurt_material_cache[orig_mat] = hurt_mat
	return hurt_mat

func _apply_hurt_note_colors(node):
	if node is MeshInstance:
		if node.material_override is ShaderMaterial:
			node.material_override = _get_cached_hurt_material(node.material_override)
		elif node.mesh:
			for i in range(node.mesh.get_surface_count()):
				var mat = node.get_active_material(i)
				if mat is ShaderMaterial:
					node.set_surface_material(i, _get_cached_hurt_material(mat))
	for child in node.get_children():
		_apply_hurt_note_colors(child)

func _set_hurt_shader_params(hurt_mat: ShaderMaterial):
	hurt_mat.set_shader_param("inner_color", Color(0.05, 0.05, 0.06, 1.0))
	hurt_mat.set_shader_param("side_color", Color(0.14, 0.02, 0.02, 1.0))
	hurt_mat.set_shader_param("middle_color", Color(0.95, 0.08, 0.08, 1.0))
	hurt_mat.set_shader_param("outer_color", Color(1.0, 0.05, 0.05, 1.0))

func clear_notes():
	for note in notes_in_play:
		if "note_model" in note:
			_release_note_model(note.direction, note.get("is_hurt", false), note.note_model)
		if "sustain_part" in note:
			_release_sustain_part(note.direction, note.sustain_part)
	
	for obj in physical_note_list.get_children():
		obj.queue_free()
	
	notes = PoolRealArray()
	notes_in_play = []

# ---------- Video Driver Functions ----------

func adapt_to_video_driver():
	var is_gles2 = OS.get_current_video_driver() == OS.VIDEO_DRIVER_GLES2
	
	_adapt_particles_to_vid_driver(is_gles2)
#	_adapt_notes_to_vid_driver(is_gles2)

func _adapt_particles_to_vid_driver(is_gles2):
	if is_gles2:
		particles = [
			$Left_Lane/Particles_GLES2,
			$Down_Lane/Particles_GLES2,
			$Up_Lane/Particles_GLES2,
			$Right_Lane/Particles_GLES2
		]
		$Left_Lane/Particles.queue_free()
		$Down_Lane/Particles.queue_free()
		$Up_Lane/Particles.queue_free()
		$Right_Lane/Particles.queue_free()
		
	else:
		particles = [
			$Left_Lane/Particles,
			$Down_Lane/Particles,
			$Up_Lane/Particles,
			$Right_Lane/Particles
		]
		$Left_Lane/Particles_GLES2.queue_free()
		$Down_Lane/Particles_GLES2.queue_free()
		$Up_Lane/Particles_GLES2.queue_free()
		$Right_Lane/Particles_GLES2.queue_free()

#func _adapt_notes_to_vid_driver(is_gles2):
#	# TMPFIX: GLES2 inner note materials
#	# TODO: Figure out what the actual fuck is wrong with the original down note in GLES2
#	if is_gles2:
#		$Left_Lane/Note_Model/Inner/Mesh.material_override = preload("res://assets/models/note/materials/Left_Note_Inner_GLES2.tres")
#		$Down_Lane/Note_Model/Inner/Mesh.material_override = preload("res://assets/models/note/materials/Down_Note_Inner_GLES2.tres")
#		$Up_Lane/Note_Model/Inner/Mesh.material_override = preload("res://assets/models/note/materials/Up_Note_Inner_GLES2.tres")
#		$Right_Lane/Note_Model/Inner/Mesh.material_override = preload("res://assets/models/note/materials/Right_Note_Inner_GLES2.tres")
