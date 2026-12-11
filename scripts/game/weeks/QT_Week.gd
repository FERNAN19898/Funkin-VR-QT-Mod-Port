extends Level

var _modchart = preload("res://scripts/game/weeks/QT_Modchart.gd").new()

func on_ready():
	has_multiple_onetime_events = true
	opponent = $QT
	metronome = $Girlfriend
	opponent_icons_idx = 70
	_modchart.init(self)
	
	if Player.DEBUG:
		var debug_cam = preload("res://scripts/libraries/godot_extensions/DebugFreecam.gd").new()
		debug_cam.translation = Vector3(0, 1.0, 0)
		debug_cam.current = true
		add_child(debug_cam)
	
	_enable_lighting_on_node($Girlfriend)
	_make_matte_lit($QT)
	_make_matte_lit(get_node_or_null("QT_KB"))
	
	.on_ready()

func _set_health_bar_colors(player_color: Color, opponent_color: Color):
	_set_node_albedo(player_health_bar, player_color)
	_set_node_albedo(opponent_health_bar, opponent_color)

func _set_node_albedo(node, color: Color):
	if node is MeshInstance:
		if node.material_override is SpatialMaterial:
			var mat_copy = node.material_override.duplicate()
			mat_copy.albedo_color = color
			node.material_override = mat_copy
		elif node.mesh:
			for i in range(node.mesh.get_surface_count()):
				var mat = node.get_active_material(i)
				if mat is SpatialMaterial:
					var mat_copy = mat.duplicate()
					mat_copy.albedo_color = color
					node.set_surface_material(i, mat_copy)
	for child in node.get_children():
		_set_node_albedo(child, color)

func _enable_lighting_on_node(node):
	if node is MeshInstance && node.mesh:
		for i in range(node.mesh.get_surface_count()):
			var mat = node.get_active_material(i)
			if mat is SpatialMaterial && mat.flags_unshaded:
				var mat_copy = mat.duplicate()
				mat_copy.flags_unshaded = false
				node.set_surface_material(i, mat_copy)
	
	for child in node.get_children():
		_enable_lighting_on_node(child)

func _make_matte_lit(node):
	if !node:
		return
	if node is MeshInstance && node.mesh && !("outline" in node.name.to_lower()):
		for i in range(node.mesh.get_surface_count()):
			var mat = node.get_active_material(i)
			if mat is SpatialMaterial && !mat.flags_unshaded && !("outline" in mat.resource_name.to_lower()):
				var mat_copy = mat.duplicate()
				mat_copy.metallic = 0.0
				mat_copy.metallic_specular = 0.0
				mat_copy.roughness = 1.0
				node.set_surface_material(i, mat_copy)
	
	for child in node.get_children():
		_make_matte_lit(child)

func set_songs():
	if !song_json_names.empty():
		return
	
	song_json_names = ["termination", "censory-overload", "termination"]
	category = "qt"
	extensions = ["ogg", "ogg", "ogg", "ogg"]
	chart_type = SongChart.ChartType.SNIFF

func do_level_prep():
	var kb_node = get_node_or_null("QT_KB")
	var is_kb_song = songs[0].json_name in ["censory-overload", "terminate", "termination"]
	
	if is_kb_song && kb_node:
		$QT.hide()
		kb_node.show()
		kb_node.idle_speed = 0.6 if songs[0].json_name == "censory-overload" else 2.1
		opponent = kb_node
		_set_health_bar_colors(Color(0.2, 0.75, 1.0, 1.0), Color(1, 0, 0, 1.0))
	else:
		if kb_node:
			kb_node.hide()
		$QT.show()
		opponent = $QT
		_set_health_bar_colors(Color(0.2, 0.75, 1.0, 1.0), Color(0.98, 0.25, 0.58, 1.0))
	
	_apply_stage_palette(songs[0].json_name)
	_apply_classic_voices(songs[0])
	_modchart.setup_song(songs[0].json_name, difficulty)

func _apply_classic_voices(chart):
	if !chart || !chart.needs_vocals:
		return
	var use_classic = Settings.has_setting("qt_misc", "classic_voices") && Settings.get_setting("qt_misc", "classic_voices")
	if !use_classic:
		return
	var classic_path = "res://assets/music/qt/" + chart.json_name + "/Voices-classic." + chart.extension
	if ResourceLoader.exists(classic_path):
		var classic_stream = load(classic_path)
		if classic_stream:
			chart.vocals = classic_stream
			if Conductor.vocals:
				Conductor.vocals.stream = classic_stream

func on_update(delta):
	.on_update(delta)
	_modchart.update(delta)

func do_level_cleanup():
	.do_level_cleanup()
	_modchart.cleanup()

func _apply_stage_palette(json_name: String):
	var stage = get_node_or_null("Street")
	if !stage:
		return
	
	var is_cute = json_name in ["carefree", "cessation"]
	
	var main_light = stage.get_node_or_null("Main_Light")
	if main_light:
		main_light.light_energy = 0.15
	
	var floor_center = stage.get_node_or_null("Floor/Center")
	if floor_center && floor_center.material:
		floor_center.material.albedo_color = Color(0.980392, 0.501961, 0.615686, 1) if is_cute else Color(0.19, 0.19, 0.19, 1)
	
	var wall_left = stage.get_node_or_null("Walls/Left")
	if wall_left && wall_left.material:
		wall_left.material.albedo_color = Color(0.85098, 0.54902, 0.65098, 1) if is_cute else Color(1, 1, 1, 1)
	
	var wall_right = stage.get_node_or_null("Walls/Right")
	if wall_right && wall_right.material:
		wall_right.material.albedo_color = Color(0.85098, 0.54902, 0.65098, 1) if is_cute else Color(1, 1, 1, 1)
	
	var wall_back = stage.get_node_or_null("Walls/Back")
	if wall_back && wall_back.material:
		wall_back.material.albedo_color = Color(0.85, 0.55, 0.65, 1) if is_cute else Color(1, 1, 1, 1)
	
	var world_env = stage.get_node_or_null("WorldEnvironment")
	if world_env && world_env.environment:
		var env: Environment = world_env.environment
		env.background_color = Color(0.03, 0.03, 0.05, 1)
		env.fog_color = Color(0.03, 0.03, 0.05, 1)
		env.ambient_light_color = Color(0.22, 0.22, 0.3, 1)
		env.ambient_light_energy = 0.12
		env.fog_depth_begin = 4.0
		env.fog_depth_end = 14.0

func on_opponent_hit(dir, sustain_length, no_anim = false):
	.on_opponent_hit(dir, sustain_length, no_anim)
	
	if health > 0.2:
		update_health(-0.02)

func on_hurt_note_hit(dir):
	if Player.DEBUG:
		return
	
	update_number_stat("combo", combo_number, 0, true)
	if health - 0.05 <= 0:
		Player.death_reason = "Hit a Hurt Note"
	update_health(-0.05 )
	Conductor.vocals.volume_db = -80
	
	if player_step_zone.miss_sound_player:
		player_step_zone.miss_sound_player.stop()
		player_step_zone.miss_sound_player.stream = miss_sounds[randi() % len(miss_sounds)]
		player_step_zone.miss_sound_player.play()
	
	Player.set_rumble(dir in player_step_zone.zones_right_hand_in, 0.8)
