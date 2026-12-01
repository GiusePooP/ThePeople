shader_type spatial;
// Prato procedurale del lotto, con griglia opzionale per le modalità Compra e Costruisci.

uniform vec3 grass_a : source_color = vec3(0.20, 0.42, 0.14);
uniform vec3 grass_b : source_color = vec3(0.31, 0.54, 0.20);
uniform vec2 lot_size = vec2(24.0, 20.0);
uniform bool show_grid = false;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float n = noise(p * 0.9) * 0.55 + noise(p * 4.0) * 0.3 + noise(p * 17.0) * 0.15;
	vec3 c = mix(grass_a, grass_b, n);
	bool inside = p.x > 0.0 && p.y > 0.0 && p.x < lot_size.x && p.y < lot_size.y;
	if (!inside) {
		c *= 0.86;
	}
	// bordo del lotto sempre visibile
	float edge = min(min(abs(p.x), abs(p.y)), min(abs(p.x - lot_size.x), abs(p.y - lot_size.y)));
	bool near_lot = p.x > -0.05 && p.y > -0.05 && p.x < lot_size.x + 0.05 && p.y < lot_size.y + 0.05;
	if (near_lot && edge < 0.04) {
		c = mix(c, vec3(1.0, 1.0, 0.85), 0.5);
	}
	if (show_grid && inside) {
		vec2 g = abs(fract(p) - 0.5);
		float line = smoothstep(0.465, 0.49, max(g.x, g.y));
		c = mix(c, vec3(1.0), line * 0.4);
	}
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
