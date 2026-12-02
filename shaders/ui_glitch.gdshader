shader_type canvas_item;
// Glitch per l'interfaccia: tremolio, bande strappate, colori corrotti, linee di scansione.
// strength 0 = normale, 1 = pieno.

uniform float strength = 0.0;
uniform float seed = 0.0;

float h(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

void vertex() {
	float t = floor(TIME * 22.0);
	float k = step(0.55, h(t)) * strength;
	VERTEX.x += (h(t + 1.3) - 0.5) * 10.0 * k;
	VERTEX.y += (h(t + 4.1) - 0.5) * 3.0 * k;
}

void fragment() {
	vec4 c = COLOR;
	float t = floor(TIME * 18.0);
	float band = floor(FRAGCOORD.y / 3.0);
	float n = h(band * 0.37 + t);
	// bande strappate: spariscono o cambiano colore
	if (n > 1.0 - 0.22 * strength) {
		c.a *= step(0.5, h(band + t * 3.0));
		c.rgb = mix(c.rgb, vec3(0.95, 0.1, 0.25), 0.7);
	} else if (n < 0.12 * strength) {
		c.rgb = vec3(c.b, c.r, c.g) * 1.3;
	}
	// righe di scansione e rumore
	c.rgb *= 1.0 - 0.3 * strength * step(0.5, fract(FRAGCOORD.y * 0.5));
	c.rgb += (h(FRAGCOORD.x * 0.13 + FRAGCOORD.y * 0.71 + t) - 0.5) * 0.35 * strength;
	COLOR = c;
}
