shader_type canvas_item;
// Righe da tubo catodico, grana e vignettatura per i menù.
void fragment() {
	float line = step(0.5, fract(FRAGCOORD.y * 0.5));
	float n = fract(sin(dot(floor(FRAGCOORD.xy / 3.0) + floor(TIME * 12.0), vec2(12.9898, 78.233))) * 43758.5453);
	vec2 d = SCREEN_UV - 0.5;
	float vig = dot(d, d) * 1.3;
	COLOR = vec4(0.0, 0.0, 0.0, line * 0.18 + vig * 0.5 + (n - 0.5) * 0.05);
}
