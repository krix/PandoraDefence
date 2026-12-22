shader_type spatial;
render_mode blend_mix, specular_schlick_ggx;
// Stylised sea with foam around the island.
uniform vec3 deep : source_color = vec3(0.004, 0.045, 0.10);
uniform vec3 shallow : source_color = vec3(0.01, 0.24, 0.28);
uniform vec2 island_half = vec2(9.4, 6.0);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float n1 = texture(noise_tex, p * 0.035 + TIME * vec2(0.006, 0.004)).r;
	float n2 = texture(noise_tex, p * 0.08 - TIME * vec2(0.009, 0.005)).r;
	vec2 q = abs(p) - island_half;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) + (n1 - 0.5) * 2.2;
	vec3 col = mix(shallow, deep, smoothstep(0.0, 6.5, d));
	float bands = sin(d * 3.2 - TIME * 1.1 + n2 * 5.0);
	float foam = smoothstep(0.75, 1.0, bands) * smoothstep(4.0, 0.3, d);
	foam += smoothstep(0.5, 0.0, d);
	ALBEDO = mix(col, vec3(0.75, 0.93, 0.95), clamp(foam * 0.45, 0.0, 1.0));
	EMISSION = col * 0.18;
	ROUGHNESS = 0.32 + foam * 0.5;
	SPECULAR = 0.4;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((n1 - 0.5) * 0.25, 0.0, (n2 - 0.5) * 0.25, 0.0)).xyz);
}
