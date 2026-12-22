shader_type canvas_item;
uniform vec4 color : source_color = vec4(0.6, 0.05, 0.05, 1.0);
uniform float strength = 0.0;

void fragment() {
	float d = length((UV - 0.5) * vec2(1.25, 1.35));
	COLOR = vec4(color.rgb, smoothstep(0.35, 0.95, d) * strength);
}
