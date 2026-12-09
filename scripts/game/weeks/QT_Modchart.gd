extends Reference

const SAW_ALERT_ANIMS = [
	"tv_saws_alerts/single",
	"tv_saws_alerts/double",
	"tv_saws_alerts/triple",
	"tv_saws_alerts/quad"
]
const CENTER_TV_RESUME_DELAY: float = 2.0

var _level: Level = null
var _stage: Spatial = null
var _stage_base_origin: Vector3 = Vector3.ZERO
var _tv_nodes: Array = []
var _tvs_by_name: Dictionary = {}
var _center_tv = null
var _alert_sound_manager = null
var _gas_jets: Array = []

var _center_tv_alert_active: bool = false
var _center_tv_resume_timer: float = 0.0
var _center_tv_desired_anim: String = "tv_static"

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
	
	_center_tv = _tvs_by_name.get("TV_Center_Top", null)
	if !_center_tv:
		_center_tv = _tvs_by_name.get("TV_Center", null)
	if _center_tv:
		if !_center_tv.is_connected("animation_finished", self, "_on_center_tv_anim_finished"):
			_center_tv.connect("animation_finished", self, "_on_center_tv_anim_finished")
		_alert_sound_manager = _center_tv.get_node_or_null("Alert_SoundManager")
	else:
		_alert_sound_manager = null
	
	_gas_jets = []
	if _stage && _stage.has_node("GasEffects"):
		for child in _stage.get_node("GasEffects").get_children():
			if child.has_method("trigger_burst"):
				_gas_jets.append(child)
	else:
		_gas_jets = _find_gas_jets(level)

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
	if _center_tv_resume_timer > 0.0:
		_center_tv_resume_timer -= delta
		if _center_tv_resume_timer <= 0.0:
			_center_tv_resume_timer = 0.0
			if !_center_tv_alert_active && _center_tv:
				_apply_tv_anim(_center_tv, _center_tv_desired_anim, true)
	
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
	_center_tv_alert_active = false
	_center_tv_resume_timer = 0.0
	_center_tv_desired_anim = "tv_static"
	if _alert_sound_manager:
		if _alert_sound_manager.has_method("stop_alert"):
			_alert_sound_manager.stop_alert()
		else:
			_alert_sound_manager.stop()
	if _center_tv:
		_center_tv.set_screen_enabled(true)
	for jet in _gas_jets:
		if jet && jet.has_method("stop_burst"):
			jet.stop_burst()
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
	# Port directo de PlayState.hx (beatHit -> case 'censory-overload')
	for beat in range(80, 209, 16):
		_add_beat_event(float(beat), "_on_gas_effect", ["burst"])
	for beat in range(304, 433, 8):
		_add_beat_event(float(beat), "_on_gas_effect", ["burstfast"])
	for beat in range(560, 689, 4):
		_add_beat_event(float(beat), "_on_gas_effect", ["burstfaster"])
	_add_beat_event(702.0, "_on_gas_effect", ["burst"])
	for beat in range(834, 961, 4):
		_add_beat_event(float(beat), "_on_gas_effect", ["burstfaster"])

func _setup_termination():
	pass

# ---------- Helpers para Modchart ----------

func _apply_tv_anim(tv, anim_name: String, force: bool = false):
	if !tv:
		return
	if tv == _center_tv && !force:
		_center_tv_desired_anim = anim_name
		if _center_tv_alert_active || _center_tv_resume_timer > 0.0:
			return
	if anim_name == "":
		tv.set_screen_enabled(false)
	else:
		tv.set_screen_enabled(true)
		tv.play_animation(anim_name)

func set_all_tvs(anim_name: String):
	for tv in _tv_nodes:
		_apply_tv_anim(tv, anim_name)

func set_tv(tv_name: String, anim_name: String):
	if _tvs_by_name.has(tv_name):
		_apply_tv_anim(_tvs_by_name[tv_name], anim_name)

func set_tv_idx(idx: int, anim_name: String):
	if idx >= 0 && idx < _tv_nodes.size():
		_apply_tv_anim(_tv_nodes[idx], anim_name)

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

func _find_gas_jets(node: Node) -> Array:
	var result = []
	if node != _level && node.has_method("trigger_burst"):
		result.append(node)
	for child in node.get_children():
		result += _find_gas_jets(child)
	return result

