extends Spatial

signal animation_finished(anim_name)

const AMOLED_SHADER = preload("res://assets/models/stages/qt_week/elements/tv/tv_amoled.shader")

export(String) var initial_animation = "tv_static"
export(float, 1.0, 60.0) var default_fps = 12
export(bool) var autoplay = true
export(bool) var loop = true
export(float, 0.0, 16.0) var emission_energy = 1.6
export(float, 0.0, 0.5) var black_cutoff = 0.02
export(float, 0.0, 32.0) var light_intensity = 8.0
export(float, 0.0, 2.0) var halo_intensity = 0.30
export(bool) var apply_toon_body_shading = false
export(Color) var body_tint = Color(0.32, 0.32, 0.35, 1.0)
export(String, DIR) var screens_base_path = "res://assets/models/stages/qt_week/elements/tv/tv_screens"

onready var screen_light: SpotLight = $Screen_Light
onready var screen_halo: MeshInstance = get_node_or_null("Screen_Halo")
var _halo_mat: ShaderMaterial = null

var _screen_mesh: MeshInstance = null
var _screen_mat: ShaderMaterial = null
var _animations: Dictionary = {} # anim_name -> Array of Texture
var _light_cache: Dictionary = {} # Texture -> { "color": Color, "energy": float }

var _current_anim = ""
var _current_fps = 12.0
var _current_loop = true
var _frame_idx = 0
var _timer = 0.0
var _playing = false
var _screen_enabled = true

func _ready():
	_setup_meshes()
	_load_all_animations()
	
	if autoplay && initial_animation != "" && _animations.has(initial_animation):
		play_animation(initial_animation, default_fps, loop)
	elif !_animations.empty() && autoplay:
		play_animation(_animations.keys()[0], default_fps, loop)
	else:
		_update_light(Color.black, 0.0)

func _process(delta):
	if !_playing || !_screen_enabled || _current_anim == "":
		return
	
	var frames = _animations.get(_current_anim, [])
	if frames.size() <= 1:
		return
	
	_timer += delta
	var frame_time = 1.0 / max(_current_fps, 0.001)
	if _timer >= frame_time:
		_timer -= frame_time
		_frame_idx += 1
		if _frame_idx >= frames.size():
			if _current_loop:
				_frame_idx = 0
			else:
				_frame_idx = frames.size() - 1
				_playing = false
				emit_signal("animation_finished", _current_anim)
				return
		_apply_frame(frames[_frame_idx])

# ---------- API Pública ----------

func play_animation(anim_name: String, fps: float = -1.0, should_loop: bool = true):
	if !_animations.has(anim_name):
		push_warning("TV: animación no encontrada: " + anim_name)
		return
	
	_current_anim = anim_name
	_current_fps = fps if fps > 0.0 else default_fps
	_current_loop = should_loop
	_frame_idx = 0
	_timer = 0.0
	_playing = true
	
	var frames = _animations[anim_name]
	if !frames.empty():
		_apply_frame(frames[0])

func stop():
	_playing = false
	_frame_idx = 0
	_timer = 0.0
	if _current_anim != "" && _animations.has(_current_anim):
		var frames = _animations[_current_anim]
		if !frames.empty():
			_apply_frame(frames[0])

func pause():
	_playing = false

func set_screen_enabled(enabled: bool):
	_screen_enabled = enabled
	if _screen_mat:
		_screen_mat.set_shader_param("screen_enabled", enabled)
	if !enabled:
		_update_light(Color.black, 0.0)
	elif _current_anim != "" && _animations.has(_current_anim):
		var frames = _animations[_current_anim]
		if _frame_idx < frames.size():
			_apply_frame(frames[_frame_idx])

# ---------- Configuración Interna ----------

func _setup_meshes():
	if screen_halo && screen_halo.mesh && screen_halo.mesh.surface_get_material(0) is ShaderMaterial:
		_halo_mat = screen_halo.mesh.surface_get_material(0).duplicate()
		screen_halo.material_override = _halo_mat
	_screen_mesh = _find_mesh_by_name(self, "SM_TV_Screen")
	if _screen_mesh:
		_screen_mat = ShaderMaterial.new()
		_screen_mat.shader = AMOLED_SHADER
		_screen_mat.set_shader_param("black_cutoff", black_cutoff)
		_screen_mat.set_shader_param("emission_energy", emission_energy)
		_screen_mat.set_shader_param("screen_enabled", _screen_enabled)
		_screen_mesh.material_override = _screen_mat
	
	var body_mesh = _find_mesh_by_name(self, "SM_TV_Body")
	if body_mesh && body_mesh.mesh:
		for i in range(body_mesh.mesh.get_surface_count()):
			var mat = body_mesh.get_active_material(i)
			if mat is SpatialMaterial && mat.resource_name != "NPR_M_Outline" && !mat.flags_unshaded:
				var body_mat = mat.duplicate()
				body_mat.albedo_color = body_tint
				if apply_toon_body_shading:
					body_mat.params_diffuse_mode = SpatialMaterial.DIFFUSE_TOON
					body_mat.params_specular_mode = SpatialMaterial.SPECULAR_TOON
				body_mesh.set_surface_material(i, body_mat)

