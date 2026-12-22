shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Effect sheets. mode 0 ribbon, 1 soft ball, 2 portal, 3 light shaft, 4 ground ring, 5 star flash
#include "common.gdshaderinc"
uniform vec4 color : source_color = vec4(1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float power = 1.0;
uniform int mode = 0;
uniform bool billboard = false;
uniform float hard = 0.0;
uniform float time = 1.7;

void vertex() {
	if (billboard) {
		mat4 m = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		m[0] *= length(MODEL_MATRIX[0]);
		m[1] *= length(MODEL_MATRIX[1]);
		MODELVIEW_MATRIX = VIEW_MATRIX * m;
	}
}

float cut(float v, float at) {
	return mix(v, smoothstep(at - 0.03, at + 0.03, v), hard);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float v = 0.0;
	float c = 0.0;
	if (mode == 0) {
		float x = abs(p.y);
		c = smoothstep(0.42, 0.16, x);
		v = pow(max(0.0, 1.0 - x), 2.4);
		v = mix(v, smoothstep(0.80, 0.70, x), hard);
		v *= COLOR.a;
		c *= COLOR.a;
	} else if (mode == 1) {
		v = pow(max(0.0, 1.0 - r), 2.2);
		c = pow(max(0.0, 1.0 - r * 1.6), 4.0);
	} else if (mode == 2) {
		float n = texture(noise_tex, vec2(a / 6.2832 + r * 0.55 - time * 0.05, r * 0.7 - time * 0.12)).r;
		float swirl = sin(a * 4.0 + r * 11.0 + n * 7.0 - time * 3.0) * 0.5 + 0.5;
		float edge = smoothstep(1.02, 0.80, max(abs(p.x), abs(p.y)));
		v = cut(swirl * 0.75 + n * 0.35, 0.55) * edge * mix(0.45, 1.1, smoothstep(0.2, 0.9, r)) + 0.16 * edge;
		c = cut(pow(swirl * n * 1.7, 3.0), 0.5) * edge * 0.8 + pow(max(0.0, 1.0 - r * 1.5), 2.5) * 0.7;
	} else if (mode == 3) {
		float n = texture(noise_tex, vec2(UV.x * 0.5, UV.y * 0.05 + 0.2)).r;
		float width = mix(0.95, 0.42, UV.y);
		v = (1.0 - smoothstep(0.0, width, abs(p.x))) * pow(clamp(UV.y, 0.001, 1.0), 1.3) * mix(0.4, 1.5, smoothstep(0.35, 0.65, n));
		v = mix(v, step(0.25, v) * 0.35 + step(0.55, v) * 0.4, hard * 0.7);
		c = v * 0.2;
	} else if (mode == 4) {
		float n = texture(noise_tex, vec2(a / 6.2832 * 2.0, r * 0.25)).r;
		float ring = smoothstep(0.55, 0.93, r + (n - 0.5) * 0.25) * smoothstep(1.0, 0.95, r);
		v = cut(ring, 0.6) + 0.10 * smoothstep(1.0, 0.9, r) * smoothstep(0.3, 0.7, n);
		c = smoothstep(0.86, 0.92, r) * smoothstep(0.98, 0.94, r);
	} else {
		float rays = pow(abs(cos(a * 4.0)), 18.0) + 0.6 * pow(abs(cos(a * 3.0 + 0.6)), 30.0);
		v = pow(max(0.0, 1.0 - r), 2.0) * (0.35 + rays * 1.4);
		v = mix(v, smoothstep(0.10, 0.14, v), hard);
		c = pow(max(0.0, 1.0 - r * 2.2), 2.0);
	}
	ALBEDO = (color.rgb * v + core.rgb * c) * power;
}
