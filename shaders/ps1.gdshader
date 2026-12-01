shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Materiale in stile PlayStation 1: vertici agganciati a una griglia a bassa
// risoluzione (il classico "tremolio"), texture senza filtro, colori per vertice.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform bool use_tex = false;
uniform bool use_vertex_color = false;
uniform vec2 uv_scale = vec2(1.0);
uniform float snap = 150.0;      // griglia dei vertici (più basso = più tremolio)
uniform float jitter = 1.0;      // 0 = disattivato
uniform float emission = 0.0;

void vertex() {
	// POSITION va scritto sempre: se lo si scrive solo in un ramo dell'if,
	// con il tremolio spento i vertici finiscono fuori schermo e i modelli spariscono.
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (jitter > 0.5) {
		vec2 ndc = clip.xy / clip.w;
		vec2 grid = vec2(snap * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, snap);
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
