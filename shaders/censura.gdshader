shader_type spatial;
// Censura "alla The Sims": un riquadro di pixel grossi che segue il Sim e
// ripete, sgranato, quello che c'è dietro. Sempre rivolto verso la telecamera.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float block = 16.0;

void vertex() {
	// billboard
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 px = block / VIEWPORT_SIZE;
	vec2 uv = (floor(SCREEN_UV / px) + 0.5) * px;
	vec3 c = texture(screen, uv).rgb;
	// leggera tinta della pelle e bordo dei blocchi, come un mosaico
	vec2 f = fract(SCREEN_UV / px);
	float edge = step(0.92, max(f.x, f.y));
	ALBEDO = mix(c, c * 0.8, edge);
}
