shader_type spatial;
// Tela del cavalletto: il quadro compare a chiazze man mano che il Sim dipinge.

uniform sampler2D tex : source_color, filter_nearest;
uniform float progress = 0.0;
uniform vec3 blank : source_color = vec3(0.93, 0.91, 0.85);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec3 img = texture(tex, UV).rgb;
	float n = noise(UV * vec2(6.0, 4.5)) * 0.55 + noise(UV * vec2(19.0, 14.0)) * 0.3 + noise(UV * vec2(53.0, 41.0)) * 0.15;
	float k = clamp(progress * 1.25 - 0.1, 0.0, 1.0);
	float reveal = 1.0 - smoothstep(k - 0.04, k + 0.04, 1.0 - n);
	if (progress >= 0.999) { reveal = 1.0; }
	if (progress <= 0.0) { reveal = 0.0; }
	// bozza a matita sotto il colore, appena si inizia
	float lum = dot(img, vec3(0.33));
	vec3 sketch = mix(blank, vec3(lum * 0.6 + 0.3), progress > 0.0 ? 0.28 : 0.0);
	ALBEDO = mix(sketch, img, reveal);
	ROUGHNESS = 0.9;
}
