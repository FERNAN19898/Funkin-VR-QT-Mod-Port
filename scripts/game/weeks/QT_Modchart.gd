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
var _spotlights: Array = []
var _spotlights_by_name: Dictionary = {}
var _left_spotlights: Array = []
var _right_spotlights: Array = []
var _alarms: Array = []
var _alarms_by_name: Dictionary = {}
var _left_alarms: Array = []
var _right_alarms: Array = []

var _center_tv_alert_active: bool = false
var _center_tv_resume_timer: float = 0.0
var _center_tv_desired_anim: String = "tv_static"

var _intro_alarm_timer: float = 0.0
var _intro_alarm_dir: int = 1
var _last_intro_event_time: float = -1.0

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
	
	_spotlights = []
	_spotlights_by_name.clear()
	_left_spotlights.clear()
	_right_spotlights.clear()
	if _stage && _stage.has_node("Spotlights"):
		for child in _stage.get_node("Spotlights").get_children():
			if child.has_method("set_light"):
				_spotlights.append(child)
	else:
		_spotlights = _find_spotlights(level)
	for sp in _spotlights:
		_spotlights_by_name[sp.name.to_lower()] = sp
		if sp.name.to_lower().begins_with("left") || sp.translation.x < 0.0:
			_left_spotlights.append(sp)
		else:
			_right_spotlights.append(sp)
	
	_alarms = []
	_alarms_by_name.clear()
	_left_alarms.clear()
	_right_alarms.clear()
	if _stage && _stage.has_node("Alarms"):
		for child in _stage.get_node("Alarms").get_children():
			if child.has_method("set_rotating"):
				_alarms.append(child)
	else:
		_alarms = _find_alarms(level)
	for al in _alarms:
		_alarms_by_name[al.name.to_lower()] = al
		if "left" in al.name.to_lower() || al.translation.x < 0.0:
			_left_alarms.append(al)
		else:
			_right_alarms.append(al)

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
	
	if _intro_alarm_timer > 0.0:
		_intro_alarm_timer -= delta
		if _intro_alarm_timer <= 0.0:
			_intro_alarm_timer = 0.0
			turn_off_alarms("all")
			reset_spotlights("all", 0.6)
	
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
	_intro_alarm_timer = 0.0
	_intro_alarm_dir = 1
	_last_intro_event_time = -1.0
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
	for sp in _spotlights:
		if sp && sp.has_method("reset_state"):
			sp.reset_state()
	for al in _alarms:
		if al && al.has_method("reset_state"):
			al.reset_state()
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

func _resolve_spotlights(target) -> Array:
	if target is Array:
		var multi = []
		for item in target:
			multi += _resolve_spotlights(item)
		return multi
	if target is int:
		return [_spotlights[target]] if (target >= 0 && target < _spotlights.size()) else []
	
	var key = str(target).strip_edges().to_lower()
	if "," in key:
		var parts = key.split(",", false)
		var out = []
		for p in parts:
			out += _resolve_spotlights(p)
		return out
	
	match key:
		"", "all":
			return _spotlights
		"left", "l":
			return _left_spotlights
		"right", "r":
			return _right_spotlights
		"odd":
			var odds = []
			for i in range(_spotlights.size()):
				if i % 2 == 1:
					odds.append(_spotlights[i])
			return odds
		"even":
			var evens = []
			for i in range(_spotlights.size()):
				if i % 2 == 0:
					evens.append(_spotlights[i])
			return evens
		_:
			if _spotlights_by_name.has(key):
				return [_spotlights_by_name[key]]
			if key.is_valid_integer():
				var idx = int(key)
				if idx >= 0 && idx < _spotlights.size():
					return [_spotlights[idx]]
	return []

func set_spotlight(target, color, energy: float = -1.0, duration: float = 0.0):
	for sp in _resolve_spotlights(target):
		if sp && sp.has_method("set_light"):
			sp.set_light(color, energy, duration)

func set_all_spotlights(color, energy: float = -1.0, duration: float = 0.0):
	set_spotlight("all", color, energy, duration)

func flash_spotlight(target = "all", color = null, fade_duration: float = 0.35):
	if !is_flashing_enabled():
		return
	for sp in _resolve_spotlights(target):
		if sp && sp.has_method("flash"):
			sp.flash(color, 2.2, fade_duration)

func pulse_spotlight(target = "all", color = null, duration: float = 0.3):
	if !is_flashing_enabled():
		return
	for sp in _resolve_spotlights(target):
		if sp && sp.has_method("pulse"):
			sp.pulse(color, duration)

