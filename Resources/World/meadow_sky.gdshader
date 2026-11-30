shader_type sky;

float cloud_noise(vec2 p) {
	return sin(p.x * 1.7 + sin(p.y * 1.3)) * sin(p.y * 2.1 + cos(p.x * 0.8)) * 0.5 + 0.5;
}

void sky() {
	float height = max(EYEDIR.y, 0.0);
	vec3 horizon = vec3(0.82, 0.88, 0.85);
	vec3 zenith = vec3(0.20, 0.48, 0.73);
	vec3 color = mix(horizon, zenith, pow(height, 0.55));
	vec2 p = EYEDIR.xz / (height + 0.25) * 3.0 + vec2(TIME * 0.008, 0.0);
	float clouds = cloud_noise(p) * 0.7 + cloud_noise(p * 2.9) * 0.3;
	clouds = smoothstep(0.56, 0.77, clouds) * smoothstep(0.0, 0.16, height);
	color = mix(color, vec3(0.97, 0.96, 0.90), clouds * 0.75);
	float sun = pow(max(dot(EYEDIR, normalize(vec3(-0.3, 0.65, -0.5))), 0.0), 450.0);
	COLOR = color + vec3(1.0, 0.83, 0.55) * sun * 0.7;
}
