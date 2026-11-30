shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D screen_tex : hint_albedo;
uniform float black_cutoff : hint_range(0.0, 0.5) = 0.02;
uniform float cutoff_softness : hint_range(0.001, 0.5) = 0.25;
uniform float emission_energy : hint_range(0.0, 16.0) = 1.6;
uniform bool screen_enabled = true;
uniform vec4 glass_albedo : hint_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float glass_roughness : hint_range(0.0, 1.0) = 0.12;
uniform float scanline_count : hint_range(20.0, 480.0) = 40.0;
uniform float scanline_intensity : hint_range(0.0, 1.0) = 0.75;
uniform float scanline_speed : hint_range(0.0, 30.0) = 12.0;

void fragment() {
	ALBEDO = glass_albedo.rgb;
	ROUGHNESS = glass_roughness;
	SPECULAR = 0.6;
	
	if (screen_enabled) {
		vec4 tex = texture(screen_tex, UV);
		float lum = max(tex.r, max(tex.g, tex.b));
		float mask = smoothstep(black_cutoff, black_cutoff + cutoff_softness, lum);
		float scanline = 1.0 - scanline_intensity * (0.5 + 0.5 * sin(UV.y * scanline_count * 6.2831853 + TIME * scanline_speed));
		EMISSION = tex.rgb * mask * scanline * emission_energy;
	} else {
		EMISSION = vec3(0.0);
	}
}
