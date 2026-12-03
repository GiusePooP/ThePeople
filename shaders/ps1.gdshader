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
uniform bool world_uv = false;   // texture in coordinate del mondo: muri e aperture hanno la stessa grana
uniform float world_uv_scale = 2.0;

// Specchi: la telecamera del riflesso scarta tutto ciò che sta dietro il vetro.
// Ogni specchio occupa uno slot: posizione della sua telecamera (w=1 se attivo) e piano.
global uniform vec4 mirror_cam0;
global uniform vec4 mirror_plane0;
global uniform vec4 mirror_cam1;
global uniform vec4 mirror_plane1;
global uniform vec4 mirror_cam2;
global uniform vec4 mirror_plane2;
global uniform vec4 mirror_cam3;
global uniform vec4 mirror_plane3;

bool behind_mirror(vec3 cam, vec3 p, vec4 mc, vec4 pl) {
	return mc.w > 0.5 && distance(cam, mc.xyz) < 0.02 && dot(pl.xyz, p) < pl.w;
}

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	// POSITION va scritto sempre: se lo si scrive solo in un ramo dell'if,
	// con il tremolio spento i vertici finiscono fuori schermo e i modelli spariscono.
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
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
	vec3 cw = CAMERA_POSITION_WORLD;
	if (behind_mirror(cw, wpos, mirror_cam0, mirror_plane0) || behind_mirror(cw, wpos, mirror_cam1, mirror_plane1)
			|| behind_mirror(cw, wpos, mirror_cam2, mirror_plane2) || behind_mirror(cw, wpos, mirror_cam3, mirror_plane3)) {
		discard;
	}
	vec4 c = albedo;
	if (use_tex) {
		vec2 uv = UV;
		if (world_uv) {
			vec3 n = abs(wnorm);
			if (n.y > 0.5) {
				uv = wpos.xz;
			} else if (n.x > n.z) {
				uv = vec2(wpos.z, -wpos.y);
			} else {
				uv = vec2(wpos.x, -wpos.y);
			}
			uv *= world_uv_scale;
		}
		c *= texture(tex, uv);
	}
	if (use_vertex_color) {
		c *= COLOR;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 0.92;
	EMISSION = c.rgb * emission;
}
