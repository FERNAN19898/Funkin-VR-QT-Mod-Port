extends Menu3D

onready var option_pages = [
	$Options_VP/Options_GUI/Page1,
	$Options_VP/Options_GUI/Page2,
	$Options_VP/Options_GUI/Page3
]

var button_ranges = [
	[3, 8],
	[9, 13],
	[14, 33]
]

onready var back_btn_area = $Back/Area
onready var subtitle = $Options_VP/Options_GUI/Subtitle

onready var master_vol_text = $Options_VP/Options_GUI/Page1/Master_Vol
onready var music_vol_text = $Options_VP/Options_GUI/Page1/Music_Vol
onready var sfx_vol_text = $Options_VP/Options_GUI/Page1/SFX_Vol

onready var cur_height_text = $Options_VP/Options_GUI/Page2/Cur_Height
onready var height_ring = $Height_Ring
onready var height_warning = $Options_VP/Options_GUI/Warning_Icon

onready var x_pos_text = $Options_VP/Options_GUI/Page3/X_Pos
onready var y_pos_text = $Options_VP/Options_GUI/Page3/Y_Pos
onready var z_pos_text = $Options_VP/Options_GUI/Page3/Z_Pos
onready var angle_text = $Options_VP/Options_GUI/Page3/Angle
onready var scale_text = $Options_VP/Options_GUI/Page3/Scale
onready var test_step_zone = $Test_Step_Zone

onready var version_text = $Options_VP/Options_GUI/Version

var cur_page = 0

const QT_OPTION_PAGES = [
	{
		"title": "QT Mod - Gameplay",
		"options": [
			{"section": "qt_gameplay", "key": "classic_mode", "label": "Classic Mode"},
			{"section": "qt_gameplay", "key": "sawblade_mechanic", "label": "Sawblade Mechanic"},
			{"section": "qt_gameplay", "key": "modcharts", "label": "Modcharts"},
			{"section": "qt_gameplay", "key": "botplay", "label": "Botplay (Spectator)"}
		]
	},
	{
		"title": "QT Mod - Graphics",
		"options": [
			{"section": "qt_graphics", "key": "flashing_lights", "label": "Flashing Lights"},
			{"section": "qt_graphics", "key": "stage_shake", "label": "Stage Shake"},
			{"section": "qt_graphics", "key": "camera_effects", "label": "Camera Effects"}
		]
	},
	{
		"title": "QT Mod - Misc",
		"options": [
			{"section": "qt_misc", "key": "classic_voices", "label": "Classic Voices"},
			{"section": "qt_misc", "key": "alert_sound_version", "label": "Alert Sound", "choices": ["1.0", "2.1", "2.2"], "choice_labels": ["v1.0 Old", "v2.1 Old", "v2.2"]},
			{"section": "qt_gameplay", "key": "joystick_strum", "label": "Joystick Move & Strum"}
		]
	}
]

const HAZARD_SOUND_MANAGER_SCRIPT = preload("res://scripts/game/weeks/Hazard_Sound_Manager.gd")

var _qt_toggle_buttons: Dictionary = {} # button_name -> { section, key, value_label, choices, choice_labels }
var _qt_page_titles: Array = []
var _alert_preview_player: AudioStreamPlayer = null

