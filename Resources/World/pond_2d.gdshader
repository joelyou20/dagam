shader_type canvas_item;
render_mode unshaded;
uniform vec2 radius = vec2(80.0, 48.0);
uniform vec4 shallow_color : source_color = vec4(0.24, 0.57, 0.58, 1.0);
uniform vec4 deep_color : source_color = vec4(0.09, 0.28, 0.38, 1.0);
varying vec2 local_point;
void vertex() { local_point = VERTEX; }
void fragment() {
	vec2 p = floor(local_point) / radius;
	float depth = clamp(1.0 - length(p) * 0.7, 0.0, 1.0);
	vec3 water = mix(shallow_color.rgb, deep_color.rgb, depth);
	float wave = sin(floor(local_point.y / 3.0) * 2.0 + TIME * 0.8 + p.x * 4.0);
	water += step(0.96, wave) * 0.035;
	for (int i = 0; i < 5; i++) {
		float n = float(i);
		vec2 center = vec2(sin(TIME * (0.12 + n * 0.014) + n * 3.1) * 0.58,
			cos(TIME * 0.09 + n * 2.3) * 0.5);
		vec2 fish = (p - center) / vec2(0.10, 0.035);
		water *= 1.0 - (1.0 - smoothstep(0.5, 1.0, length(fish))) * 0.28;
	}
	COLOR = vec4(water, 1.0);
}
