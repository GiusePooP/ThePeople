shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Materiale in stile PlayStation 1: vertici agganciati a una griglia a bassa
// risoluzione (il classico "tremolio"), texture senza filtro, colori per vertice.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform bool use_tex = false;
uniform bool use_vertex_color = false;
uniform vec2 uv_scale = vec2(1.0);
uniform float snap_px = 3.0;     // i vertici si agganciano a una griglia di N pixel (= pixel del filtro PS1)
uniform float depth_pull = 0.0;  // avvicina il pezzo alla telecamera (frazione della distanza): pavimenti sopra il prato
uniform float jitter = 1.0;      // 0 = disattivato
uniform float emission = 0.0;

void vertex() {
	// POSITION va scritto sempre: se lo si scrive solo in un ramo dell'if,
	// con il tremolio spento i vertici finiscono fuori schermo e i modelli spariscono.
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// spostarsi lungo il raggio della telecamera cambia solo la profondità, non la
	// posizione sullo schermo: così il pavimento resta sempre sopra il prato
	view.xyz *= 1.0 - depth_pull;
	vec4 clip = PROJECTION_MATRIX * view;
	if (jitter > 0.5) {
		vec2 ndc = clip.xy / clip.w;
		vec2 grid = VIEWPORT_SIZE / (2.0 * max(snap_px, 1.0));
		ndc = floor(ndc * grid + 0.5) / grid;
		clip = vec4(ndc * clip.w, clip.z, clip.w);
	}
	POSITION = clip;
	UV = UV * uv_scale;
}

void fragment() {
	vec4 c = albedo;
	if (use_tex) {
		c *= texture(tex, UV);
	}
	if (use_vertex_color) {
		c *= COLOR;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 0.92;
	EMISSION = c.rgb * emission;
}
