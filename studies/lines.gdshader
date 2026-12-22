shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_test_disabled, depth_draw_never;
// Full-screen line drawing from depth and normals. Lines on dark ground can take another colour.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform vec4 line : source_color = vec4(0.02, 0.0, 0.04, 1.0);
uniform vec4 line_on_dark : source_color = vec4(0.02, 0.0, 0.04, 1.0);
uniform float width = 1.6;
uniform float normal_limit = 0.55;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float dist(vec2 uv, mat4 inv) {
	vec4 p = inv * vec4(uv * 2.0 - 1.0, texture(depth_tex, uv).r, 1.0);
	return -p.z / p.w;
}

void fragment() {
	vec2 px = width / VIEWPORT_SIZE;
	float c = dist(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec2 o[4] = {vec2(px.x, 0.0), vec2(0.0, px.y), px * 0.7, vec2(px.x, -px.y) * 0.7};
	float d = 0.0;
	float bend = 0.0;
	for (int i = 0; i < 4; i++) {
		float a = dist(SCREEN_UV + o[i], INV_PROJECTION_MATRIX);
		float b = dist(SCREEN_UV - o[i], INV_PROJECTION_MATRIX);
		d = max(d, abs(a + b - 2.0 * c));
		vec3 na = texture(normal_tex, SCREEN_UV + o[i]).xyz * 2.0 - 1.0;
		vec3 nb = texture(normal_tex, SCREEN_UV - o[i]).xyz * 2.0 - 1.0;
		bend = max(bend, length(na - nb));
	}
	float e = max(smoothstep(0.05, 0.11, d), smoothstep(normal_limit, normal_limit + 0.35, bend));
	e *= smoothstep(60.0, 30.0, c);
	float luma = dot(textureLod(screen, SCREEN_UV, 0.0).rgb, vec3(0.3, 0.59, 0.11));
	vec4 l = mix(line_on_dark, line, smoothstep(0.05, 0.10, luma));
	// Bright effects stay free of lines.
	ALBEDO = l.rgb;
	ALPHA = e * l.a * (1.0 - smoothstep(1.0, 1.6, luma));
}
