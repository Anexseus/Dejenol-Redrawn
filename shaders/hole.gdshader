shader_type spatial;
// A hole in the floor: a pit (kind 0) with an uneven, broken edge, or a chute (kind 1),
// round with a ring of curb stones. Inside it turns black downward, so the hole looks deep.
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform int kind = 0;
uniform float seed = 0.0;

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1.0, 0.0)), f.x),
		mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x);
	vec2 ring = vec2(cos(a), sin(a)) * 2.5 + seed;
	float hole_r;
	if (kind == 0) {
		hole_r = 0.62 + 0.16 * vnoise(ring) + 0.06 * vnoise(ring * 3.1);
	} else {
		hole_r = 0.58;
	}
	float edge = hole_r + (kind == 0 ? 0.12 : 0.2);
	if (r > edge) {
		discard;
	}
	vec3 col;
	float alpha = 1.0;
	if (r < hole_r) {
		// down into the darkness: a narrow, lighter inner edge and then black
		float t = clamp((hole_r - r) / 0.22, 0.0, 1.0);
		vec3 wall = vec3(0.16, 0.13, 0.11) * (0.7 + 0.5 * vnoise(q * 9.0 + seed));
		col = mix(wall, vec3(0.0), smoothstep(0.0, 1.0, t));
	} else {
		float u = (r - hole_r) / (edge - hole_r);
		if (kind == 0) {
			// broken stones and gravel that fade out into the floor
			float n = vnoise(q * 14.0 + seed);
			col = vec3(0.30, 0.26, 0.22) * (0.6 + 0.6 * n);
			alpha = (1.0 - u) * smoothstep(0.25, 0.6, n + 0.4 * (1.0 - u));
		} else {
			// curb stones: blocks around the chute
			float blocks = step(0.08, fract(a / 6.2832 * 14.0));
			float n = vnoise(q * 10.0 + seed);
			col = vec3(0.42, 0.38, 0.33) * (0.75 + 0.35 * n) * mix(0.45, 1.0, blocks);
			col *= mix(1.0, 0.6, u);
		}
	}
	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = 0.95;
}
