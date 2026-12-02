shader_type spatial;
// Pozzanghera: trasparente e tirata verso la telecamera, così non sfarfalla col pavimento.
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform vec4 albedo : source_color = vec4(0.93, 0.82, 0.25, 0.8);
uniform float depth_pull = 0.009;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz *= 1.0 - depth_pull;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	ALBEDO = albedo.rgb;
	ALPHA = albedo.a;
	ROUGHNESS = 0.05;
	SPECULAR = 0.9;
}