func breathe_spotlight(target = "all", color = null, peak_energy: float = 2.8, end_energy: float = 0.35, rise_duration: float = 0.55, fall_duration: float = 1.45):
	for sp in _resolve_spotlights(target):
		if sp && sp.has_method("breathe_light"):
			sp.breathe_light(color, peak_energy, end_energy, rise_duration, fall_duration)

func reset_spotlights(target = "all", duration: float = 0.0):
	for sp in _resolve_spotlights(target):
		if sp && sp.has_method("reset_state"):
			sp.reset_state(duration)

func aim_spotlight(target, yaw_deg: float, pitch_deg: float, duration: float = 0.0):
	for sp in _resolve_spotlights(target):
		if sp && sp.has_method("set_head_aim"):
			sp.set_head_aim(yaw_deg, pitch_deg, duration)

func _resolve_alarms(target) -> Array:
	if target is Array:
		var multi = []
		for item in target:
			multi += _resolve_alarms(item)
		return multi
	if target is int:
		return [_alarms[target]] if (target >= 0 && target < _alarms.size()) else []
	
	var key = str(target).strip_edges().to_lower()
	if "," in key:
		var parts = key.split(",", false)
		var out = []
		for p in parts:
			out += _resolve_alarms(p)
		return out
	
	match key:
		"", "all":
			return _alarms
		"left", "l":
			return _left_alarms
		"right", "r":
			return _right_alarms
		_:
			if _alarms_by_name.has(key):
				return [_alarms_by_name[key]]
			if key.is_valid_integer():
				var idx = int(key)
				if idx >= 0 && idx < _alarms.size():
					return [_alarms[idx]]
	return []

func set_alarm_rotating(target = "all", direction = 1, speed_deg: float = 360.0, energy: float = -1.0, color = null):
	for al in _resolve_alarms(target):
		if al && al.has_method("set_rotating"):
			al.set_rotating(direction, speed_deg, energy, color)

func set_alarm_led(target = "all", intensity: float = 3.0, color = null, duration: float = 0.0):
	for al in _resolve_alarms(target):
		if al && al.has_method("set_led"):
			al.set_led(intensity, color, duration)

func flash_alarm_led(target = "all", peak_intensity: float = 6.0, color = null, fade_duration: float = 0.35):
	if !is_flashing_enabled():
		return
	for al in _resolve_alarms(target):
		if al && al.has_method("flash_led"):
			al.flash_led(peak_intensity, color, fade_duration)

func breathe_alarm_led(target = "all", peak_intensity: float = 3.0, color = null, rise_duration: float = 0.44, fall_duration: float = 0.66):
	for al in _resolve_alarms(target):
		if al && al.has_method("breathe_led"):
			al.breathe_led(peak_intensity, color, rise_duration, fall_duration)

func turn_off_alarms(target = "all", duration: float = 0.0):
	for al in _resolve_alarms(target):
		if al && al.has_method("turn_off"):
			al.turn_off(duration)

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

func _find_spotlights(node: Node) -> Array:
	var result = []
	if node != _level && node.has_method("set_light"):
		result.append(node)
	for child in node.get_children():
		result += _find_spotlights(child)
	return result

