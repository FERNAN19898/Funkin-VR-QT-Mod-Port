extends Spatial

const HALO_SHADER = preload("res://assets/models/stages/qt_week/elements/tv/tv_halo.shader")
const BEAM_SHADER = preload("res://assets/models/stages/qt_week/elements/spotlight/spotlight_beam.shader")

const COLOR_PRESETS = {
	"red": Color(1.0, 0.14, 0.18, 1.0),
	"hazard": Color(1.0, 0.2, 0.18, 1.0),
	"kb": Color(1.0, 0.1, 0.16, 1.0),
	"pink": Color(1.0, 0.32, 0.65, 1.0),
	"qt": Color(1.0, 0.4, 0.72, 1.0),
	"magenta": Color(1.0, 0.15, 0.85, 1.0),
	"purple": Color(0.62, 0.2, 1.0, 1.0),
	"violet": Color(0.55, 0.18, 0.95, 1.0),
	"blue": Color(0.18, 0.45, 1.0, 1.0),
	"bf": Color(0.19, 0.69, 0.82, 1.0),
	"cyan": Color(0.1, 0.92, 1.0, 1.0),
	"teal": Color(0.1, 0.82, 0.7, 1.0),
	"green": Color(0.16, 0.95, 0.35, 1.0),
	"lime": Color(0.58, 1.0, 0.18, 1.0),
	"yellow": Color(1.0, 0.92, 0.2, 1.0),
	"orange": Color(1.0, 0.48, 0.12, 1.0),
	"amber": Color(1.0, 0.65, 0.2, 1.0),
	"sunset": Color(1.0, 0.52, 0.58, 1.0),
	"white": Color(1.0, 0.98, 0.96, 1.0),
	"gf": Color(0.65, 0.0, 0.3, 1.0),
	"off": Color(0.0, 0.0, 0.0, 1.0),
	"black": Color(0.0, 0.0, 0.0, 1.0)
}

export(bool) var enabled = true
export(Color) var light_color = Color(1.0, 0.52, 0.58, 1.0)
export(float, 0.0, 24.0) var light_energy = 1.4
export(float, 1.0, 40.0) var spot_range = 14.0
export(float, 5.0, 85.0) var spot_angle = 32.0
export(float, 0.0, 16.0) var lens_emission_energy = 2.2
export(float, 0.0, 2.0) var halo_intensity = 0.38
export(float, 0.0, 1.0) var beam_intensity = 0.09
export(float, 0.5, 16.0) var beam_length = 2.0
export(bool) var cast_shadows = false
export(float, -180.0, 180.0) var head_yaw_offset_deg = 0.0
export(float, -90.0, 90.0) var head_pitch_offset_deg = 0.0

var _head_node: Spatial = null
var _head_base_rot: Vector3 = Vector3.ZERO
var _lens_mesh: MeshInstance = null
var _lens_mat: SpatialMaterial = null
var _spot_light: SpotLight = null
var _lens_halo: MeshInstance = null
var _halo_mat: ShaderMaterial = null
var _beam_mesh: MeshInstance = null
var _beam_mat: ShaderMaterial = null
var _tween: Tween = null

var _initial_enabled: bool = true
var _initial_color: Color = Color.white
var _initial_energy: float = 2.6
var _initial_yaw: float = 0.0
var _initial_pitch: float = 0.0

var _cur_color: Color = Color.white
var _cur_energy: float = 10
var _cur_yaw_deg: float = 0.0
var _cur_pitch_deg: float = 0.0

func _ready():
	_initial_enabled = enabled
	_initial_color = light_color
	_initial_energy = light_energy
	_initial_yaw = head_yaw_offset_deg
	_initial_pitch = head_pitch_offset_deg
	
	_cur_color = light_color
	_cur_energy = light_energy if enabled else 0.0
	_cur_yaw_deg = head_yaw_offset_deg
	_cur_pitch_deg = head_pitch_offset_deg
	
	_tween = Tween.new()
	_tween.name = "LightTween"
	add_child(_tween)
	
	_setup_lamp_nodes()
	_apply_head_aim()
	_apply_visuals()

