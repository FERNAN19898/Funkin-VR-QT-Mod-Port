extends Spatial

const HALO_SHADER = preload("res://assets/models/stages/qt_week/elements/tv/tv_halo.shader")
const BEAM_SHADER = preload("res://assets/models/stages/qt_week/elements/spotlight/spotlight_beam.shader")

const COLOR_PRESETS = {
	"red": Color(1.0, 0.12, 0.14, 1.0),
	"hazard": Color(1.0, 0.18, 0.12, 1.0),
	"amber": Color(1.0, 0.58, 0.1, 1.0),
	"orange": Color(1.0, 0.42, 0.08, 1.0),
	"yellow": Color(1.0, 0.88, 0.15, 1.0),
	"blue": Color(0.15, 0.45, 1.0, 1.0),
	"cyan": Color(0.1, 0.9, 1.0, 1.0),
	"green": Color(0.15, 0.95, 0.35, 1.0),
	"pink": Color(1.0, 0.32, 0.65, 1.0),
	"purple": Color(0.62, 0.2, 1.0, 1.0),
	"white": Color(1.0, 0.96, 0.94, 1.0)
}

enum Mode {
	OFF = 0,
	ROTATING = 1,
	LED = 2
}

export(int, "Off", "Rotating", "LED") var mode = Mode.OFF
export(Color) var alarm_color = Color(1.0, 0.12, 0.14, 1.0)
export(int, -1, 1) var rotation_direction = 1
export(float, 0.0, 1440.0) var rotation_speed_deg = 360.0
export(float, 0.0, 24.0) var rotating_light_energy = 5.0
export(float, 0.0, 24.0) var led_light_energy = 3.0
export(float, 1.0, 40.0) var spot_range = 16.0
export(float, 5.0, 85.0) var spot_angle = 42.0
export(float, 1.0, 30.0) var omni_range = 10.0
export(float, 0.0, 16.0) var bulb_emission_energy = 4.0
export(float, 0.0, 16.0) var dome_emission_energy = 1.1
export(float, 0.0, 2.0) var halo_intensity = 0.45
export(float, 0.0, 1.0) var beam_intensity = 0.22
export(float, 0.5, 12.0) var beam_length = 3.5
export(bool) var cast_shadows = false

var _reflector_node: Spatial = null
var _dome_mesh: MeshInstance = null
var _dome_mat: SpatialMaterial = null
var _dome_base_albedo_alpha: float = 0.55
var _bulb_mat: SpatialMaterial = null

var _spot_light: SpotLight = null
var _omni_light: OmniLight = null
var _dome_halo: MeshInstance = null
var _halo_mat: ShaderMaterial = null
var _beam_mesh: MeshInstance = null
var _beam_mat: ShaderMaterial = null
var _tween: Tween = null

var _initial_mode: int = Mode.OFF
var _initial_color: Color = Color(1.0, 0.12, 0.14, 1.0)
var _initial_dir: int = 1
var _initial_speed_deg: float = 360.0
var _initial_rot_energy: float = 5.0
var _initial_led_energy: float = 3.0

var _cur_color: Color = Color(1.0, 0.12, 0.14, 1.0)
var _cur_rot_energy: float = 5.0
var _cur_led_energy: float = 0.0

func _ready():
	_initial_mode = mode
	_initial_color = alarm_color
	_initial_dir = _normalize_direction(rotation_direction)
	_initial_speed_deg = rotation_speed_deg
	_initial_rot_energy = rotating_light_energy
	_initial_led_energy = led_light_energy
	
	_cur_color = alarm_color
	_cur_rot_energy = rotating_light_energy
	_cur_led_energy = led_light_energy if mode == Mode.LED else 0.0
	
	_tween = Tween.new()
	_tween.name = "AlarmTween"
	add_child(_tween)
	
	_setup_alarm_nodes()
	_apply_visuals()

func _process(delta):
	if mode == Mode.ROTATING && _reflector_node && rotation_speed_deg > 0.0:
		var dir = _normalize_direction(rotation_direction)
		_reflector_node.rotation.z += float(dir) * deg2rad(rotation_speed_deg) * delta