func _ready():
	menu_items = {
		$Prev_Page/Area: null,
		$Next_Page/Area: null,
		$Back/Area: null,
		
		$Page1_Buttons/Master_Down/Area: null,
		$Page1_Buttons/Master_Up/Area: null,
		$Page1_Buttons/Music_Down/Area: null,
		$Page1_Buttons/Music_Up/Area: null,
		$Page1_Buttons/SFX_Down/Area: null,
		$Page1_Buttons/SFX_Up/Area: null,
		
		$Page2_Buttons/Height_Down_Thousandth/Area: null,
		$Page2_Buttons/Height_Down_Hundredth/Area: null,
		$Page2_Buttons/Height_Up_Hundredth/Area: null,
		$Page2_Buttons/Height_Up_Thousandth/Area: null,
		$Page2_Buttons/Reset_Height/Area: null,
		
		$Page3_Buttons/XPos_Down_H/Area: null,
		$Page3_Buttons/XPos_Down_T/Area: null,
		$Page3_Buttons/XPos_Up_T/Area: null,
		$Page3_Buttons/XPos_Up_H/Area: null,
		$Page3_Buttons/YPos_Down_H/Area: null,
		$Page3_Buttons/YPos_Down_T/Area: null,
		$Page3_Buttons/YPos_Up_T/Area: null,
		$Page3_Buttons/YPos_Up_H/Area: null,
		$Page3_Buttons/ZPos_Down_H/Area: null,
		$Page3_Buttons/ZPos_Down_T/Area: null,
		$Page3_Buttons/ZPos_Up_T/Area: null,
		$Page3_Buttons/ZPos_Up_H/Area: null,
		$Page3_Buttons/Angle_Down_H/Area: null,
		$Page3_Buttons/Angle_Down_W/Area: null,
		$Page3_Buttons/Angle_Up_W/Area: null,
		$Page3_Buttons/Angle_Up_H/Area: null,
		$Page3_Buttons/Scale_Down_H/Area: null,
		$Page3_Buttons/Scale_Down_T/Area: null,
		$Page3_Buttons/Scale_Up_T/Area: null,
		$Page3_Buttons/Scale_Up_H/Area: null
	}
	
	_build_qt_option_pages()
	
	HAZARD_SOUND_MANAGER_SCRIPT._ensure_alerts_bus()
	_alert_preview_player = AudioStreamPlayer.new()
	_alert_preview_player.bus = "Alerts"
	add_child(_alert_preview_player)
	
	change_page(0)
	
	change_volume("master", 0, false)
	change_volume("music", 0, false)
	change_volume("sfx", 0, false)
	
	change_height(0, false)
	
	change_step_zone(Vector3(), 0, 0, false)
	
	version_text.text = "Version " + ProjectSettings.get_setting("application/config/version")
	
	Player.play_transition(Player.Transition.FADE_IN)

func do_menu_item_action():
	.do_menu_item_action()
	
	match cur_menu_item.name:
		"Back":
			Settings.save_settings()
			return_to_main_menu()
		"Prev_Page":
			change_page(-1)
		"Next_Page":
			change_page(1)
		
		"Master_Down":
			change_volume("master", -10)
		"Master_Up":
			change_volume("master", 10)
		"Music_Down":
			change_volume("music", -10)
		"Music_Up":
			change_volume("music", 10)
		"SFX_Down":
			change_volume("sfx", -10)
		"SFX_Up":
			change_volume("sfx", 10)
		
		"Height_Down_Thousandth":
			change_height(-0.001)
		"Height_Down_Hundredth":
			change_height(-0.01)
		"Height_Up_Hundredth":
			change_height(0.01)
		"Height_Up_Thousandth":
			change_height(0.001)
		"Reset_Height":
			change_height(null)
		
		"XPos_Down_H":
			change_step_zone(Vector3(-0.01, 0, 0))
		"XPos_Down_T":
			change_step_zone(Vector3(-0.1, 0, 0))
		"XPos_Up_T":
			change_step_zone(Vector3(0.1, 0, 0))
		"XPos_Up_H":
			change_step_zone(Vector3(0.01, 0, 0))
		"YPos_Down_H":
			change_step_zone(Vector3(0, -0.01, 0))
		"YPos_Down_T":
			change_step_zone(Vector3(0, -0.1, 0))
		"YPos_Up_T":
			change_step_zone(Vector3(0, 0.1, 0))
		"YPos_Up_H":
			change_step_zone(Vector3(0, 0.01, 0))
		"ZPos_Down_H":
			change_step_zone(Vector3(0, 0, -0.01))
		"ZPos_Down_T":
			change_step_zone(Vector3(0, 0, -0.1))
		"ZPos_Up_T":
			change_step_zone(Vector3(0, 0, 0.1))
		"ZPos_Up_H":
			change_step_zone(Vector3(0, 0, 0.01))
		"Angle_Down_H":
			change_step_zone(Vector3(), -0.5)
		"Angle_Down_W":
			change_step_zone(Vector3(), -1)
		"Angle_Up_W":
			change_step_zone(Vector3(), 1)
		"Angle_Up_H":
			change_step_zone(Vector3(), 0.5)
		"Scale_Down_H":
			change_step_zone(Vector3(), 0, -0.01)
		"Scale_Down_T":
			change_step_zone(Vector3(), 0, -0.1)
		"Scale_Up_T":
			change_step_zone(Vector3(), 0, 0.1)
		"Scale_Up_H":
			change_step_zone(Vector3(), 0, 0.01)
		_:
			if _qt_toggle_buttons.has(cur_menu_item.name):
				_toggle_qt_option(cur_menu_item.name)

