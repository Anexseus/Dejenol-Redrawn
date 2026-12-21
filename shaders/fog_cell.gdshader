shader_type spatial;
// Fog seen from outside: soft, round cloud puffs that always face the camera (no plates),
// and that fade out where they touch wall, floor and ceiling.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(0.80, 0.82, 0.86);
uniform float density = 0.6;
uniform vec2 hide_cell = vec2(-99.0, -99.0);
uniform float cell = 2.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying vec3 center;
varying float hidden;
varying float seed;
varying vec2 cell_mid;
varying float walls;

void vertex() {
	center = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	// Billboard: the puff always faces the camera.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= s;
	vec2 c = floor(center.xz / cell);
	cell_mid = (c + 0.5) * cell;
	hidden = (abs(c.x - hide_cell.x) < 0.5 && abs(c.y - hide_cell.y) < 0.5) ? 1.0 : 0.0;
	seed = INSTANCE_CUSTOM.x;
	walls = INSTANCE_CUSTOM.y * 16.0;
}

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void fragment() {
	if (hidden > 0.5) {
		discard;
	}
	vec2 uv = UV - 0.5;
	float t = TIME * 0.15;
	vec3 q = vec3(uv * 2.2, seed * 13.0 + t);
	float n = noise(q * 2.0) * 0.6 + noise(q * 4.3 + 5.0) * 0.4;
	// Round and soft, with an edge that ripples a little.
	float r = length(uv) * 2.0 + (n - 0.5) * 0.45;
	float puff = 1.0 - smoothstep(0.15, 1.0, r);
	float a = density * puff * (0.6 + 0.6 * n);
	// Soft where the puff cuts into a wall (like "proximity fade").
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 vp = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
#else
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
#endif
	vp.xyz /= vp.w;
	a *= clamp((VERTEX.z - vp.z) / 0.45, 0.0, 1.0);
	// Only within its own square: otherwise the puff pokes out through the wall into the corridor next door.
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Only sides with a wall or door cut the puff off; toward open squares the fog flows freely.
	int wm = int(walls + 0.5);
	vec2 rel = wp.xz - cell_mid;
	float h = cell * 0.5;
	float o = -10.0;
	if ((wm & 1) != 0) o = max(o, -rel.y - h);
	if ((wm & 2) != 0) o = max(o, rel.x - h);
	if ((wm & 4) != 0) o = max(o, rel.y - h);
	if ((wm & 8) != 0) o = max(o, -rel.x - h);
	a *= 1.0 - smoothstep(-0.12, 0.02, o);
	// A little darker and more blue-white in the middle of the cloud.
	ALBEDO = tint * (0.88 + 0.2 * n);
	ALPHA = clamp(a, 0.0, 0.95);
}
