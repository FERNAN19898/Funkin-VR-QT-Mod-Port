extends Level

const TEST_TV_ANIM = "tv_attention" # Dejar "" para usar los eventos reales del chart

const TV_STATE_MAP = {
	0: "tv_static",
	1: "tv_alert",
	2: "tv_dodgewithyourbody",
	3: "tv_dodgeon3rdbeat",
	4: "tv_bewaresawblades",
	5: "tv_exclamation",
	6: "tv_static",
	7: "tv_bluescreen",
	8: "tv_attention",
	9: "tv_drop"
}

var _tv_nodes = []

func on_ready():
	has_multiple_onetime_events = true
	opponent = $QT
	metronome = $Girlfriend
	opponent_icons_idx = 70
	_tv_nodes = _find_tv_nodes(self)
	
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
	
	if TEST_TV_ANIM != "":
		onetime_events = []
		_set_all_tvs(TEST_TV_ANIM)
	else:
		_set_all_tvs("tv_static")
		_load_song_events(songs[0].json_name)

func _find_tv_nodes(node) -> Array:
	var result = []
	if node != self && node.has_method("play_animation") && node.has_method("set_screen_enabled"):
		result.append(node)
	for child in node.get_children():
		result += _find_tv_nodes(child)
	return result

func _load_song_events(json_name: String):
	onetime_events = []
	var paths = [
		"res://assets/data/qt/" + json_name + "/events.json",
		"res://assets/data/qt/" + json_name + "/" + json_name + difficulty + ".json"
	]
	var tv_func = funcref(self, "_on_street_tv_state")
	
	for path in paths:
		var file = File.new()
		if !file.file_exists(path):
			continue
		if file.open(path, File.READ) != OK:
			continue
		var parsed = JSON.parse(file.get_as_text()).result
		file.close()
		if typeof(parsed) != TYPE_DICTIONARY || !parsed.has("song") || !parsed["song"].has("events"):
			continue
		
		for ev_group in parsed["song"]["events"]:
			var time_sec = float(ev_group[0]) / 1000.0
			for ev in ev_group[1]:
				var ev_name = str(ev[0])
				var val1 = str(ev[1])
				if ev_name == "streetTV state":
					onetime_events.append([
						time_sec,
						-1,
						tv_func,
						[int(val1)]
					])
	
	print("QT_Week -> TVs: ", _tv_nodes.size(), " | Eventos TV cargados: ", onetime_events.size())

func _on_street_tv_state(state_id: int):
	var anim_name = TV_STATE_MAP.get(state_id, "tv_static")
	_set_all_tvs(anim_name)

func _set_all_tvs(anim_name: String):
	for tv in _tv_nodes:
		tv.play_animation(anim_name)

func on_opponent_hit(dir, sustain_length):
	.on_opponent_hit(dir, sustain_length)
	
	if health > 0.2:
		update_health(-0.02)