func _setup_lamp_nodes():
	var model_root = get_node_or_null("Lamp_Model")
	if !model_root:
		model_root = self
	
	_head_node = _find_node_by_name(model_root, "SM_Lamp_Head")
	if !_head_node:
		_head_node = model_root
	_head_base_rot = _head_node.rotation_degrees
	
	var found_lens = _find_node_by_name(model_root, "SM_Lamp_Lens")
	if found_lens is MeshInstance:
		_lens_mesh = found_lens
		var base_mat = _lens_mesh.get_active_material(0)
		if base_mat is SpatialMaterial:
			_lens_mat = base_mat.duplicate()
		else:
			_lens_mat = SpatialMaterial.new()
		_lens_mat.roughness = 0.15
		_lens_mat.metallic = 0.0
		_lens_mat.emission_enabled = true
		_lens_mesh.set_surface_material(0, _lens_mat)
	
	# SpotLight de Godot apunta hacia -Z local; rotado 180° en Y apunta hacia +Z (frente del lente)
	_spot_light = SpotLight.new()
	_spot_light.name = "Spot_Light"
	_spot_light.transform = Transform(Basis(Vector3.UP, PI), Vector3(0, 0, 0.18))
	_spot_light.light_bake_mode = Light.BAKE_DISABLED
	_spot_light.shadow_enabled = cast_shadows
	_spot_light.spot_range = spot_range
	_spot_light.spot_angle = spot_angle
	_spot_light.spot_attenuation = 1.3
	_head_node.add_child(_spot_light)
	
	# Halo aditivo igual al de las TVs para simular bloom limpio alrededor del lente
	_halo_mat = ShaderMaterial.new()
	_halo_mat.shader = HALO_SHADER
	var halo_quad = QuadMesh.new()
	halo_quad.size = Vector2(1.15, 1.15)
	halo_quad.material = _halo_mat
	_lens_halo = MeshInstance.new()
	_lens_halo.name = "Lens_Halo"
	_lens_halo.transform = Transform(Basis.IDENTITY, Vector3(0, 0, 0.165))
	_lens_halo.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	_lens_halo.generate_lightmap = false
	_lens_halo.mesh = halo_quad
	_head_node.add_child(_lens_halo)
	
	# Haz volumétrico suave apuntando hacia +Z del cabezal
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = BEAM_SHADER
	_beam_mat.set_shader_param("cone_height", beam_length)
	var cone = CylinderMesh.new()
	cone.top_radius = 0.12
	cone.bottom_radius = max(0.25, tan(deg2rad(spot_angle * 0.44)) * beam_length)
	cone.height = beam_length
	cone.radial_segments = 20
	cone.rings = 8
	cone.material = _beam_mat
	_beam_mesh = MeshInstance.new()
	_beam_mesh.name = "Light_Beam"
	_beam_mesh.transform = Transform(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, beam_length * 0.5 + 0.14))
	_beam_mesh.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	_beam_mesh.generate_lightmap = false
	_beam_mesh.mesh = cone
	_head_node.add_child(_beam_mesh)

func _find_node_by_name(node: Node, target_name: String) -> Node:
	if node.name == target_name:
		return node
	for child in node.get_children():
		var found = _find_node_by_name(child, target_name)
		if found:
			return found
	return null

# ---------- API Pública ----------

static func parse_color(val, fallback: Color = Color.white) -> Color:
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

