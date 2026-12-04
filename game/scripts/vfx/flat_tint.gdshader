shader_type canvas_item;
render_mode unshaded;

// Flattens the sprite into a solid silhouette so impact flashes can blow
// out to pure white (or pure black for the hit-stop punch) instead of
// merely tinting the artwork.

uniform vec4 flat_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float use_texture_alpha = 1.0;

void fragment() {
	float tex_alpha = use_texture_alpha > 0.5 ? texture(TEXTURE, UV).a : 1.0;
	float alpha = tex_alpha * COLOR.a;
	if (alpha <= 0.001) {
		discard;
	}
	COLOR = vec4(flat_color.rgb, alpha * flat_color.a);
}
