shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 halo_color : hint_color = vec4(1.0, 0.2, 0.2, 0.35);

void fragment() {
	float dist = length(UV - vec2(0.5)) * 2.0;
	float falloff = pow(clamp(1.0 - dist, 0.0, 1.0), 2.4);
	ALBEDO = halo_color.rgb;
	ALPHA = falloff * halo_color.a;
}
