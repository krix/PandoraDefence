shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Ring of real water rolling outwards. UV.x runs around, UV.y from the inside over the crest.
#include "common.gdshaderinc"
instance uniform float fade = 1.0;
uniform float turns = 6.0;

void vertex() {
	float n = textureLod(noise_tex, vec2(UV.x * turns * 0.5, TIME * 0.35), 2.0).r;
	VERTEX.y *= mix(0.35, 1.5, n) * fade;
}

void fragment() {
	float fine = texture(noise_tex, vec2(UV.x * turns, UV.y * 0.35 - TIME * 0.5)).r;
	float fresnel = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	float foam = smoothstep(0.50, 0.68, fine + 0.32 * smoothstep(0.45, 0.62, UV.y) * smoothstep(0.95, 0.7, UV.y));
	ALBEDO = mix(vec3(0.01, 0.11, 0.20), vec3(0.75, 0.88, 0.94), foam);
	ROUGHNESS = mix(0.06, 0.7, foam);
	EMISSION = vec3(0.02, 0.20, 0.42) * (0.35 + fresnel * 1.2) * fade;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(fine - 0.5, 0.0, 0.5 - fine, 0.0)).xyz * 0.8);
	ALPHA = clamp(0.55 + foam * 0.5 + fresnel * 0.3, 0.0, 1.0) * smoothstep(0.0, 0.35, fade) * smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.9, UV.y);
}
