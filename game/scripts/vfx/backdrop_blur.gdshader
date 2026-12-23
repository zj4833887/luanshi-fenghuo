shader_type canvas_item;

// Cheap aerial perspective for the parallax plates. Blurring and desaturating
// the far/mid layers is what makes a flat painted panorama read as depth: the
// eye gets a sharp play field and a soft, cool background behind it.
uniform float blur_radius : hint_range(0.0, 12.0) = 2.0;
uniform float desaturate : hint_range(0.0, 1.0) = 0.2;
uniform vec4 aerial_tint : source_color = vec4(0.94, 0.96, 1.0, 1.0);
uniform float aerial_strength : hint_range(0.0, 1.0) = 0.0;
// The near plate is painted down past the walk line and ends on a hard dark
// row, which reads as a ruled seam once the tiled ground takes over. Fading
// the plate out below `ground_fade_start` lets the tile blend through instead.
uniform float ground_fade_start : hint_range(0.0, 1.0) = 1.0;
uniform float ground_fade_end : hint_range(0.0, 1.0) = 1.0;

void fragment() {
    vec4 col = texture(TEXTURE, UV);
    if (blur_radius > 0.01) {
        vec2 px = TEXTURE_PIXEL_SIZE * blur_radius;
        // Blur has to be alpha-weighted. These plates are mostly transparent
        // above their top edge, and transparent texels carry RGB 0; averaging
        // them in unweighted drags the whole fringe toward black and leaves a
        // hard dark rule exactly where the plate starts. Accumulating
        // colour*alpha and dividing by the accumulated alpha keeps the fringe
        // the same colour as the plate, so the top edge has no line.
        vec4 acc = col * 0.28;
        acc += texture(TEXTURE, UV + vec2(px.x, 0.0)) * 0.12;
        acc += texture(TEXTURE, UV - vec2(px.x, 0.0)) * 0.12;
        acc += texture(TEXTURE, UV + vec2(0.0, px.y)) * 0.12;
        acc += texture(TEXTURE, UV - vec2(0.0, px.y)) * 0.12;
        acc += texture(TEXTURE, UV + px * 0.7) * 0.06;
        acc += texture(TEXTURE, UV - px * 0.7) * 0.06;
        acc += texture(TEXTURE, UV + vec2(px.x, -px.y) * 0.7) * 0.06;
        acc += texture(TEXTURE, UV + vec2(-px.x, px.y) * 0.7) * 0.06;
        float a = max(acc.a, 0.0001);
        col = vec4(acc.rgb / a, acc.a);
    }
    float luma = dot(col.rgb, vec3(0.299, 0.587, 0.114));
    col.rgb = mix(col.rgb, vec3(luma), desaturate);
    if (aerial_strength > 0.001) {
        col.rgb = mix(col.rgb, col.rgb * aerial_tint.rgb, aerial_strength);
    }
    if (UV.y > ground_fade_start) {
        float span = max(ground_fade_end - ground_fade_start, 0.0001);
        col.a *= 1.0 - clamp((UV.y - ground_fade_start) / span, 0.0, 1.0);
    }
    COLOR = col;
}
