extends Spatial

onready var particles: CPUParticles = $CPUParticles

# Duraciones reales del mod original (60 frames en Gas_Release.xml):
# - burst: 38 fps -> 60/38 = 1.579s (emisión continua ~1.10s + disipación 0.48s)
# - burstfast (burstALT): 49 fps -> 60/49 = 1.224s (emisión ~0.84s + disipación 0.38s)
# - burstfaster (burstFAST): 76 fps -> 60/76 = 0.789s (emisión ~0.52s + disipación 0.27s)
const BURST_PROFILES = {
	"burst": {
		"emit_time": 1.10,
		"lifetime": 0.48,
		"velocity": 12.5,
		"damping": 4.5,
		"amount": 48
	},
	"burstalt": {
		"emit_time": 0.84,
		"lifetime": 0.38,
		"velocity": 15.0,
		"damping": 5.5,
		"amount": 44
	},
	"burstfast": {
		"emit_time": 0.84,
		"lifetime": 0.38,
		"velocity": 15.0,
		"damping": 5.5,
		"amount": 44
	},
	"burstfaster": {
		"emit_time": 0.52,
		"lifetime": 0.27,
		"velocity": 19.5,
		"damping": 7.0,
		"amount": 40
	}
}

var _emit_timer: float = 0.0

func _ready():
	_setup_particles()

func _process(delta):
	if _emit_timer > 0.0:
		_emit_timer -= delta
		if _emit_timer <= 0.0:
			_emit_timer = 0.0
			if particles:
				particles.emitting = false

func _setup_particles():
	if !particles:
		return
	
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_do_not_receive_shadows = true
	mat.params_diffuse_mode = SpatialMaterial.DIFFUSE_TOON
	mat.params_specular_mode = SpatialMaterial.SPECULAR_DISABLED
	mat.params_billboard_mode = SpatialMaterial.BILLBOARD_ENABLED
	mat.params_billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _create_smoke_texture(64)
	
	var quad = QuadMesh.new()
	quad.size = Vector2(1.15, 1.15)
	quad.material = mat
	particles.mesh = quad
	
	var grad = Gradient.new()
	grad.set_color(0, Color(0.96, 0.98, 1.0, 0.72))
	grad.add_point(0.45, Color(0.92, 0.94, 0.99, 0.55))
	grad.set_color(grad.get_point_count() - 1, Color(0.86, 0.90, 0.96, 0.0))
	particles.color_ramp = grad
	
	var curve = Curve.new()
	curve.max_value = 3.2
	curve.add_point(Vector2(0.0, 0.45))
	curve.add_point(Vector2(0.4, 1.75))
	curve.add_point(Vector2(1.0, 2.65))
	particles.scale_amount_curve = curve

func _create_smoke_texture(size: int) -> ImageTexture:
	var img = Image.new()
	img.create(size, size, false, Image.FORMAT_RGBA8)
	img.lock()
	var center = (size - 1) * 0.5
	for y in range(size):
		for x in range(size):
			var dx = (x - center) / center
			var dy = (y - center) / center
			var dist = sqrt(dx * dx + dy * dy)
			var t = clamp(1.0 - dist, 0.0, 1.0)
			var noise_mod = 0.88 + 0.12 * sin(dx * 5.0 + dy * 3.0) * cos(dy * 4.0)
			var alpha = pow(t, 1.8) * noise_mod
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clamp(alpha, 0.0, 1.0)))
	img.unlock()
	var tex = ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex

func trigger_burst(mode: String = "burst"):
	if !particles:
		return
	var key = mode.strip_edges().to_lower()
	var profile = BURST_PROFILES.get(key, BURST_PROFILES["burst"])
	
	particles.lifetime = profile["lifetime"]
	particles.initial_velocity = profile["velocity"]
	particles.damping = profile["damping"]
	particles.speed_scale = 1.0
	_emit_timer = profile["emit_time"]
	particles.emitting = true

func stop_burst():
	_emit_timer = 0.0
	if particles:
		particles.emitting = false
