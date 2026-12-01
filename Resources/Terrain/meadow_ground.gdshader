shader_type spatial;
render_mode unshaded;
uniform sampler2D terrain_tiles : source_color, filter_nearest, repeat_disable;
uniform sampler2D terrain_variants : source_color, filter_nearest, repeat_disable;
uniform float cell_size = 0.25;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

int terrain_at(vec2 point) {
	point *= 2.0;
	bool main_path = abs(point.x) <= 0.5;
	bool market_path = point.x >= -3.5 && point.x <= 0.0 && point.y >= 1.0 && point.y <= 1.5;
	bool clearing = point.x >= 0.0 && point.x <= 2.0 && point.y >= -3.0 && point.y <= -1.5;
	bool stone_garden = point.x >= 5.0 && point.x <= 8.0 && point.y >= 1.0 && point.y <= 4.0;
	return stone_garden ? 3 : (main_path || market_path || clearing ? 1 : 0);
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
	int low = min(min(a, b), min(c, d));
	int family_index = terrain == 3 && low == 1 ? 4 : (terrain == 4 && low == 1 ? 5 : terrain - 1);
	int index = terrain == 0 ? 0 : family_index * 16 + mask;
	vec2 atlas_cell = vec2(float(index % 8), float(index / 8));
	vec2 local_uv = (vec2(0.5) + fract(grid) * 127.0) / 128.0;
	vec3 base = texture(terrain_tiles, (atlas_cell + local_uv) / vec2(8.0, 12.0)).rgb;
	float variant = mod(abs(cell.x * 13.0 + cell.y * 7.0), 4.0);
	vec2 pixel_uv = (floor(fract(grid) * 32.0) + 0.5) / 32.0;
	float top = mix(float(mask & 1), float((mask >> 1) & 1), pixel_uv.x);
	float bottom = mix(float((mask >> 2) & 1), float((mask >> 3) & 1), pixel_uv.x);
	float weight = smoothstep(0.30, 0.70, mix(top, bottom, pixel_uv.y));
	float family = terrain == 0 ? 0.0 : weight;
	vec3 grass_detail = texture(terrain_variants, (vec2(variant, 0.0) + pixel_uv) / vec2(4.0, 3.0)).rgb;
	vec3 dirt_detail = texture(terrain_variants, (vec2(variant, 1.0) + pixel_uv) / vec2(4.0, 3.0)).rgb;
	vec3 detail = mix(grass_detail, dirt_detail, family);
	float edge = min(min(pixel_uv.x, 1.0 - pixel_uv.x), min(pixel_uv.y, 1.0 - pixel_uv.y));
	ALBEDO = mix(base, detail, smoothstep(0.08, 0.22, edge) * (terrain <= 1 ? 0.22 : 0.0)) * vec3(0.88, 0.91, 0.88);
	ROUGHNESS = 1.0;
}
