shader_type spatial;
render_mode unshaded, cull_disabled;

void vertex() {
	VERTEX.y += sin(VERTEX.x * 22.0 + TIME * 1.1) * cos(VERTEX.z * 19.0 - TIME * 0.8) * 0.0015;
}

void fragment() {
	vec2 pixel_uv = floor(UV * vec2(64.0, 48.0)) / vec2(64.0, 48.0);
	vec2 p = pixel_uv * 2.0 - 1.0;
	float radius = length(p);
	float depth = smoothstep(0.0, 0.75, 1.0 - radius);
	vec3 color = mix(vec3(0.35, 0.58, 0.50), vec3(0.06, 0.29, 0.34), depth);
	float ripples = sin(UV.x * 85.0 + TIME * 0.8 + sin(UV.y * 35.0)) * sin(UV.y * 69.0 - TIME * 0.6);
	color += vec3(0.11, 0.19, 0.17) * smoothstep(0.78, 1.0, ripples) * 0.35;
	for (int i = 0; i < 5; i++) {
		float phase = TIME * (0.12 + float(i) * 0.013) + float(i) * 1.7;
		vec2 center = vec2(cos(phase), sin(phase)) * (0.19 + float(i) * 0.025);
		float heading = phase + 1.5708;
		vec2 d = pixel_uv - 0.5 - center;
		vec2 f = vec2(cos(heading) * d.x + sin(heading) * d.y, -sin(heading) * d.x + cos(heading) * d.y);
		float body = 1.0 - smoothstep(0.75, 1.2, length(f / vec2(0.029, 0.009)));
		float tail = (1.0 - smoothstep(0.0, 0.003, abs(f.y) - (-f.x - 0.019) * 0.5)) * step(-0.044, f.x) * step(f.x, -0.020);
		color = mix(color, vec3(0.035, 0.16, 0.19), max(body, tail) * depth * 0.6);
	}
	float shore = smoothstep(0.91, 0.99, radius) * (0.7 + 0.3 * sin(radius * 120.0 - TIME));
	color = mix(color, vec3(0.67, 0.78, 0.65), shore * 0.55);
	ALBEDO = floor(color * 24.0 + 0.5) / 24.0;
	ROUGHNESS = 0.17;
}
