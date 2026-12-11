shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 beam_color : hint_color = vec4(1.0, 0.3, 0.4, 0.16);
uniform float cone_height = 6.0;

varying float v_t;

void vertex() {
	v_t = clamp((cone_height * 0.5 - VERTEX.y) / max(cone_height, 0.001), 0.0, 1.0);
}

void fragment() {
	float length_fade = pow(1.0 - v_t, 1.65) * smoothstep(0.0, 0.06, v_t);
	float edge_fade = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.4);
	ALBEDO = beam_color.rgb;
	ALPHA = length_fade * edge_fade * beam_color.a;
}
