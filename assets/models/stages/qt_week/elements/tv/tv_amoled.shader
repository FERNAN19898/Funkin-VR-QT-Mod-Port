shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D screen_tex : hint_albedo;
uniform float black_cutoff : hint_range(0.0, 0.5) = 0.02;
uniform float cutoff_softness : hint_range(0.001, 0.5) = 0.25;
uniform float emission_energy : hint_range(0.0, 16.0) = 1.1;
uniform bool screen_enabled = true;
uniform vec4 glass_albedo : hint_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float glass_roughness : hint_range(0.0, 1.0) = 0.12;

void fragment() {
	ALBEDO = glass_albedo.rgb;
	ROUGHNESS = glass_roughness;
	SPECULAR = 0.6;
	
	if (screen_enabled) {
		vec4 tex = texture(screen_tex, UV);
		float lum = max(tex.r, max(tex.g, tex.b));
		float mask = smoothstep(black_cutoff, black_cutoff + cutoff_softness, lum);
		EMISSION = tex.rgb * mask * emission_energy;
	} else {
		EMISSION = vec3(0.0);
	}
}
