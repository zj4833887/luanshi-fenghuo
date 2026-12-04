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

    vec2 centered = SCREEN_UV - vec2(0.5);
    float vignette = 1.0 - smoothstep(0.28, 0.78, length(centered));
    col *= mix(1.0, vignette, vignette_strength);

    float noise = hash(SCREEN_UV * vec2(1920.0, 1080.0) + vec2(TIME * 41.0, TIME * 23.0));
    col += (noise - 0.5) * grain_strength;

    if (pulse > 0.001) {
        float edge = smoothstep(0.22, 0.74, length(centered));
        col = mix(col, vec3(0.52, 0.035, 0.025), edge * pulse);
    }
    COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
