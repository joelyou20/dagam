shader_type spatial;
render_mode unshaded;
uniform sampler2D variants : source_color, filter_nearest, repeat_disable;
uniform float cell_size = 0.25;
varying vec3 world_position;
varying vec3 world_normal;
void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
    float horizontal = abs(world_normal.x) > 0.5 ? world_position.z : world_position.x;
    float tile = floor(horizontal / cell_size);
    float variation = mod(abs(tile * 7.0), 4.0);
    vec2 uv = fract(vec2(horizontal, -world_position.y) / cell_size);
    uv = (floor(uv * 32.0) + 0.5) / 32.0;
    ALBEDO = texture(variants, (vec2(variation, 2.0) + uv) / vec2(4.0, 3.0)).rgb;
}
