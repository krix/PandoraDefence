shader_type spatial;
render_mode unshaded, shadows_disabled, depth_test_disabled, fog_disabled;
instance uniform float ratio = 1.0;
instance uniform float is_boss = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec3 full = mix(vec3(0.35, 0.8, 0.3), vec3(0.85, 0.2, 0.15), is_boss);
	vec3 col = mix(vec3(0.9, 0.35, 0.15), full, smoothstep(0.2, 0.6, ratio + is_boss));
	float edge = step(0.03, UV.x) * step(UV.x, 0.97) * step(0.18, UV.y) * step(UV.y, 0.82);
	ALBEDO = mix(vec3(0.02), mix(vec3(0.1, 0.09, 0.1), col, step((UV.x - 0.03) / 0.94, ratio)), edge);
	ALPHA = 0.92;
}
