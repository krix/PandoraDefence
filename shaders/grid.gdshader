shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Golden lines between the cells; they fade in while a building is chosen.
uniform vec2 grid_size = vec2(17.0, 10.0);
uniform float grid_glow = 0.0;

void fragment() {
	vec2 g = UV * grid_size;
	vec2 f = abs(fract(g) - 0.5);
	float line = smoothstep(0.455, 0.49, max(f.x, f.y));
	ALBEDO = vec3(1.0, 0.68, 0.28) * line * grid_glow * 0.5;
}
