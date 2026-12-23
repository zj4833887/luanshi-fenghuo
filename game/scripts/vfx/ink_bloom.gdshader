shader_type canvas_item;

// Thickens the ink stroke into a solid crescent so the swing has body. A blur
// would only smear the splatter dots into noise, so this dilates instead.
uniform vec4 tint : source_color = vec4(1.0, 0.60, 0.22, 1.0);
uniform float radius_px : hint_range(1.0, 32.0) = 5.0;
uniform float gain : hint_range(0.0, 3.0) = 1.0;
uniform float softness : hint_range(0.0, 1.0) = 0.35;

void fragment() {
    vec2 r = TEXTURE_PIXEL_SIZE * radius_px;
    float acc = texture(TEXTURE, UV).a;
    acc = max(acc, texture(TEXTURE, UV + vec2(r.x, 0.0)).a);
    acc = max(acc, texture(TEXTURE, UV - vec2(r.x, 0.0)).a);
    acc = max(acc, texture(TEXTURE, UV + vec2(0.0, r.y)).a);
    acc = max(acc, texture(TEXTURE, UV - vec2(0.0, r.y)).a);
    acc = max(acc, texture(TEXTURE, UV + vec2(r.x, r.y) * 0.72).a);
    acc = max(acc, texture(TEXTURE, UV - vec2(r.x, r.y) * 0.72).a);
    acc = max(acc, texture(TEXTURE, UV + vec2(r.x, -r.y) * 0.72).a);
    acc = max(acc, texture(TEXTURE, UV + vec2(-r.x, r.y) * 0.72).a);
    float alpha = smoothstep(0.0, max(softness, 0.01), acc) * gain;
    if (alpha <= 0.004) {
        discard;
    }
    COLOR = vec4(tint.rgb, clamp(alpha, 0.0, 1.0) * 0.7);
}
