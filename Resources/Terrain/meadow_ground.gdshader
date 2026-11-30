shader_type spatial;
uniform sampler2D terrain_tiles : source_color, filter_linear_mipmap, repeat_disable;
uniform float cell_size = 0.25;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

int terrain_at(vec2 point) {
	point *= 2.0;
	if (distance((point - vec2(4.0, -0.25)) * vec2(0.9, 1.2), vec2(0.0)) < 1.15) {
		return 2;
	}
	bool main_path = abs(point.x) <= 0.5;
	bool market_path = point.x >= -3.5 && point.x <= 0.0 && point.y >= 1.0 && point.y <= 1.5;
	bool clearing = point.x >= 0.0 && point.x <= 2.0 && point.y >= -3.0 && point.y <= -1.5;
	return main_path || market_path || clearing ? 1 : 0;
}

void fragment() {
	vec2 grid = world_position.xz / cell_size;
	vec2 cell = floor(grid);
	int a = terrain_at(cell * cell_size);
	int b = terrain_at((cell + vec2(1.0, 0.0)) * cell_size);
	int c = terrain_at((cell + vec2(0.0, 1.0)) * cell_size);
	int d = terrain_at((cell + vec2(1.0, 1.0)) * cell_size);
	int terrain = max(max(a, b), max(c, d));
	int mask = (a == terrain ? 1 : 0) | (b == terrain ? 2 : 0) | (c == terrain ? 4 : 0) | (d == terrain ? 8 : 0);
	int index = terrain == 0 ? 0 : (terrain - 1) * 16 + mask;
	vec2 atlas_cell = vec2(float(index % 8), float(index / 8));
	vec2 local_uv = (vec2(0.5) + fract(grid) * 127.0) / 128.0;
	vec3 detail = texture(terrain_tiles, (atlas_cell + local_uv) / 8.0).rgb;
	vec3 grass = vec3(0.26, 0.39, 0.15);
	vec3 earth = vec3(0.52, 0.39, 0.23);
	vec3 water = vec3(0.21, 0.39, 0.38);
	vec3 base = terrain == 0 ? grass : terrain == 1 ? earth : water;
	ALBEDO = mix(base, detail * base * 1.7, 0.28);
	ROUGHNESS = 1.0;
}
