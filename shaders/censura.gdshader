shader_type spatial;
// Censura "alla The Sims": un riquadro di pixel grossi che segue il Sim e
// ripete, sgranato, quello che c'è dietro. Sempre rivolto verso la telecamera,
// e spostato un po' verso di lei: altrimenti, stando "dentro" il corpo, il corpo
// stesso lo nascondeva.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float block = 16.0;
uniform float pull = 0.45;

void vertex() {
	vec4 center = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	// billboard in spazio vista: il quad resta grande quanto è, rivolto alla telecamera
	vec3 scl = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	VERTEX = center.xyz + vec3(VERTEX.x * scl.x, VERTEX.y * scl.y, 0.0);
	VERTEX.z += pull;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 px = block / VIEWPORT_SIZE;
	vec2 uv = (floor(SCREEN_UV / px) + 0.5) * px;
	vec3 c = texture(screen, uv).rgb;
	vec2 f = fract(SCREEN_UV / px);
	float edge = step(0.92, max(f.x, f.y));
	ALBEDO = mix(c, c * 0.8, edge);
}
