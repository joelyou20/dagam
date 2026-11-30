shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D sprite : source_color, filter_nearest, repeat_disable;
void fragment() {
    float radius = length(UV - vec2(0.5));
    if (radius > 0.5) { discard; }
    vec4 art = texture(sprite, (UV - vec2(0.5)) * 1.35 + vec2(0.5));
    ALBEDO = radius > 0.43 ? vec3(0.88, 0.73, 0.39) : mix(vec3(0.10, 0.16, 0.15), art.rgb, art.a);
    ALPHA = 1.0;
}
