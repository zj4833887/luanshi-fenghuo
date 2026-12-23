shader_type canvas_item;
render_mode blend_mix;

// Shared actor shading pass.
//
// The painted backdrops are soft, low-contrast sepia; the actor strips are
// hard-edged painted figures. Without help the figures read as stickers.
// This shader adds three cheap things inside the existing sprite quad:
//   1. an inked contour on the silhouette (no extra quad, no expand pass),
//   2. a warm rim on the light-facing edge,
//   3. atmospheric haze that grows toward the back lane and a touch of
//      contact darkening toward the front lane.
// Everything is uniform-driven so gameplay code can key it off depth_offset.

uniform float outline_pixels : hint_range(0.0, 6.0) = 1.2;
uniform vec4 outline_color : source_color = vec4(0.055, 0.040, 0.030, 1.0);
// The actor strips already carry painted edges. A heavy ink contour plus a
// strong additive rim turned them into glowing stickers on the painted
// backdrop, so both stay subtle: they only separate the silhouette.
uniform float outline_strength : hint_range(0.0, 1.0) = 0.28;

uniform vec4 rim_color : source_color = vec4(1.0, 0.88, 0.66, 1.0);
uniform float rim_strength : hint_range(0.0, 1.5) = 0.12;
uniform vec2 rim_direction = vec2(-0.72, -0.69);

uniform float depth_shade : hint_range(-1.0, 1.0) = 0.0;
uniform vec4 haze_color : source_color = vec4(0.46, 0.50, 0.58, 1.0);
uniform float haze_max : hint_range(0.0, 0.6) = 0.24;
uniform float front_darken : hint_range(0.0, 0.4) = 0.10;
// Screen-lift the darkest pixels a touch. The painted figures are baked with
// deep self-shadows; without this they read as black cut-outs in dusk levels.
uniform float fill_lift : hint_range(0.0, 0.2) = 0.05;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float alpha = tex.a;
	vec3 col = tex.rgb;
	// The early-out has to be a branch, not a return: Godot's canvas shader
	// compiler rejects `return` inside fragment().
	if (alpha >= 0.01) {
		vec2 step_px = TEXTURE_PIXEL_SIZE * max(outline_pixels, 0.5);
		float a_left = texture(TEXTURE, UV - vec2(step_px.x, 0.0)).a;
		float a_right = texture(TEXTURE, UV + vec2(step_px.x, 0.0)).a;
		float a_up = texture(TEXTURE, UV - vec2(0.0, step_px.y)).a;
		float a_down = texture(TEXTURE, UV + vec2(0.0, step_px.y)).a;
		float neighbour_min = min(min(a_left, a_right), min(a_up, a_down));
		float edge = clamp((alpha - neighbour_min) * 2.6, 0.0, 1.0);
		edge = smoothstep(0.12, 0.85, edge);

		col = mix(col, outline_color.rgb, edge * outline_strength);

		vec2 rim_dir = normalize(rim_direction);
		float a_behind_rim = texture(TEXTURE, UV - rim_dir * step_px * 1.2).a;
		float rim = clamp((alpha - a_behind_rim) * 3.0, 0.0, 1.0) * (1.0 - a_behind_rim);
		col += rim_color.rgb * rim * rim_strength * 0.6;

		float back = clamp(-depth_shade, 0.0, 1.0);
		float front = clamp(depth_shade, 0.0, 1.0);
		col = 1.0 - (1.0 - clamp(col, 0.0, 1.0)) * (1.0 - fill_lift);
		col = mix(col, haze_color.rgb, back * haze_max);
		col *= 1.0 - front * front_darken;
	}
	COLOR = vec4(col, alpha);
}
