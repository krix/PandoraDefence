shader_type spatial;
// Island top: worn marble tiles with moss; the build grid fades in on demand.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 grid_size = vec2(17.0, 10.0);
uniform float grid_glow = 0.0;
varying vec3 world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = world.xz + grid_size * 0.5;
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float n = texture(noise_tex, world.xz * 0.07).r;
	float fine = texture(noise_tex, world.xz * 0.45).r;
	float h = hash(cell);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float inside = step(0.0, g.x) * step(0.0, g.y) * step(g.x, grid_size.x) * step(g.y, grid_size.y);
	vec3 stone = mix(vec3(0.21, 0.19, 0.17), vec3(0.36, 0.32, 0.26), h * 0.6 + fine * 0.5);
	stone *= mix(0.92, 1.05, mod(cell.x + cell.y, 2.0));
	vec3 grass = mix(vec3(0.045, 0.10, 0.035), vec3(0.12, 0.19, 0.05), fine);
	float moss = smoothstep(0.52, 0.66, n + (0.09 - min(edge, 0.09)) * 1.6 + (h - 0.5) * 0.12);
	float gap = 1.0 - smoothstep(0.015, 0.05, edge);
	vec3 col = mix(stone, grass, max(moss, 1.0 - inside));
	col = mix(col, col * 0.45, gap * inside * (1.0 - moss * 0.6));
	ALBEDO = col;
	ROUGHNESS = mix(0.55, 0.95, moss);
	float line = 1.0 - smoothstep(0.0, 0.035, edge);
	EMISSION = vec3(1.0, 0.78, 0.4) * line * grid_glow * inside * 0.45;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((fine - 0.5) * 0.35, 0.0, (n - 0.5) * 0.35, 0.0)).xyz);
}