func _setup_alarm_nodes():
	var model_root = get_node_or_null("Alarm_Model")
	if !model_root:
		model_root = self
	
	_reflector_node = _find_node_by_name(model_root, "SM_Alarm_Reflector")
	if _reflector_node is MeshInstance:
		var ref_mesh := _reflector_node as MeshInstance
		var surf_count = ref_mesh.mesh.get_surface_count() if ref_mesh.mesh else 0
		for i in range(surf_count):
			var mat = ref_mesh.get_active_material(i)
			if mat is SpatialMaterial && "bulb" in mat.resource_name.to_lower():
				_bulb_mat = mat.duplicate()
				_bulb_mat.emission_enabled = true
				ref_mesh.set_surface_material(i, _bulb_mat)
		if !_bulb_mat && surf_count > 1:
			var fallback_mat = ref_mesh.get_active_material(1)
			if fallback_mat is SpatialMaterial:
				_bulb_mat = fallback_mat.duplicate()
				_bulb_mat.emission_enabled = true
				ref_mesh.set_surface_material(1, _bulb_mat)
	
	var found_dome = _find_node_by_name(model_root, "SM_Alarm_Dome")
	if found_dome is MeshInstance:
		_dome_mesh = found_dome
		var base_dome_mat = _dome_mesh.get_active_material(0)
		if base_dome_mat is SpatialMaterial:
			_dome_mat = base_dome_mat.duplicate()
		else:
			_dome_mat = SpatialMaterial.new()
			_dome_mat.flags_transparent = true
			_dome_mat.albedo_color = Color(1.0, 0.15, 0.15, 0.5)
		_dome_base_albedo_alpha = _dome_mat.albedo_color.a
		_dome_mat.emission_enabled = true
		_dome_mesh.set_surface_material(0, _dome_mat)
	
	# Haz rotativo adjunto al reflector: apunta hacia -Y con 16° de salida hacia +Z
	var beam_parent: Spatial = _reflector_node if _reflector_node else self
	var tilt_rad = deg2rad(16.0)
	
	_spot_light = SpotLight.new()
	_spot_light.name = "Rotating_SpotLight"
	_spot_light.transform = Transform(Basis(Vector3.RIGHT, -PI * 0.5 - tilt_rad), Vector3(0, -0.02, 0.01))
	_spot_light.light_bake_mode = Light.BAKE_DISABLED
	_spot_light.shadow_enabled = cast_shadows
	_spot_light.spot_range = spot_range
	_spot_light.spot_angle = spot_angle
	beam_parent.add_child(_spot_light)
	
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = BEAM_SHADER
	_beam_mat.set_shader_param("cone_height", beam_length)
	var cone = CylinderMesh.new()
	cone.top_radius = 0.03
	cone.bottom_radius = max(0.25, tan(deg2rad(spot_angle * 0.55)) * beam_length)
	cone.height = beam_length
	cone.radial_segments = 16
	cone.rings = 8
	cone.material = _beam_mat
	var dir_y = -cos(tilt_rad)
	var dir_z = sin(tilt_rad)
	_beam_mesh = MeshInstance.new()
	_beam_mesh.name = "Rotating_Beam"
	_beam_mesh.transform = Transform(
		Basis(Vector3.RIGHT, -tilt_rad),
		Vector3(0.0, dir_y * (beam_length * 0.5), dir_z * (beam_length * 0.5))
	)
	_beam_mesh.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	_beam_mesh.generate_lightmap = false
	_beam_mesh.mesh = cone
	beam_parent.add_child(_beam_mesh)
	
	# OmniLight y halo central para modo LED y brillo de domo
	_omni_light = OmniLight.new()
	_omni_light.name = "LED_OmniLight"
	_omni_light.transform = Transform(Basis.IDENTITY, Vector3(0, 0, 0.20))
	_omni_light.light_bake_mode = Light.BAKE_DISABLED
	_omni_light.shadow_enabled = cast_shadows
	_omni_light.omni_range = omni_range
	add_child(_omni_light)
	
	_halo_mat = ShaderMaterial.new()
	_halo_mat.shader = HALO_SHADER
	var halo_quad = QuadMesh.new()
	halo_quad.size = Vector2(0.55, 0.55)
	halo_quad.material = _halo_mat
	_dome_halo = MeshInstance.new()
	_dome_halo.name = "Dome_Halo"
	_dome_halo.transform = Transform(Basis.IDENTITY, Vector3(0, 0, 0.16))
	_dome_halo.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	_dome_halo.generate_lightmap = false
	_dome_halo.mesh = halo_quad
	add_child(_dome_halo)