func _build_qt_option_pages():
	var gui_root = $Options_VP/Options_GUI
	var row_font = preload("res://assets/fonts/comic_helvetic/CH_Light_48.tres")
	var btn_shape = BoxShape.new()
	btn_shape.extents = Vector3(0.85, 0.09, 0.02)
	
	for p_idx in range(QT_OPTION_PAGES.size()):
		var page_def = QT_OPTION_PAGES[p_idx]
		_qt_page_titles.append(page_def["title"])
		
		var page_2d = Control.new()
		page_2d.name = "Page" + str(4 + p_idx)
		page_2d.visible = false
		gui_root.add_child(page_2d)
		option_pages.append(page_2d)
		
		var buttons_3d = Spatial.new()
		buttons_3d.name = "Page" + str(4 + p_idx) + "_Buttons"
		buttons_3d.translation = Vector3(0, 1.125, -2.0)
		add_child(buttons_3d)
		
		var start_btn_idx = menu_items.size()
		var opts = page_def["options"]
		for r_idx in range(opts.size()):
			var opt = opts[r_idx]
			var y_2d = 210.0 + r_idx * 95.0
			
			var name_lbl = Label.new()
			name_lbl.rect_position = Vector2(240.0, y_2d)
			name_lbl.rect_size = Vector2(560.0, 70.0)
			name_lbl.add_font_override("font", row_font)
			name_lbl.add_color_override("font_color", Color.white)
			name_lbl.add_color_override("font_color_shadow", Color.black)
			name_lbl.add_constant_override("shadow_offset_x", 2)
			name_lbl.add_constant_override("shadow_offset_y", 2)
			name_lbl.valign = Label.VALIGN_CENTER
			name_lbl.text = opt["label"]
			page_2d.add_child(name_lbl)
			
			var val_lbl = Label.new()
			val_lbl.rect_position = Vector2(820.0, y_2d)
			val_lbl.rect_size = Vector2(220.0, 70.0)
			val_lbl.add_font_override("font", row_font)
			val_lbl.add_color_override("font_color_shadow", Color.black)
			val_lbl.add_constant_override("shadow_offset_x", 2)
			val_lbl.add_constant_override("shadow_offset_y", 2)
			val_lbl.align = Label.ALIGN_RIGHT
			val_lbl.valign = Label.VALIGN_CENTER
			page_2d.add_child(val_lbl)
			
			var btn_name = "QT_Opt_" + opt["section"] + "_" + opt["key"]
			var btn_spatial = Spatial.new()
			btn_spatial.name = btn_name
			btn_spatial.translation = Vector3(0.0, (360.0 - (y_2d + 35.0)) * 0.0025, 0.0)
			buttons_3d.add_child(btn_spatial)
			
			var area = Area.new()
			area.name = "Area"
			var col = CollisionShape.new()
			col.name = "CollisionShape"
			col.shape = btn_shape
			area.add_child(col)
			btn_spatial.add_child(area)
			
			var anim_player = AnimationPlayer.new()
			anim_player.name = "AnimationPlayer"
			anim_player.add_animation("Hover", _make_label_color_anim(btn_spatial, name_lbl, Color(0, 0.93, 1, 1)))
			anim_player.add_animation("Normal", _make_label_color_anim(btn_spatial, name_lbl, Color.white))
			anim_player.add_animation("Selected", _make_label_color_anim(btn_spatial, name_lbl, Color(0.98, 0.81, 0.32, 1)))
			btn_spatial.add_child(anim_player)
			
			menu_items[area] = null
			_qt_toggle_buttons[btn_name] = {
				"section": opt["section"],
				"key": opt["key"],
				"value_label": val_lbl,
				"choices": opt.get("choices", null),
				"choice_labels": opt.get("choice_labels", null)
			}
			_refresh_qt_option_label(btn_name)
		
		var end_btn_idx = menu_items.size() - 1
		button_ranges.append([start_btn_idx, end_btn_idx])

func _make_label_color_anim(from_node: Node, lbl: Label, col: Color) -> Animation:
	var anim = Animation.new()
	anim.length = 0.1
	var track = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track, String(from_node.get_path_to(lbl)) + ":modulate")
	anim.track_insert_key(track, 0.0, col)
	return anim

func _toggle_qt_option(btn_name: String):
	var info = _qt_toggle_buttons[btn_name]
	if info["choices"] is Array:
		var choices: Array = info["choices"]
		var cur_val = str(Settings.get_setting(info["section"], info["key"]))
		var idx = choices.find(cur_val)
		var next_val = choices[(idx + 1) % choices.size()]
		Settings.set_setting(info["section"], info["key"], next_val)
		_refresh_qt_option_label(btn_name)
		if info["key"] == "alert_sound_version" && _alert_preview_player:
			var preview = HAZARD_SOUND_MANAGER_SCRIPT.resolve_stream(str(next_val), 1, false)
			if preview:
				_alert_preview_player.stop()
				_alert_preview_player.stream = preview
				_alert_preview_player.play()
		return
	
	var cur_val = bool(Settings.get_setting(info["section"], info["key"]))
	Settings.set_setting(info["section"], info["key"], !cur_val)
	_refresh_qt_option_label(btn_name)

