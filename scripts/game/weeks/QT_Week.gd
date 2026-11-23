extends Level

func on_ready():
	opponent = $QT
	metronome = $Girlfriend
	opponent_icons_idx = 70
	
	if Player.DEBUG:
		var debug_cam = preload("res://scripts/libraries/godot_extensions/DebugFreecam.gd").new()
		debug_cam.translation = Vector3(0, 1.0, 0)
		debug_cam.current = true
		add_child(debug_cam)
	
	_enable_lighting_on_node($Girlfriend)
	_set_health_bar_colors(Color(0.2, 0.75, 1.0, 1.0), Color(0.98, 0.25, 0.58, 1.0))
	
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

func set_songs():
	if !song_json_names.empty():
		return
	
	song_json_names = ["termination", "careless", "censory-overload", "terminate"]
	category = "qt"
	extensions = ["ogg", "ogg", "ogg", "ogg"]
	chart_type = SongChart.ChartType.SNIFF

func do_level_prep():
	var kb_node = get_node_or_null("QT_KB")
	var is_kb_song = songs[0].json_name in ["censory-overload", "terminate", "termination"]
	
	if is_kb_song && kb_node:
		$QT.hide()
		kb_node.show()
		opponent = kb_node
	else:
		if kb_node:
			kb_node.hide()
		$QT.show()
		opponent = $QT

func on_opponent_hit(dir, sustain_length):
	.on_opponent_hit(dir, sustain_length)
	
	if health > 0.2:
		update_health(-0.02)