func _find_node_by_name(node: Node, target_name: String) -> Node:
	if node.name == target_name:
		return node
	for child in node.get_children():
		var found = _find_node_by_name(child, target_name)
		if found:
			return found
	return null

static func _normalize_direction(dir_val) -> int:
	if dir_val is String:
		var low = dir_val.strip_edges().to_lower()
		if low in ["-1", "right", "r", "cw", "clockwise"]:
			return -1
		return 1
	return -1 if int(dir_val) < 0 else 1

static func parse_color(val, fallback: Color = Color(1.0, 0.12, 0.14, 1.0)) -> Color:
	if val is Color:
		return val
	var s = str(val).strip_edges().to_lower()
	if s == "":
		return fallback
	if COLOR_PRESETS.has(s):
		return COLOR_PRESETS[s]
	if s.is_valid_html_color():
		return Color(s)
	return fallback

# ---------- API Pública ----------

func reset_state():
	if _tween:
		_tween.stop_all()
	mode = _initial_mode
	alarm_color = _initial_color
	_cur_color = _initial_color
	rotation_direction = _initial_dir
	rotation_speed_deg = _initial_speed_deg
	_cur_rot_energy = _initial_rot_energy
	_cur_led_energy = _initial_led_energy if _initial_mode == Mode.LED else 0.0
	if _reflector_node:
		_reflector_node.rotation.z = 0.0
	_apply_visuals()