func reset_state(duration: float = 0.0):
	if _tween:
		_tween.stop_all()
		_tween.remove_all()
	enabled = _initial_enabled
	light_color = _initial_color
	light_energy = _initial_energy
	if duration <= 0.0 || !_tween:
		_cur_color = _initial_color
		_cur_energy = _initial_energy if _initial_enabled else 0.0
		_cur_yaw_deg = _initial_yaw
		_cur_pitch_deg = _initial_pitch
		_apply_head_aim()
		_apply_visuals()
	else:
		var target_e = _initial_energy if _initial_enabled else 0.0
		_tween.interpolate_method(self, "_set_color_internal", _cur_color, _initial_color, duration, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		_tween.interpolate_method(self, "_set_energy_internal", _cur_energy, target_e, duration, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		_tween.interpolate_method(self, "_set_yaw_internal", _cur_yaw_deg, _initial_yaw, duration, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		_tween.interpolate_method(self, "_set_pitch_internal", _cur_pitch_deg, _initial_pitch, duration, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		_tween.start()

func set_enabled(is_on: bool, duration: float = 0.0):
	enabled = is_on
	var target_e = light_energy if is_on else 0.0
	if duration <= 0.0:
		if _tween:
			_tween.stop(self, "_set_energy_internal")
		_cur_energy = target_e
		_apply_visuals()
	elif _tween:
		_tween.stop(self, "_set_energy_internal")
		_tween.interpolate_method(self, "_set_energy_internal", _cur_energy, target_e, duration, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_tween.start()

func turn_on(duration: float = 0.0):
	set_enabled(true, duration)

func turn_off(duration: float = 0.0):
	set_enabled(false, duration)

func set_color(color, duration: float = 0.0):
	var parsed = parse_color(color, _cur_color)
	light_color = parsed
	if duration <= 0.0:
		if _tween:
			_tween.stop(self, "_set_color_internal")
		_cur_color = parsed
		_apply_visuals()
	elif _tween:
		_tween.stop(self, "_set_color_internal")
		_tween.interpolate_method(self, "_set_color_internal", _cur_color, parsed, duration, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_tween.start()

func set_intensity(energy: float, duration: float = 0.0):
	light_energy = max(energy, 0.0)
	enabled = light_energy > 0.01
	set_light(_cur_color, light_energy, duration)

func set_light(color, energy: float = -1.0, duration: float = 0.0):
	var col_str = str(color).strip_edges().to_lower() if !(color is Color) else ""
	if col_str in ["off", "black", "none"]:
		turn_off(duration)
		return
	var parsed = parse_color(color, _cur_color)
	var target_e = energy if energy >= 0.0 else max(light_energy, _initial_energy)
	light_color = parsed
	light_energy = target_e
	enabled = target_e > 0.01
	
	if duration <= 0.0:
		if _tween:
			_tween.stop_all()
		_cur_color = parsed
		_cur_energy = target_e
		_apply_visuals()
	elif _tween:
		_tween.stop(self, "_set_color_internal")
		_tween.stop(self, "_set_energy_internal")
		_tween.interpolate_method(self, "_set_color_internal", _cur_color, parsed, duration, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_tween.interpolate_method(self, "_set_energy_internal", _cur_energy, target_e, duration, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_tween.start()

func flash(color = null, peak_multiplier: float = 2.2, fade_duration: float = 0.35):
	var col = parse_color(color, _cur_color) if color != null else _cur_color
	var base_e = max(light_energy, _initial_energy) if enabled else 0.0
	var peak_e = max(max(light_energy, _initial_energy) * peak_multiplier, 5.0)
	if _tween:
		_tween.stop(self, "_set_color_internal")
		_tween.stop(self, "_set_energy_internal")
	_cur_color = col
	light_color = col
	_cur_energy = peak_e
	_apply_visuals()
	if _tween && fade_duration > 0.0:
		_tween.interpolate_method(self, "_set_energy_internal", peak_e, base_e, fade_duration, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_tween.start()

func pulse(color = null, duration: float = 0.3):
	var col = parse_color(color, _cur_color) if color != null else _cur_color
	var peak_e = max(max(light_energy, _initial_energy) * 2.0, 5.5)
	if _tween:
		_tween.stop(self, "_set_color_internal")
		_tween.stop(self, "_set_energy_internal")
	_cur_color = col
	light_color = col
	_cur_energy = peak_e
	_apply_visuals()
	if _tween && duration > 0.0:
		_tween.interpolate_method(self, "_set_energy_internal", peak_e, 0.0, duration, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_tween.start()

func breathe_light(color = null, peak_energy: float = 2.8, end_energy: float = 0.35, rise_duration: float = 0.55, fall_duration: float = 1.45):
	var col = parse_color(color, _cur_color) if color != null else _cur_color
	light_color = col
	enabled = true
	if _tween:
		_tween.stop_all()
		_tween.remove_all()
		_tween.interpolate_method(self, "_set_color_internal", _cur_color, col, min(max(rise_duration, 0.05), 0.2), Tween.TRANS_SINE, Tween.EASE_OUT)
		if rise_duration > 0.0:
			_tween.interpolate_method(self, "_set_energy_internal", _cur_energy, peak_energy, rise_duration, Tween.TRANS_SINE, Tween.EASE_OUT)
		else:
			_cur_energy = peak_energy
			_apply_visuals()
		if fall_duration > 0.0:
			_tween.interpolate_method(self, "_set_energy_internal", peak_energy, end_energy, fall_duration, Tween.TRANS_SINE, Tween.EASE_IN_OUT, max(rise_duration, 0.0))
		_tween.start()
	else:
		_cur_color = col
		_cur_energy = peak_energy
		_apply_visuals()

func set_head_aim(yaw_deg: float, pitch_deg: float, duration: float = 0.0):
	if duration <= 0.0:
		if _tween:
			_tween.stop(self, "_set_yaw_internal")
			_tween.stop(self, "_set_pitch_internal")
		_cur_yaw_deg = yaw_deg
		_cur_pitch_deg = pitch_deg
		_apply_head_aim()
	elif _tween:
		_tween.stop(self, "_set_yaw_internal")
		_tween.stop(self, "_set_pitch_internal")
		_tween.interpolate_method(self, "_set_yaw_internal", _cur_yaw_deg, yaw_deg, duration, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		_tween.interpolate_method(self, "_set_pitch_internal", _cur_pitch_deg, pitch_deg, duration, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		_tween.start()

# ---------- Helpers Internos ----------

func _set_color_internal(val: Color):
	_cur_color = val
	_apply_visuals()

func _set_energy_internal(val: float):
	_cur_energy = val
	_apply_visuals()

func _set_yaw_internal(val: float):
	_cur_yaw_deg = val
	_apply_head_aim()

func _set_pitch_internal(val: float):
	_cur_pitch_deg = val
	_apply_head_aim()

func _apply_head_aim():
	if _head_node:
		_head_node.rotation_degrees = _head_base_rot + Vector3(_cur_pitch_deg, _cur_yaw_deg, 0.0)

func _apply_visuals():
	var is_lit = _cur_energy > 0.01
	var norm_e = _cur_energy / max(max(light_energy, _initial_energy), 0.001)
	
	if _spot_light:
		_spot_light.light_color = _cur_color
		_spot_light.light_energy = _cur_energy
		_spot_light.visible = is_lit
	
	if _lens_mat:
		if is_lit:
			_lens_mat.flags_unshaded = true
			_lens_mat.albedo_color = _cur_color.linear_interpolate(Color.white, 0.55)
			_lens_mat.emission = _cur_color
			_lens_mat.emission_energy = lens_emission_energy * clamp(norm_e, 0.0, 2.5)
		else:
			_lens_mat.flags_unshaded = false
			_lens_mat.albedo_color = Color(0.08, 0.08, 0.1, 1.0)
			_lens_mat.emission = Color.black
			_lens_mat.emission_energy = 0.0
	
	if _lens_halo && _halo_mat:
		_lens_halo.visible = is_lit && halo_intensity > 0.001
		var halo_alpha = clamp(norm_e * halo_intensity, 0.0, 0.9)
		_halo_mat.set_shader_param("halo_color", Color(_cur_color.r, _cur_color.g, _cur_color.b, halo_alpha))
	
	if _beam_mesh && _beam_mat:
		_beam_mesh.visible = is_lit && beam_intensity > 0.001
		var beam_alpha = clamp(norm_e * beam_intensity, 0.0, 0.55)
		_beam_mat.set_shader_param("beam_color", Color(_cur_color.r, _cur_color.g, _cur_color.b, beam_alpha))
