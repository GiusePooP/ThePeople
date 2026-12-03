shader_type spatial;
render_mode unshaded, cull_front, blend_mix, depth_draw_opaque;
// Contorno dell'oggetto sotto il mouse (facce posteriori gonfiate). Come gli
// altri materiali, sparisce dietro il vetro degli specchi.

uniform vec4 color : source_color = vec4(1.0, 1.0, 0.85, 0.9);
uniform float grow = 0.018;
global uniform vec4 mirror_cam0;
global uniform vec4 mirror_plane0;
global uniform vec4 mirror_cam1;
global uniform vec4 mirror_plane1;
global uniform vec4 mirror_cam2;
global uniform vec4 mirror_plane2;
global uniform vec4 mirror_cam3;
global uniform vec4 mirror_plane3;
varying vec3 wpos;

bool behind_mirror(vec3 cam, vec3 p, vec4 mc, vec4 pl) {
	return mc.w > 0.5 && distance(cam, mc.xyz) < 0.02 && dot(pl.xyz, p) < pl.w;
}

void vertex() {
	VERTEX += NORMAL * grow;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 cw = CAMERA_POSITION_WORLD;
	if (behind_mirror(cw, wpos, mirror_cam0, mirror_plane0) || behind_mirror(cw, wpos, mirror_cam1, mirror_plane1)
			|| behind_mirror(cw, wpos, mirror_cam2, mirror_plane2) || behind_mirror(cw, wpos, mirror_cam3, mirror_plane3)) {
		discard;
	}
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
