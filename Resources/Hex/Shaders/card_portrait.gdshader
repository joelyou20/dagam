shader_type spatial;
render_mode unshaded;

uniform sampler2D card_art : filter_linear_mipmap_anisotropic;

uniform vec4 portrait_region = vec4(0.08, 0.17, 0.80, 0.38);

void fragment() {
    vec2 portrait_uv = UV;
    portrait_uv.x = portrait_region.x + portrait_uv.x * portrait_region.z;
    portrait_uv.y = portrait_region.y + portrait_uv.y * portrait_region.w;
    ALBEDO = texture(card_art, portrait_uv).rgb;
}