func _find_alarms(node: Node) -> Array:
	var result = []
	if node != _level && node.has_method("set_rotating"):
		result.append(node)
	for child in node.get_children():
		result += _find_alarms(child)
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
	var spotlight_func = funcref(self, "_on_spotlight_event")
	var spotlight_flash_func = funcref(self, "_on_spotlight_flash_event")
	var spotlight_aim_func = funcref(self, "_on_spotlight_aim_event")
	var alarm_rotate_func = funcref(self, "_on_alarm_rotate_event")
	var alarm_led_func = funcref(self, "_on_alarm_led_event")
	var alarm_func = funcref(self, "_on_alarm_event")
	var alarm_gradient_func = funcref(self, "_on_alarm_gradient_event")
	var term_intro_func = funcref(self, "_on_termination_intro_event")
	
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
				elif ev_name in ["Spotlight", "Stage Light", "Spotlights"]:
					var sp_target = str(ev[1]).strip_edges() if (ev.size() > 1 && ev[1] != null) else "all"
					var sp_val2 = str(ev[2]).strip_edges() if (ev.size() > 2 && ev[2] != null) else "white"
					_level.onetime_events.append([
						time_sec,
						-1,
						spotlight_func,
						[sp_target, sp_val2]
					])
				elif ev_name == "Spotlight Flash":
					var sf_target = str(ev[1]).strip_edges() if (ev.size() > 1 && ev[1] != null) else "all"
					var sf_val2 = str(ev[2]).strip_edges() if (ev.size() > 2 && ev[2] != null) else ""
					_level.onetime_events.append([
						time_sec,
						-1,
						spotlight_flash_func,
						[sf_target, sf_val2]
					])
				elif ev_name == "Spotlight Aim":
					var sa_target = str(ev[1]).strip_edges() if (ev.size() > 1 && ev[1] != null) else "all"
					var sa_val2 = str(ev[2]).strip_edges() if (ev.size() > 2 && ev[2] != null) else "0,0"
					_level.onetime_events.append([
						time_sec,
						-1,
						spotlight_aim_func,
						[sa_target, sa_val2]
					])
				elif ev_name in ["Alarm Rotate", "Alarm Rotating"]:
					var ar_target = str(ev[1]).strip_edges() if (ev.size() > 1 && ev[1] != null) else "all"
					var ar_val2 = str(ev[2]).strip_edges() if (ev.size() > 2 && ev[2] != null) else "1,360"
					_level.onetime_events.append([
						time_sec,
						-1,
						alarm_rotate_func,
						[ar_target, ar_val2]
					])
				elif ev_name in ["Alarm LED", "Alarm Led"]:
					var al_target = str(ev[1]).strip_edges() if (ev.size() > 1 && ev[1] != null) else "all"
					var al_val2 = str(ev[2]).strip_edges() if (ev.size() > 2 && ev[2] != null) else "3"
					_level.onetime_events.append([
						time_sec,
						-1,
						alarm_led_func,
						[al_target, al_val2]
					])
				elif ev_name == "Alarm":
					var a_target = str(ev[1]).strip_edges() if (ev.size() > 1 && ev[1] != null) else "all"
					var a_val2 = str(ev[2]).strip_edges() if (ev.size() > 2 && ev[2] != null) else "off"
					_level.onetime_events.append([
						time_sec,
						-1,
						alarm_func,
						[a_target, a_val2]
					])
				elif ev_name == "Alarm Gradient":
					var ag_side = str(ev[1]).strip_edges().to_lower() if (ev.size() > 1 && ev[1] != null) else "all"
					var ag_raw = str(ev[2]).strip_edges() if (ev.size() > 2 && ev[2] != null) else "0.35"
					var ag_strength = float(ag_raw) if ag_raw.is_valid_float() else 0.35
					_level.onetime_events.append([
						time_sec,
						-1,
						alarm_gradient_func,
						[ag_side, ag_strength]
					])
				elif ev_name == "TerminationIntro":
					_level.onetime_events.append([
						time_sec,
						-1,
						term_intro_func,
						[time_sec]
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

func _on_spotlight_event(target_raw: String = "all", params_raw: String = "white"):
	var parts = params_raw.split(",", false)
	var color_str = parts[0].strip_edges() if parts.size() > 0 else "white"
	var energy = float(parts[1]) if (parts.size() > 1 && parts[1].strip_edges().is_valid_float()) else -1.0
	var duration = float(parts[2]) if (parts.size() > 2 && parts[2].strip_edges().is_valid_float()) else 0.0
	# Si solo pasan 2 valores y el primero es "off", el segundo es duración
	if color_str.to_lower() in ["off", "black", "none"] && parts.size() == 2 && parts[1].strip_edges().is_valid_float():
		duration = float(parts[1])
		energy = 0.0
	set_spotlight(target_raw, color_str, energy, duration)

func _on_spotlight_flash_event(target_raw: String = "all", params_raw: String = ""):
	var parts = params_raw.split(",", false)
	var col = parts[0].strip_edges() if (parts.size() > 0 && parts[0].strip_edges() != "") else null
	var duration = float(parts[1]) if (parts.size() > 1 && parts[1].strip_edges().is_valid_float()) else 0.35
	flash_spotlight(target_raw, col, duration)

func _on_spotlight_aim_event(target_raw: String = "all", params_raw: String = "0,0"):
	var parts = params_raw.split(",", false)
	var yaw = float(parts[0]) if (parts.size() > 0 && parts[0].strip_edges().is_valid_float()) else 0.0
	var pitch = float(parts[1]) if (parts.size() > 1 && parts[1].strip_edges().is_valid_float()) else 0.0
	var duration = float(parts[2]) if (parts.size() > 2 && parts[2].strip_edges().is_valid_float()) else 0.25
	aim_spotlight(target_raw, yaw, pitch, duration)

func _on_alarm_rotate_event(target_raw: String = "all", params_raw: String = "1,360"):
	var low = params_raw.strip_edges().to_lower()
	if low in ["off", "stop", "none", "0"]:
		turn_off_alarms(target_raw)
		return
	var parts = params_raw.split(",", false)
	var dir = parts[0].strip_edges() if parts.size() > 0 else "1"
	var speed = float(parts[1]) if (parts.size() > 1 && parts[1].strip_edges().is_valid_float()) else 360.0
	var energy = float(parts[2]) if (parts.size() > 2 && parts[2].strip_edges().is_valid_float()) else -1.0
	var col = parts[3].strip_edges() if parts.size() > 3 else null
	set_alarm_rotating(target_raw, dir, speed, energy, col)

func _on_alarm_led_event(target_raw: String = "all", params_raw: String = "3"):
	var low = params_raw.strip_edges().to_lower()
	if low in ["off", "stop", "none"]:
		turn_off_alarms(target_raw)
		return
	var parts = params_raw.split(",", false)
	var intensity = float(parts[0]) if (parts.size() > 0 && parts[0].strip_edges().is_valid_float()) else 3.0
	var col = parts[1].strip_edges() if parts.size() > 1 else null
	var duration = float(parts[2]) if (parts.size() > 2 && parts[2].strip_edges().is_valid_float()) else 0.0
	set_alarm_led(target_raw, intensity, col, duration)

func _on_alarm_event(target_raw: String = "all", params_raw: String = "off"):
	var parts = params_raw.split(",", false)
	var mode_str = parts[0].strip_edges().to_lower() if parts.size() > 0 else "off"
	var rest = PoolStringArray()
	for i in range(1, parts.size()):
		rest.append(parts[i])
	var joined = rest.join(",")
	if mode_str in ["rotate", "rotating", "spin"]:
		_on_alarm_rotate_event(target_raw, joined if joined != "" else "1,360")
	elif mode_str == "led":
		_on_alarm_led_event(target_raw, joined if joined != "" else "3")
	elif mode_str == "flash":
		var peak = float(parts[1]) if (parts.size() > 1 && parts[1].strip_edges().is_valid_float()) else 6.0
		var col = parts[2].strip_edges() if parts.size() > 2 else null
		var fade = float(parts[3]) if (parts.size() > 3 && parts[3].strip_edges().is_valid_float()) else 0.35
		flash_alarm_led(target_raw, peak, col, fade)
	else:
		turn_off_alarms(target_raw)

func _on_alarm_gradient_event(side_raw: String = "all", strength: float = 0.35):
	if !_is_opt("qt_gameplay", "modcharts", true):
		return
	_intro_alarm_timer = 0.0
	var target = side_raw.strip_edges().to_lower()
	if target in ["both", ""]:
		target = "all"
	if strength <= 0.005:
		turn_off_alarms(target, 0.35)
		return
	var peak_energy = clamp(strength * 8.0, 0.35, 6.0)
	var beat_sec = Conductor.get_seconds_per_beat() if Conductor else 0.32
	var rise_dur = clamp(beat_sec * 1.4, 0.25, 0.65)
	var fall_dur = clamp(beat_sec * 2.1, 0.4, 1.0)
	breathe_alarm_led(target, peak_energy, "red", rise_dur, fall_dur)

func _on_termination_intro_event(event_time: float = 0.0):
	if !_is_opt("qt_gameplay", "modcharts", true):
		return
	var is_new_step = (_last_intro_event_time < 0.0) || (abs(event_time - _last_intro_event_time) > 0.05)
	if !is_new_step:
		return
	_intro_alarm_dir = -_intro_alarm_dir if _last_intro_event_time >= 0.0 else 1
	_last_intro_event_time = event_time
	var beat_sec = Conductor.get_seconds_per_beat() if Conductor else 0.27
	var step_dur = max(beat_sec * 8.0, 1.5)
	_intro_alarm_timer = step_dur
	set_alarm_rotating("left", _intro_alarm_dir, 420.0, 16.0, "red")
	set_alarm_rotating("right", -_intro_alarm_dir, 420.0, 16.0, "red")
	breathe_spotlight("all", "red", 2.8, 0.35, step_dur * 0.28, step_dur * 0.65)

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
