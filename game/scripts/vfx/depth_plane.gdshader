shader_type canvas_item;

// Painted depth floor for the 2.5D lane.
//
// The parallax plates are a landscape vista: their dirt only covers the strip
// right at the horizon, and the sky plate is opaque above it. So a hero walking
// to the back lane stands on bare haze. This plane is drawn in front of the
// plates but behind every actor, and lays textured dirt across the whole
// walkable band.
//
// Both ends fade to zero alpha. A hard row anywhere reads as a pasted rectangle,
// which is exactly what the old flat wash did.

uniform sampler2D floor_tex : source_color, repeat_enable;
uniform vec4 dirt_tint : source_color = vec4(0.42, 0.30, 0.20, 1.0);
uniform vec4 haze_color : source_color = vec4(0.70, 0.65, 0.56, 1.0);
uniform float band_tiles_y = 3.0;
uniform float band_tiles_x = 2.0;
uniform float peak_alpha = 0.85;
uniform float haze_strength = 0.45;
// Horizontal feather as a fraction of the plane width. The camera can see past
// the room edge during transitions, and a square cut there reads as a decal.
uniform float edge_feather_x = 0.06;

void fragment() {
    float t = clamp(UV.y, 0.0, 1.0);

    // Perspective: one texel should cover far more screen at the back of the
    // lane than at the front, so compress V into the top of the texture and
    // stretch it toward the viewer. That gradient is what makes a flat quad
    // read as a receding plane instead of a decal.
    float persp = mix(0.10, 1.0, pow(t, 0.65));
    vec2 uv = vec2(UV.x * band_tiles_x, persp * band_tiles_y);
    vec3 dirt = texture(floor_tex, uv).rgb * dirt_tint.rgb;

    // Aerial perspective: wash the far end toward the sky so the plane has no
    // visible top edge where it meets the painted backdrop.
    float haze = haze_strength * (1.0 - smoothstep(0.0, 0.5, t));
    vec3 col = mix(haze_color.rgb, dirt, 1.0 - haze);

    // Feather both ends. The bottom blends into the tiled ground band that the
    // backdrop already draws below the walk line.
    float alpha = peak_alpha * smoothstep(0.0, 0.26, t) * (1.0 - smoothstep(0.86, 1.0, t));
    // Same for the left/right cut.
    float fx = smoothstep(0.0, edge_feather_x, UV.x) * (1.0 - smoothstep(1.0 - edge_feather_x, 1.0, UV.x));
    alpha *= fx;
    COLOR = vec4(col, alpha);
}
