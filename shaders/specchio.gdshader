shader_type spatial;
// Vetro dello specchio: mostra l'immagine della telecamera specchiata nel punto
// dello schermo in cui si trova (l'immagine è già rigirata dalla telecamera).
render_mode unshaded, cull_back;

uniform sampler2D reflection : source_color, filter_nearest;
uniform vec4 tint : source_color = vec4(0.86, 0.92, 0.97, 1.0);

void fragment() {
	vec3 c = texture(reflection, vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y)).rgb;
	ALBEDO = c * tint.rgb;
}
