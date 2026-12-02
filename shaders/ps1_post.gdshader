shader_type canvas_item;
// Filtro schermo PS1 (su un livello 2D sopra il mondo 3D e sotto l'interfaccia):
// risoluzione ridotta a pixel grossi, profondità di colore limitata,
// retinatura ordinata (Bayer 4x4) e leggera vignettatura.

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec2 res = vec2(480.0, 270.0);
uniform float levels = 28.0;
uniform float dither = 1.0;
uniform float vignette = 0.35;

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec2 px = floor(SCREEN_UV * res);
	vec2 uv = (px + 0.5) / res;
	vec4 src = texture(screen, uv);
	vec3 c = src.rgb;
	ivec2 p = ivec2(mod(px, 4.0));
	float b = (BAYER[p.y * 4 + p.x] / 16.0 - 0.5) * dither;
	c = floor(c * levels + b + 0.5) / levels;
	vec2 d = SCREEN_UV - 0.5;
	c *= 1.0 - dot(d, d) * vignette * 2.0;
	COLOR = vec4(clamp(c, 0.0, 1.0), src.a);   // conserva la trasparenza (anteprima del Sim nei menù)
}