func _find_mesh_by_name(node: Node, target_name: String) -> MeshInstance:
	if node is MeshInstance && node.name == target_name:
		return node as MeshInstance
	for child in node.get_children():
		var found = _find_mesh_by_name(child, target_name)
		if found:
			return found
	return null

func _load_all_animations():
	var dir = Directory.new()
	if dir.open(screens_base_path) != OK:
		push_warning("TV: no se pudo abrir " + screens_base_path)
		return
	
	dir.list_dir_begin(true, true)
	var folder_name = dir.get_next()
	while folder_name != "":
		if dir.current_is_dir():
			var full_folder = screens_base_path + "/" + folder_name
			var frames = _load_frames_from_folder(full_folder)
			if !frames.empty():
				_animations[folder_name] = frames
			else:
				_load_nested_animations(full_folder, folder_name)
		folder_name = dir.get_next()
	dir.list_dir_end()

func _load_nested_animations(parent_path: String, prefix: String):
	var sub = Directory.new()
	if sub.open(parent_path) != OK:
		return
	
	sub.list_dir_begin(true, true)
	var sub_name = sub.get_next()
	while sub_name != "":
		if sub.current_is_dir():
			var frames = _load_frames_from_folder(parent_path + "/" + sub_name)
			if !frames.empty():
				_animations[prefix + "/" + sub_name] = frames
		sub_name = sub.get_next()
	sub.list_dir_end()

func _load_frames_from_folder(folder_path: String) -> Array:
	var dir = Directory.new()
	if dir.open(folder_path) != OK:
		return []
	
	var png_names = {}
	dir.list_dir_begin(true, true)
	var file_name = dir.get_next()
	while file_name != "":
		if !dir.current_is_dir():
			# En builds exportados Godot deja .png.import en lugar de .png directo
			var clean_name = file_name.trim_suffix(".import")
			if clean_name.to_lower().ends_with(".png"):
				png_names[clean_name] = true
		file_name = dir.get_next()
	dir.list_dir_end()
	
	var sorted_names = png_names.keys()
	sorted_names.sort_custom(self, "_sort_numeric_filenames")
	
	var textures = []
	for name in sorted_names:
		var tex = load(folder_path + "/" + name)
		if tex is Texture:
			textures.append(tex)
			_cache_frame_light(tex)
	return textures

func _sort_numeric_filenames(a: String, b: String) -> bool:
	var na = int(a.get_basename())
	var nb = int(b.get_basename())
	if na == nb:
		return a < b
	return na < nb

func _cache_frame_light(tex: Texture):
	if _light_cache.has(tex):
		return
	var img: Image = tex.get_data()
	if !img:
		_light_cache[tex] = {"color": Color.white, "energy": 0.0}
		return
	
	img.lock()
	var w = img.get_width()
	var h = img.get_height()
	var step_x = max(1, int(w / 24))
	var step_y = max(1, int(h / 18))
	
	var sum_r = 0.0
	var sum_g = 0.0
	var sum_b = 0.0
	var lit_count = 0
	var total_samples = 0
	
	var y = 0
	while y < h:
		var x = 0
		while x < w:
			var c = img.get_pixel(x, y)
			var lum = max(c.r, max(c.g, c.b))
			if lum > black_cutoff:
				sum_r += c.r
				sum_g += c.g
				sum_b += c.b
				lit_count += 1
			total_samples += 1
			x += step_x
		y += step_y
	img.unlock()
	
	if lit_count == 0 || total_samples == 0:
		_light_cache[tex] = {"color": Color.black, "energy": 0.0}
		return
	
	var avg_color = Color(sum_r / lit_count, sum_g / lit_count, sum_b / lit_count, 1.0)
	var coverage = float(lit_count) / float(total_samples)
	var max_ch = max(avg_color.r, max(avg_color.g, avg_color.b))
	if max_ch > 0.001:
		avg_color = Color(avg_color.r / max_ch, avg_color.g / max_ch, avg_color.b / max_ch, 1.0)
	var energy = clamp(coverage * 6.0, 0.35, 1.0)
	_light_cache[tex] = {"color": avg_color, "energy": energy}

func _apply_frame(tex: Texture):
	if _screen_mat:
		_screen_mat.set_shader_param("screen_tex", tex)
	var info = _light_cache.get(tex, {"color": Color.black, "energy": 0.0})
	_update_light(info.color, info.energy * light_intensity)

func _update_light(color: Color, energy: float):
	if screen_light:
		screen_light.light_color = color
		screen_light.light_energy = energy
		screen_light.visible = energy > 0.01
	if screen_halo && _halo_mat:
		screen_halo.visible = energy > 0.01 && halo_intensity > 0.001
		var norm_e = energy / max(light_intensity, 0.001)
		_halo_mat.set_shader_param("halo_color", Color(color.r, color.g, color.b, clamp(norm_e * halo_intensity, 0.0, 0.85)))
