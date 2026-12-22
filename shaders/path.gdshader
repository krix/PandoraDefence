shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled;
// Glowing ribbon with arrows running along the way of the foes.
uniform vec4 color : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform float strength = 1.0;

void fragment() {
	float side = abs(UV.y - 0.5) * 2.0;
	float flow = fract(UV.x * 0.9 - TIME * 0.55 + side * 0.28);
	float arrow = smoothstep(0.0, 0.08, flow) * smoothstep(0.34, 0.12, flow);
	float rim = smoothstep(0.72, 0.9, side) * smoothstep(1.0, 0.92, side);
	float body = arrow * smoothstep(0.8, 0.6, side) * 0.55 + rim * 0.35 + 0.05 * (1.0 - side);
	ALBEDO = color.rgb * body * strength;
}
