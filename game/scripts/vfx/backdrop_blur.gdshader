shader_type canvas_item;

// Cheap aerial perspective for the parallax plates. Blurring and desaturating
// the far/mid layers is what makes a flat painted panorama read as depth: the
// eye gets a sharp play field and a soft, cool background behind it.
uniform float blur_radius : hint_range(0.0, 12.0) = 2.0;
uniform float desaturate : hint_range(0.0, 1.0) = 0.2;
uniform vec4 aerial_tint : source_color = vec4(0.94, 0.96, 1.0, 1.0);
uniform float aerial_strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
    vec4 col = texture(TEXTURE, UV);
    if (blur_radius > 0.01) {
        vec2 px = TEXTURE_PIXEL_SIZE * blur_radius;
        vec3 acc = col.rgb * 0.28;
        acc += texture(TEXTURE, UV + vec2(px.x, 0.0)).rgb * 0.12;
        acc += texture(TEXTURE, UV - vec2(px.x, 0.0)).rgb * 0.12;
        acc += texture(TEXTURE, UV + vec2(0.0, px.y)).rgb * 0.12;
        acc += texture(TEXTURE, UV - vec2(0.0, px.y)).rgb * 0.12;
        acc += texture(TEXTURE, UV + px * 0.7).rgb * 0.06;
        acc += texture(TEXTURE, UV - px * 0.7).rgb * 0.06;
        acc += texture(TEXTURE, UV + vec2(px.x, -px.y) * 0.7).rgb * 0.06;
        acc += texture(TEXTURE, UV + vec2(-px.x, px.y) * 0.7).rgb * 0.06;
        col.rgb = acc;
    }
    float luma = dot(col.rgb, vec3(0.299, 0.587, 0.114));
    col.rgb = mix(col.rgb, vec3(luma), desaturate);
    if (aerial_strength > 0.001) {
        col.rgb = mix(col.rgb, col.rgb * aerial_tint.rgb, aerial_strength);
    }
    COLOR = col;
}