func _load_json_tv_events(json_name: String, difficulty: String):
	var chart_path = "res://assets/data/qt/" + json_name + "/" + json_name + difficulty + ".json"
	if json_name == "termination" && is_classic_mode():
		chart_path = "res://assets/data/qt/termination/termination-hard.json"
	
	var paths = [
		"res://assets/data/qt/" + json_name + "/events.json",
		chart_path
	]
	var tv_func = funcref(self, "_on_street_tv_state")
	var prepare_func = funcref(self, "_on_saw_prepare")
	var alert_func = funcref(self, "_on_saw_alert")
	var gas_func = funcref(self, "_on_gas_effect")
	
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
				if ev_name == "streetTV state":
					_level.onetime_events.append([
						time_sec,
						-1,
						tv_func,
						[int(str(ev[1]))]
					])
				elif ev_name == "KB_AttackPrepare":
					var p1_prep = str(ev[1]).strip_edges() if (ev.size() > 1 && ev[1] != null) else ""
					var also_alert = !(p1_prep.to_lower() in ["0", "false", "no"])
					var prep_level = _parse_alert_level(p1_prep)
					_level.onetime_events.append([
						time_sec,
						-1,
						prepare_func,
						[prep_level, also_alert]
					])
				elif ev_name in ["KB_Alert", "KB_AlertDouble", "Alert"]:
					var p1 = str(ev[1]).strip_edges() if (ev.size() > 1 && ev[1] != null) else ""
					var p2 = str(ev[2]).strip_edges() if (ev.size() > 2 && ev[2] != null) else ""
					var level = 2 if ev_name == "KB_AlertDouble" else _parse_alert_level(p1)
					var is_instakill = _is_truthy_param(p2)
					_level.onetime_events.append([
						time_sec,
						-1,
						alert_func,
						[level, is_instakill]
					])
				elif ev_name == "Gas Effect":
					var gas_anim = str(ev[1]).strip_edges().to_lower() if (ev.size() > 1 && ev[1] != null) else "burst"
					_level.onetime_events.append([
						time_sec,
						-1,
						gas_func,
						[gas_anim]
					])

func _parse_alert_level(raw: String) -> int:
	var low = raw.to_lower()
	match low:
		"", "null", "0", "1", "single":
			return 1
		"2", "double":
			return 2
		"3", "triple":
			return 3
		"4", "quad", "quadruple":
			return 4
		_:
			return int(clamp(int(raw), 1, 4))

func _is_truthy_param(raw: String) -> bool:
	var low = raw.to_lower()
	return low != "" && low != "null" && low != "0" && low != "false" && low != "no"

func _on_gas_effect(variant: String = "burst"):
	if !_is_opt("qt_gameplay", "modcharts", true):
		return
	var mode = variant.strip_edges().to_lower()
	if !(mode in ["burst", "burstalt", "burstfast", "burstfaster"]):
		return
	for jet in _gas_jets:
		if jet && jet.has_method("trigger_burst"):
			jet.trigger_burst(mode)

func _on_saw_prepare(level: int = 1, also_alert: bool = false):
	if !is_sawblade_enabled():
		return
	# TODO: mostrar pre-salida de la sierra cuando se implementen las sierras
	if also_alert:
		_on_saw_alert(level, false)

func _on_saw_alert(level: int, is_instakill: bool = false):
	if !is_sawblade_enabled():
		return
	var idx = int(clamp(level - 1, 0, SAW_ALERT_ANIMS.size() - 1))
	if _alert_sound_manager:
		_alert_sound_manager.play_alert(level, is_instakill)
	if _center_tv:
		_center_tv_alert_active = true
		_center_tv_resume_timer = 0.0
		_center_tv.set_screen_enabled(true)
		_center_tv.play_animation(SAW_ALERT_ANIMS[idx], 24.0, false)

func _on_center_tv_anim_finished(anim_name: String):
	if anim_name.begins_with("tv_saws_alerts/") && _center_tv:
		_center_tv_alert_active = false
		_center_tv_resume_timer = CENTER_TV_RESUME_DELAY
		_center_tv.stop()
		_center_tv.set_screen_enabled(false)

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