func _refresh_qt_option_label(btn_name: String):
	var info = _qt_toggle_buttons[btn_name]
	var val_lbl: Label = info["value_label"]
	if info["choices"] is Array:
		var choices: Array = info["choices"]
		var labels: Array = info["choice_labels"] if info["choice_labels"] is Array else choices
		var cur_val = str(Settings.get_setting(info["section"], info["key"]))
		var idx = choices.find(cur_val)
		if idx == -1:
			idx = choices.size() - 1
		val_lbl.text = str(labels[idx])
		val_lbl.add_color_override("font_color", Color(0.25, 0.9, 1.0, 1.0))
		return
	
	var cur_val = bool(Settings.get_setting(info["section"], info["key"]))
	val_lbl.text = "ON" if cur_val else "OFF"
	val_lbl.add_color_override("font_color", Color(0.25, 1.0, 0.4, 1.0) if cur_val else Color(1.0, 0.3, 0.3, 1.0))

func change_page(increment):
	cur_page = wrapi(cur_page + increment, 0, len(option_pages))
	var buttons_to_enable = range(3) if Player.is_correct_height() else range(2)
	buttons_to_enable.append_array(range(button_ranges[cur_page][0], button_ranges[cur_page][1] + 1))
	
	if cur_page == 1:
		subtitle.text = "Player Height"
	elif cur_page == 2:
		subtitle.text = "Step Zone"
	elif cur_page >= 3 && (cur_page - 3) < _qt_page_titles.size():
		subtitle.text = _qt_page_titles[cur_page - 3]
	else:
		subtitle.text = "Volume"
	
	for i in len(option_pages):
		option_pages[i].visible = i == cur_page
	
	var button_list = menu_items.keys()
	
	for i in len(menu_items):
		# This is !(index in buttons_to_enable) since we want disabled to be true when
		# the button is not enabled
		set_item_interactable(button_list[i], !(i in buttons_to_enable))
	
	height_ring.visible = cur_page == 1
	test_step_zone.visible = cur_page == 2

func change_volume(bus, increment, update_settings = true):
	if update_settings:
		Settings.set_setting("audio", bus, clamp(Settings.get_setting("audio", bus) + increment, 0, 100))
		Settings.update_volume(bus)
	
	var cur_vol_text = str(Settings.get_setting("audio", bus))
	
	if bus == "master":
		master_vol_text.text = cur_vol_text
	elif bus == "music":
		music_vol_text.text = cur_vol_text
	else:
		sfx_vol_text.text = cur_vol_text

func change_height(increment, update_settings = true):
	if update_settings:
		if increment == null:
			Player.set_player_height(true)
		else:
			Settings.set_setting("player", "in_game_height", Settings.get_setting("player", "in_game_height") + increment)
			Player.set_player_height(false)
	
	cur_height_text.text = str(Settings.get_setting("player", "in_game_height"))
	height_ring.material.albedo_color = Color.green if Player.is_correct_height() else Color.red
	height_ring.material.albedo_color.a = 0.25
	
	height_warning.visible = !Player.is_correct_height()
	set_item_interactable(back_btn_area, height_warning.visible)

func change_step_zone(pos_increment = Vector3(), angle_increment = 0, scale_increment = 0, update_settings = true):
	if update_settings:
		Settings.set_setting("step_zone", "location", Settings.get_setting("step_zone", "location") + pos_increment)
		Settings.set_setting("step_zone", "angle", clamp(Settings.get_setting("step_zone", "angle") + angle_increment, -15, 0))
		Settings.set_setting("step_zone", "scale", clamp(Settings.get_setting("step_zone", "scale") + scale_increment, 0.1, 1))
	
	test_step_zone.translation = Settings.get_setting("step_zone", "location")
	test_step_zone.rotation_degrees.x = Settings.get_setting("step_zone", "angle")
	
	var new_scale = Settings.get_setting("step_zone", "scale")
	test_step_zone.scale = Vector3(new_scale, new_scale, new_scale)
	
	x_pos_text.text = str(test_step_zone.translation.x)
	y_pos_text.text = str(test_step_zone.translation.y)
	z_pos_text.text = str(test_step_zone.translation.z)
	angle_text.text = str(test_step_zone.rotation_degrees.x)
	scale_text.text = str(test_step_zone.scale.x)
