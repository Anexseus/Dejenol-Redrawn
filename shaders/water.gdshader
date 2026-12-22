shader_type spatial;
// Water on the floor: dark blue with waves running across the squares (world coordinates).
// Opaque, so it is drawn before the fog and does not shine through it.
render_mode cull_disabled;

uniform vec3 deep : source_color = vec3(0.03, 0.14, 0.30);
uniform vec3 shallow : source_color = vec3(0.16, 0.46, 0.68);
varying vec2 wpos;

uniform int shore = 0;   // sides toward ordinary floor: 1 north, 2 east, 4 south, 8 west
uniform float cell = 2.0;
varying vec2 lpos;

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

// How far in from an edge toward dry land the shore lies right now: waves that go up and down.
float shore_line(float along, float speed) {
	return 0.07 + 0.09 * vnoise(vec2(along * 3.0, TIME * 0.25 * speed))
		+ 0.035 * sin(along * 7.0 + TIME * 1.8 * speed);
}

// Distance within the water to the nearest wavy shore (negative = dry).
float shore_dist(vec2 w, float speed) {
	float d = 10.0;
	if ((shore & 1) != 0) d = min(d, lpos.y - shore_line(w.x, speed));
	if ((shore & 2) != 0) d = min(d, (1.0 - lpos.x) - shore_line(w.y + 17.0, speed));
	if ((shore & 4) != 0) d = min(d, (1.0 - lpos.y) - shore_line(w.x + 31.0, speed));
	if ((shore & 8) != 0) d = min(d, lpos.x - shore_line(w.y + 53.0, speed));
	return d;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	lpos = VERTEX.xz / cell + 0.5;
}

float waves(vec2 p) {
	return sin(p.x * 5.0 + TIME * 1.6) * 0.5
		+ sin(p.y * 6.3 - TIME * 1.2) * 0.5
		+ sin((p.x + p.y) * 8.7 + TIME * 2.1) * 0.3
		+ sin((p.x - p.y) * 11.0 - TIME * 2.6) * 0.2;
}

void fragment() {
	// The shore toward ordinary floor ripples in and out, with a little foam at the edge.
	float sd = shore_dist(wpos, 1.0);
	if (sd < 0.0) {
		discard;
	}
	float foam = 1.0 - smoothstep(0.0, 0.05, sd);
	float a = waves(wpos);
	float bx = waves(wpos + vec2(0.04, 0.0));
	float bz = waves(wpos + vec2(0.0, 0.04));
	NORMAL_MAP = normalize(vec3(0.5 + (a - bx) * 0.9, 0.5 + (a - bz) * 0.9, 1.0));
	float glint = smoothstep(0.9, 1.4, a);
	ALBEDO = mix(mix(deep, shallow, 0.5 + 0.22 * a) + vec3(glint * 0.25), vec3(0.85, 0.9, 0.95), foam * 0.8);
	ROUGHNESS = 0.06;
	SPECULAR = 0.9;
}
