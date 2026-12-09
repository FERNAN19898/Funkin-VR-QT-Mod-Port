extends Reference

var _level: Level = null
var _stage: Spatial = null
var _stage_base_origin: Vector3 = Vector3.ZERO
var _tv_nodes: Array = []
var _tvs_by_name: Dictionary = {}

var _shake_timer: float = 0.0
var _shake_intensity: float = 0.0

func init(level: Level):
	_level = level
	_stage = level.get_node_or_null("Street")
	if _stage:
		_stage_base_origin = _stage.translation
	if _stage && _stage.has_node("TVs"):
		_tv_nodes = []
		for child in _stage.get_node("TVs").get_children():
			if child.has_method("play_animation"):
				_tv_nodes.append(child)
	else:
		_tv_nodes = _find_tv_nodes(level)
	_tvs_by_name.clear()
	for tv in _tv_nodes:
		_tvs_by_name[tv.name] = tv

func setup_song(json_name: String, difficulty: String):
	cleanup()
	_level.onetime_events = []
	set_all_tvs("tv_static")
	_load_json_tv_events(json_name, difficulty)
	
	if !_is_opt("qt_gameplay", "modcharts", true):
		return
	
	match json_name:
		"carefree":
			_setup_carefree()
		"careless":
			_setup_careless()
		"censory-overload":
			_setup_censory_overload()
		"terminate", "termination":
			_setup_termination()

func update(delta: float):
	if _shake_timer > 0.0 && _stage:
		_shake_timer -= delta
		if _shake_timer <= 0.0:
			_shake_timer = 0.0
			_stage.translation = _stage_base_origin
		else:
			_stage.translation = _stage_base_origin + Vector3(
				rand_range(-_shake_intensity, _shake_intensity),
				rand_range(-_shake_intensity, _shake_intensity),
				rand_range(-_shake_intensity, _shake_intensity)
			)

func cleanup():
	_shake_timer = 0.0
	_shake_intensity = 0.0
	if _stage:
		_stage.translation = _stage_base_origin
	set_hud_visible(true)
	set_strums_visible(true)

# ---------- Modcharts por Canción ----------

func _setup_carefree():
	# Eventos específicos de Carefree
	pass

func _setup_careless():
	# Eventos específicos de Careless
	pass

func _setup_censory_overload():
	# Eventos específicos de Censory-Overload
	pass

func _setup_termination():
	pass

# ---------- Helpers para Modchart ----------

func set_all_tvs(anim_name: String):
	for tv in _tv_nodes:
		tv.set_screen_enabled(true)
		tv.play_animation(anim_name)

func set_tv(tv_name: String, anim_name: String):
	if _tvs_by_name.has(tv_name):
		var tv = _tvs_by_name[tv_name]
		if anim_name == "":
			tv.set_screen_enabled(false)
		else:
			tv.set_screen_enabled(true)
			tv.play_animation(anim_name)

func set_tv_idx(idx: int, anim_name: String):
	if idx >= 0 && idx < _tv_nodes.size():
		var tv = _tv_nodes[idx]
		if anim_name == "":
			tv.set_screen_enabled(false)
		else:
			tv.set_screen_enabled(true)
			tv.play_animation(anim_name)

func set_hud_visible(is_visible: bool):
	if !_is_opt("qt_gameplay", "modcharts", true) && !is_visible:
		return
	if _level && _level.get_node_or_null("HUD"):
		_level.get_node("HUD").visible = is_visible

func set_strums_visible(is_visible: bool):
	if !_is_opt("qt_gameplay", "modcharts", true) && !is_visible:
		return
	if _level:
		_level.player_step_zone.visible = is_visible
		_level.opponent_step_zone.visible = is_visible

func shake_stage(intensity: float = 0.08, duration: float = 0.25):
	if !_is_opt("qt_graphics", "stage_shake", true):
		return
	_shake_intensity = intensity
	_shake_timer = duration

func is_flashing_enabled() -> bool:
	return _is_opt("qt_graphics", "flashing_lights", true)

func is_camera_fx_enabled() -> bool:
	return _is_opt("qt_graphics", "camera_effects", true)

func is_sawblade_enabled() -> bool:
	return _is_opt("qt_gameplay", "sawblade_mechanic", true)

func is_classic_mode() -> bool:
	return _is_opt("qt_gameplay", "classic_mode", false)

func _is_opt(section: String, key: String, default_val: bool) -> bool:
	if Settings.has_setting(section, key):
		return bool(Settings.get_setting(section, key))
	return default_val

func _add_beat_event(beat: float, method_name: String, args: Array = []):
	_level.onetime_events.append([
		beat,
		Conductor.Notes.QUARTER,
		funcref(self, method_name),
		args
	])

func _add_time_event(time_sec: float, method_name: String, args: Array = []):
	_level.onetime_events.append([
		time_sec,
		-1,
		funcref(self, method_name),
		args
	])

# ---------- Carga Automática de Eventos JSON ----------

func _find_tv_nodes(node: Node) -> Array:
	var result = []
	if node != _level && node.has_method("play_animation") && node.has_method("set_screen_enabled"):
		result.append(node)
	for child in node.get_children():
		result += _find_tv_nodes(child)
	return result

func _load_json_tv_events(json_name: String, difficulty: String):
	var chart_path = "res://assets/data/qt/" + json_name + "/" + json_name + difficulty + ".json"
	if json_name == "termination":
		if is_classic_mode():
			chart_path = "res://assets/data/qt/termination/termination-hard.json"
		elif difficulty == "-hard":
			chart_path = "res://assets/data/qt/termination/termination.json"
	
	var paths = [
		"res://assets/data/qt/" + json_name + "/events.json",
		chart_path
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
				if str(ev[0]) == "streetTV state":
					_level.onetime_events.append([
						time_sec,
						-1,
						tv_func,
						[int(str(ev[1]))]
					])

func _on_street_tv_state(state_id: int):
	match state_id:
		0:
			set_all_tvs("tv_static")
		1:
			set_all_tvs("tv_alert")
		2:
			for idx in [0, 2, 3, 5, 7]:
				set_tv_idx(idx, "")
			set_tv_idx(1, "tv_bewaresawblades")
			set_tv_idx(4, "tv_dodgewithyourbody")
			set_tv_idx(6, "tv_dodgeon3rdbeat")
		3:
			for idx in [0, 2, 3, 5, 7]:
				set_tv_idx(idx, "")
			for idx in [1, 4, 6]:
				set_tv_idx(idx, "tv_goodluck")
		4:
			set_all_tvs("tv_static")
			set_tv_idx(1, "tv_exclamation")
			set_tv_idx(6, "tv_watchout")
		5:
			set_all_tvs("tv_static")
			set_tv_idx(1, "tv_gear")
			set_tv_idx(4, "tv_eye")
			set_tv_idx(5, "tv_chains")
			set_tv_idx(6, "tv_eye")
			
		6:
			set_all_tvs("tv_glitch")
		7:
			set_all_tvs("tv_bluescreen")
		8:
			# Heart no hecho aun
			set_all_tvs("tv_geat")
		9:
			set_all_tvs("tv_static")
			set_tv_idx(1, "tv_exclamation")
			set_tv_idx(2, "tv_incomingdrop")
			set_tv_idx(4, "tv_incomingdrop")
			set_tv_idx(5, "tv_exclamation")
			set_tv_idx(6, "tv_incomingdrop")
		24 | 420 | 69:  
			# Sweet hazard
			set_all_tvs("tv_sus")
		198: 
			# My own sussy mongus
			set_all_tvs("tv_fersususmongus")