func turn_off(duration: float = 0.0):
	if duration <= 0.0:
		if _tween:
			_tween.stop_all()
		mode = Mode.OFF
		_cur_led_energy = 0.0
		_apply_visuals()
		return
	if mode == Mode.LED && _tween:
		_tween.stop(self, "_set_led_energy_internal")
		_tween.interpolate_method(self, "_set_led_energy_internal", _cur_led_energy, 0.0, duration, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_tween.start()
	else:
		mode = Mode.OFF
		_apply_visuals()

func set_rotating(direction = 1, speed_deg: float = 360.0, energy: float = -1.0, color = null):
	if _tween:
		_tween.stop_all()
	mode = Mode.ROTATING
	rotation_direction = _normalize_direction(direction)
	rotation_speed_deg = max(speed_deg, 0.0)
	if energy >= 0.0:
		rotating_light_energy = energy
		_cur_rot_energy = energy
	else:
		_cur_rot_energy = rotating_light_energy
	if color != null:
		_cur_color = parse_color(color, _cur_color)
		alarm_color = _cur_color
	_apply_visuals()

func set_reflector_angle(angle_deg: float):
	if _reflector_node:
		_reflector_node.rotation.z = deg2rad(angle_deg)

func set_led(intensity: float = 3.0, color = null, duration: float = 0.0):
	var target_e = max(intensity, 0.0)
	if target_e <= 0.01 && duration <= 0.0:
		turn_off(0.0)
		return
	mode = Mode.LED
	led_light_energy = target_e
	if color != null:
		var parsed = parse_color(color, _cur_color)
		alarm_color = parsed
		_cur_color = parsed
	if duration <= 0.0:
		if _tween:
			_tween.stop(self, "_set_led_energy_internal")
		_cur_led_energy = target_e
		_apply_visuals()
	elif _tween:
		_tween.stop(self, "_set_led_energy_internal")
		_tween.interpolate_method(self, "_set_led_energy_internal", _cur_led_energy, target_e, duration, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_tween.start()

func flash_led(peak_intensity: float = 6.0, color = null, fade_duration: float = 0.35):
	mode = Mode.LED
	if color != null:
		var parsed = parse_color(color, _cur_color)
		alarm_color = parsed
		_cur_color = parsed
	if _tween:
		_tween.stop_all()
		_tween.remove_all()
	_cur_led_energy = max(peak_intensity, 0.1)
	_apply_visuals()
	if _tween && fade_duration > 0.0:
		_tween.interpolate_method(self, "_set_led_energy_internal", _cur_led_energy, 0.0, fade_duration, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_tween.start()

func breathe_led(peak_intensity: float = 3.0, color = null, rise_duration: float = 0.44, fall_duration: float = 0.66):
	mode = Mode.LED
	if color != null:
		var parsed = parse_color(color, _cur_color)
		alarm_color = parsed
		_cur_color = parsed
	var target_peak = max(peak_intensity, 0.05)
	if _tween:
		_tween.stop_all()
		_tween.remove_all()
		if rise_duration > 0.0:
			_tween.interpolate_method(self, "_set_led_energy_internal", _cur_led_energy, target_peak, rise_duration, Tween.TRANS_SINE, Tween.EASE_OUT)
		else:
			_cur_led_energy = target_peak
			_apply_visuals()
		if fall_duration > 0.0:
			_tween.interpolate_method(self, "_set_led_energy_internal", target_peak, 0.0, fall_duration, Tween.TRANS_SINE, Tween.EASE_IN_OUT, max(rise_duration, 0.0))
		_tween.start()
	else:
		_cur_led_energy = target_peak
		_apply_visuals()

# ---------- Helpers Internos ----------

func _set_led_energy_internal(val: float):
	_cur_led_energy = max(val, 0.0)
	_apply_visuals()

func _apply_visuals():
	var is_rot = (mode == Mode.ROTATING && _cur_rot_energy > 0.01)
	var is_led = (mode == Mode.LED && _cur_led_energy > 0.01)
	var is_on = is_rot || is_led
	
	var norm_e = 0.0
	if is_rot:
		norm_e = _cur_rot_energy / max(_initial_rot_energy, 0.001)
	elif is_led:
		norm_e = _cur_led_energy / max(_initial_led_energy, 0.001)
	
	if _spot_light:
		_spot_light.visible = is_rot
		_spot_light.light_color = _cur_color
		_spot_light.light_energy = _cur_rot_energy if is_rot else 0.0
	
	if _beam_mesh && _beam_mat:
		_beam_mesh.visible = is_rot && beam_intensity > 0.001
		var b_alpha = clamp(norm_e * beam_intensity, 0.0, 0.65)
		_beam_mat.set_shader_param("beam_color", Color(_cur_color.r, _cur_color.g, _cur_color.b, b_alpha))
	
	if _omni_light:
		_omni_light.visible = is_led
		_omni_light.light_color = _cur_color
		_omni_light.light_energy = _cur_led_energy if is_led else 0.0
	
	if _bulb_mat:
		if is_on:
			var min_e = 0.15 if is_rot else 0.0
			_bulb_mat.albedo_color = _cur_color.linear_interpolate(Color.white, 0.45)
			_bulb_mat.emission = _cur_color
			_bulb_mat.emission_energy = bulb_emission_energy * clamp(norm_e, min_e, 3.0)
		else:
			_bulb_mat.albedo_color = Color(0.18, 0.18, 0.2, 1.0)
			_bulb_mat.emission = Color.black
			_bulb_mat.emission_energy = 0.0
	
	if _dome_mat:
		if is_on:
			var min_d = 0.15 if is_rot else 0.0
			_dome_mat.albedo_color = Color(_cur_color.r, _cur_color.g, _cur_color.b, _dome_base_albedo_alpha)
			_dome_mat.emission = _cur_color
			_dome_mat.emission_energy = dome_emission_energy * clamp(norm_e, min_d, 3.0)
		else:
			_dome_mat.albedo_color = Color(_cur_color.r * 0.45, _cur_color.g * 0.45, _cur_color.b * 0.45, _dome_base_albedo_alpha)
			_dome_mat.emission = Color.black
			_dome_mat.emission_energy = 0.0
	
	if _dome_halo && _halo_mat:
		_dome_halo.visible = is_on && halo_intensity > 0.001
		var h_alpha = clamp(norm_e * halo_intensity, 0.0, 0.9)
		_halo_mat.set_shader_param("halo_color", Color(_cur_color.r, _cur_color.g, _cur_color.b, h_alpha))
