shader_type sky;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

void sky() {
	float up = EYEDIR.y;
	vec2 p = EYEDIR.xz / (abs(up) + 0.16);
	float a = texture(noise_tex, p * 0.09).r;
	float b = texture(noise_tex, p * 0.23 + a * 0.3).r;
	float cloud = smoothstep(0.25, 0.8, a * 0.65 + b * 0.45);
	vec3 low = mix(vec3(0.95, 0.44, 0.16), vec3(0.16, 0.20, 0.27), smoothstep(-0.35, 0.65, dot(normalize(EYEDIR.xz + 1e-4), normalize(vec2(-0.8, 0.5))) * -0.5 + 0.35));
	vec3 high = mix(vec3(0.030, 0.045, 0.075), vec3(0.21, 0.25, 0.32), cloud);
	COLOR = mix(low * mix(0.5, 1.2, cloud), high, smoothstep(0.02, 0.38, up)) * 0.9;
}
