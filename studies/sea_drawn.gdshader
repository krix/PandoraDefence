shader_type spatial;
render_mode unshaded;
// Drawn sea for studies 1 and 3.
#include "common.gdshaderinc"
uniform float vase = 0.0;
uniform vec2 island_half = vec2(9.6, 6.1);
uniform vec3 deep : source_color = vec3(0.02);
uniform vec3 shallow : source_color = vec3(0.1);
uniform vec3 line : source_color = vec3(0.8, 0.35, 0.12);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Running dog: the classic row of curling waves.
float scroll(vec2 p) {
	p.x = fract(p.x) - 0.5;
	float px = fwidth(p.y) * 1.2;
	vec2 c = p - vec2(0.02, 0.10);
	float r = length(c);
	float a = atan(c.y, c.x);
	float spiral = abs(fract((r * 5.2 - a / 6.2832)) - 0.5);
	float curl = smoothstep(0.17 + px * 3.0, 0.17 - px * 3.0, spiral) * smoothstep(0.36, 0.33, r);
	float base = smoothstep(px, -px, abs(p.y + 0.36) - 0.055);
	float sweep = smoothstep(px, -px, abs(p.y + 0.33 - smoothstep(-0.5, 0.0, p.x) * 0.18 * step(p.x, 0.1)) - 0.05);
	return clamp(max(curl, max(base, sweep * step(p.x, 0.1))), 0.0, 1.0);
}

void fragment() {
	vec2 p = world.xz;
	float n = texture(noise_tex, p * 0.05).r;
	float m = texture(noise_tex, p * 0.021 + 0.3).r;
	vec2 q = abs(p) - island_half;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	vec3 c;
	if (vase > 0.5) {
		c = deep * mix(0.7, 1.5, n);
		float row = d / 1.5 - 0.35;
		float id = floor(row);
		float way = abs(q.x) > abs(q.y) && q.x > q.y ? p.y : p.x;
		float s = scroll(vec2(way / 1.5 + id * 0.5, fract(row) - 0.5));
		float fade = smoothstep(9.5, 2.0, d) * step(0.0, row);
		c = mix(c, line, s * fade * smoothstep(0.25, 0.42, texture(noise_tex, p * 0.4).r));
	} else {
		float warp = d + (n - 0.5) * 3.4 + (m - 0.5) * 2.0;
		c = mix(shallow, deep, smoothstep(0.0, 7.0, warp));
		float bands = fract(warp * 0.62);
		float thick = mix(0.16, 0.02, smoothstep(0.0, 9.0, warp));
		float w = fwidth(warp) * 0.8;
		float crest = smoothstep(0.5 - thick - w, 0.5 - thick + w, bands) * smoothstep(0.5 + w, 0.5 - w, bands);
		crest *= smoothstep(0.42, 0.52, texture(noise_tex, p * 0.13 + 0.7).r);
		c = mix(c, line, crest * smoothstep(13.0, 1.0, warp));
		c = mix(c, deep * 0.3, smoothstep(0.5, 0.56, bands) * smoothstep(0.72, 0.6, bands) * 0.7);
		float ripple = texture(noise_tex, p * vec2(0.08, 0.30)).r;
		c = mix(c, shallow * 1.35, smoothstep(0.60, 0.63, ripple) * 0.35);
	}
	ALBEDO = c;
}
