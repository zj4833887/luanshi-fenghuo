shader_type canvas_item;

// Cheap full-screen grade: warm lift, gentle contrast/saturation, edge vignette
// and animated film grain. Runs once per rendered frame on a ColorRect.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 warm_tint = vec3(1.015, 1.0, 0.975);
uniform float saturation : hint_range(0.0, 2.0) = 1.05;
uniform float contrast : hint_range(0.5, 2.0) = 1.06;
uniform float vignette_strength : hint_range(0.0, 1.5) = 0.34;
uniform float grain_strength : hint_range(0.0, 0.2) = 0.018;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float aberration : hint_range(0.0, 0.02) = 0.0;
// Vertical value structure. A flat sepia plate has the same brightness at the
// sky, the walk line and the floor, which is why the frame read as a washed
// poster. Darkening the top and bottom thirds while keeping the fight lane lit
// gives the eye a subject without touching the painted art itself.
uniform float sky_darken : hint_range(0.0, 0.8) = 0.30;
uniform float floor_darken : hint_range(0.0, 0.8) = 0.34;
uniform float band_lift : hint_range(0.0, 0.4) = 0.06;
uniform float band_center : hint_range(0.0, 1.0) = 0.62;
uniform float band_width : hint_range(0.05, 0.6) = 0.26;
// Shadow lift (black point raise). The night plates have large areas that sit
// at 2-6% luma, so silhouettes and props disappear into a void. Lifting the
// floor a few percent recovers that structure without touching highlights.
uniform float shadow_lift : hint_range(0.0, 0.25) = 0.0;
uniform vec3 shadow_lift_tint = vec3(0.55, 0.62, 0.78);

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
    vec3 col = texture(screen_texture, SCREEN_UV).rgb;
    if (aberration > 0.0001) {
        vec2 fringe = (SCREEN_UV - vec2(0.5)) * aberration;
        col.r = texture(screen_texture, SCREEN_UV + fringe).r;
        col.b = texture(screen_texture, SCREEN_UV - fringe).b;
    }
    col *= warm_tint;
    col = (col - 0.5) * contrast + 0.5;
    float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
    col = mix(vec3(luma), col, saturation);
    // Teal-orange split tone: shadows lean cool, highlights stay warm. This is
    // what keeps a sepia battlefield from reading as one flat colour wash.
    float shadow_mask = 1.0 - smoothstep(0.06, 0.58, luma);
    col *= mix(vec3(1.0), vec3(0.93, 0.985, 1.05), shadow_mask * 0.7);

    // Value structure: darken sky and floor, keep a lit band on the fight lane.
    // The darkening has to be luma-aware: the night plates already sit near
    // black, and multiplying them again turns the whole chapter into a void.
    // Bright plates (dusk camp, river) get the full scrim; dark plates are
    // protected so their silhouettes survive.
    // Every one of these curves used to start or stop at a hard SCREEN_UV.y
    // breakpoint, and the slope change at that row drew a visible horizontal
    // line straight across the frame (most obvious over the flat sky plate).
    // smoothstep already has zero slope at both ends, so widening the ramps and
    // squaring them keeps the same value structure without a seam.
    float protect = smoothstep(0.04, 0.42, luma);
    float sky_fall = 1.0 - smoothstep(0.0, 0.62, SCREEN_UV.y);
    float floor_fall = smoothstep(0.50, 1.10, SCREEN_UV.y);
    col *= 1.0 - sky_fall * sky_darken * protect;
    col *= 1.0 - floor_fall * floor_darken * mix(0.45, 1.0, protect);
    float band = 1.0 - smoothstep(0.0, band_width * 1.8, abs(SCREEN_UV.y - band_center));
    band *= band;
    col *= 1.0 + band * band_lift;

    if (shadow_lift > 0.0001) {
        // Screen-blend a cool floor into the shadows: additive on dark pixels,
        // nearly no-op on highlights, so the sky and torches keep their punch.
        vec3 lifted = shadow_lift_tint * shadow_lift;
        col = 1.0 - (1.0 - clamp(col, 0.0, 1.0)) * (1.0 - lifted);
    }

    vec2 centered = SCREEN_UV - vec2(0.5);
    // The vignette is radial, but with an aspect-uncorrected length its
    // iso-lines cut the frame nearly horizontally near the top and bottom,
    // which reads as another seam. Correcting for aspect keeps it round.
    vec2 aspect = vec2(centered.x * 1.7778, centered.y);
    float vignette = 1.0 - smoothstep(0.34, 0.95, length(aspect));
    col *= mix(1.0, vignette, vignette_strength);

    float noise = hash(SCREEN_UV * vec2(1920.0, 1080.0) + vec2(TIME * 41.0, TIME * 23.0));
    col += (noise - 0.5) * grain_strength;

    if (pulse > 0.001) {
        float edge = smoothstep(0.22, 0.74, length(centered));
        col = mix(col, vec3(0.52, 0.035, 0.025), edge * pulse);
    }
    COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
