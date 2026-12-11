shader_type spatial;
// Terreno del lotto: prato procedurale, e ogni quadrante (cella) può essere dipinto
// con un pavimento (parquet, piastrelle...) o un terreno (terra, ghiaia...).
// La mappa delle celle è una texture: R = tipo (0 prato, 1..31 pavimento+1, 32.. terreno).
// Griglia opzionale per le modalità Compra e Costruisci.

uniform vec3 grass_a : source_color = vec3(0.20, 0.42, 0.14);
uniform vec3 grass_b : source_color = vec3(0.31, 0.54, 0.20);
uniform vec2 lot_size = vec2(24.0, 20.0);
uniform bool show_grid = false;
uniform sampler2D cell_map : filter_nearest, repeat_disable;
// colori dei pavimenti (già lineari) e stile: 0 parquet, 1 piastrelle, 2 moquette, 3 cotto, 4 marmo
uniform vec3 floor_a[12];
uniform vec3 floor_b[12];
uniform int floor_style[12];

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

vec3 grass(vec2 p) {
	float n = noise(p * 0.9) * 0.55 + noise(p * 4.0) * 0.3 + noise(p * 17.0) * 0.15;
	return mix(grass_a, grass_b, n);
}

// linea di fuga (fuga tra piastrelle o tra assi): 1 sul bordo
float seam(float x, float w) {
	float d = abs(fract(x) - 0.5);
	return smoothstep(0.5 - w, 0.5 - w * 0.4, d);
}

vec3 floor_col(int i, vec2 p, vec2 cell, out float rough) {
	vec3 a = floor_a[i];
	vec3 b = floor_b[i];
	bool odd = int(mod(cell.x + cell.y, 2.0)) == 1;
	vec3 base = odd ? b : a;
	int st = floor_style[i];
	rough = 0.8;
	if (st == 0) {
		// parquet: assi lunghe sfalsate, venature
		float row = floor(p.y * 5.0);
		float off = hash(vec2(row, 3.0)) * 2.0;
		float plank = floor(p.x * 1.25 + off);
		vec3 c = mix(a, b, hash(vec2(plank, row)));
		c *= 0.92 + 0.12 * noise(vec2(p.x * 2.0, p.y * 40.0));
		float s = max(seam(p.y * 5.0, 0.05), seam(p.x * 1.25 + off, 0.012));
		rough = 0.6;
		return mix(c, c * 0.55, s);
	} else if (st == 1) {
		// piastrelle: due per lato, fughe chiare
		float s = max(seam(p.x * 2.0, 0.035), seam(p.y * 2.0, 0.035));
		vec3 c = mix(a, b, step(0.5, hash(floor(p * 2.0))) * 0.6) * (0.97 + 0.05 * noise(p * 9.0));
		rough = 0.35;
		return mix(c, vec3(0.75), s * 0.8);
	} else if (st == 2) {
		// moquette: morbida, punteggiata
		float n = noise(p * 60.0) * 0.6 + noise(p * 13.0) * 0.4;
		rough = 1.0;
		return mix(a, b, n) * (0.93 + 0.1 * n);
	} else if (st == 3) {
		// cotto: mattonelle rettangolari sfalsate
		float row = floor(p.y * 3.0);
		float x = p.x * 1.5 + mod(row, 2.0) * 0.5;
		float s = max(seam(p.y * 3.0, 0.05), seam(x, 0.035));
		vec3 c = mix(a, b, hash(vec2(floor(x), row))) * (0.92 + 0.12 * noise(p * 7.0));
		rough = 0.85;
		return mix(c, vec3(0.62, 0.55, 0.48), s);
	} else if (st == 4) {
		// marmo: lastre grandi con venature
		float v = abs(sin((p.x + p.y) * 2.5 + noise(p * 2.2) * 5.0));
		vec3 c = mix(a, b, smoothstep(0.75, 1.0, v) * 0.8 + 0.2 * noise(p * 3.0));
		float s = max(seam(p.x, 0.01), seam(p.y, 0.01));
		rough = 0.2;
		return mix(c, c * 0.8, s);
	}
	return base;
}

vec3 terrain_col(int t, vec2 p, out float rough) {
	rough = 0.95;
	if (t == 1) {
		// terra battuta
		float n = noise(p * 3.0) * 0.6 + noise(p * 19.0) * 0.4;
		return mix(vec3(0.24, 0.15, 0.08), vec3(0.36, 0.24, 0.13), n);
	} else if (t == 2) {
		// ghiaia: sassolini chiari e scuri
		float h = hash(floor(p * 28.0));
		float n = noise(p * 6.0);
		return mix(vec3(0.33, 0.32, 0.3), vec3(0.62, 0.6, 0.56), h * 0.7 + n * 0.3);
	} else if (t == 3) {
		// sabbia
		float n = noise(p * 5.0) * 0.5 + noise(p * 40.0) * 0.5;
		return mix(vec3(0.66, 0.55, 0.34), vec3(0.8, 0.7, 0.47), n);
	} else if (t == 4) {
		// lastricato: pietre squadrate sfalsate, fughe di terra
		float row = floor(p.y * 2.0);
		float x = p.x * 2.0 + mod(row, 2.0) * 0.5;
		float s = max(seam(p.y * 2.0, 0.06), seam(x, 0.06));
		vec3 c = mix(vec3(0.38, 0.37, 0.35), vec3(0.55, 0.53, 0.5), hash(vec2(floor(x), row))) * (0.9 + 0.15 * noise(p * 8.0));
		rough = 0.85;
		return mix(c, vec3(0.2, 0.16, 0.12), s);
	} else if (t == 5) {
		// prato fiorito: puntini bianchi, gialli e viola
		vec3 g = grass(p) * 1.05;
		vec2 q = p * 9.0;
		vec2 id = floor(q);
		float h = hash(id);
		vec2 c = fract(q) - 0.5 - (vec2(hash(id + 7.0), hash(id + 13.0)) - 0.5) * 0.5;
		if (h > 0.62 && length(c) < 0.13) {
			float k = hash(id + 3.0);
			return k < 0.4 ? vec3(0.95, 0.95, 0.9) : (k < 0.75 ? vec3(0.95, 0.8, 0.2) : vec3(0.6, 0.35, 0.8));
		}
		return g;
	}
	return grass(p);
}

void fragment() {
	vec2 p = world_pos.xz;
	vec3 c = grass(p);
	float rough = 0.95;
	bool inside = p.x > 0.0 && p.y > 0.0 && p.x < lot_size.x && p.y < lot_size.y;
	if (inside) {
		vec2 cell = floor(p);
		int k = int(texelFetch(cell_map, ivec2(cell), 0).r * 255.0 + 0.5);
		if (k >= 1 && k < 32) {
			c = floor_col(k - 1, p, cell, rough);
		} else if (k >= 32) {
			c = terrain_col(k - 32, p, rough);
		}
	} else {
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
	ROUGHNESS = rough;
}
