shader_type canvas_item;

// The slash strips are black ink on transparent. Painted straight onto a dark
// battlefield they disappear. This remaps the ink density into a hot core with
// a warm rim so the swing reads instantly, the way a lit blade would.
uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.86, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.62, 0.24, 1.0);
uniform float core_threshold : hint_range(0.0, 1.0) = 0.22;
uniform float intensity : hint_range(0.0, 3.0) = 1.0;
uniform float alpha_power : hint_range(0.2, 2.0) = 0.45;

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    float coverage = tex.a;
    if (coverage <= 0.004) {
        discard;
    }
    // Denser strokes glow hotter, thin tails keep the warm rim colour.
    float hot = smoothstep(core_threshold, 1.0, coverage);
    vec3 color = mix(rim_color.rgb, core_color.rgb, hot);
    // Ink strokes are anti-aliased and rarely above 40% coverage, so a linear
    // alpha would leave the whole swing almost invisible.
    float alpha = pow(coverage, alpha_power) * intensity;
    COLOR = vec4(color, clamp(alpha, 0.0, 1.0));
}
