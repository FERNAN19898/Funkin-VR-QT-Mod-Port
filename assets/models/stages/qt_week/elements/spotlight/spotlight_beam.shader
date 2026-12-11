shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

uniform vec4 beam_color : hint_color = vec4(1.0, 0.3, 0.4, 0.09);
uniform float cone_height = 2.0;

varying float v_t;

void vertex() {
	v_t = clamp((cone_height * 0.5 - VERTEX.y) / max(cone_height, 0.001), 0.0, 1.0);
}

void fragment() {
	float length_fade = smoothstep(0.0, 0.14, v_t) * pow(1.0 - v_t, 2.2);
	float edge_fade = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.6);
	ALBEDO = beam_color.rgb;
	ALPHA = length_fade * edge_fade * beam_color.a;
}
