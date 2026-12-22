shader_type spatial;
// Quicksand: grainy sand that slowly swirls around the middle of each square.

uniform vec3 dark : source_color = vec3(0.36, 0.25, 0.08);
uniform vec3 light : source_color = vec3(0.86, 0.72, 0.42);
uniform float cell = 2.0;
varying vec2 wpos;

uniform int shore = 0;   // sides toward ordinary floor: 1 north, 2 east, 4 south, 8 west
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

void fragment() {
	// The edge toward solid floor is irregular and moves slowly.
	if (shore_dist(wpos, 0.25) < 0.0) {
		discard;
	}
	vec2 c = floor(wpos / cell) * cell + cell * 0.5;
	vec2 d = wpos - c;
	float r = length(d);
	float ang = TIME * 0.35 * (1.2 - r) + r * 2.5;
	mat2 rot = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang)));
	vec2 q = rot * d * 3.0;
	float n = noise(q * 2.0) * 0.55 + noise(q * 6.0) * 0.25 + noise(wpos * 40.0) * 0.2;
	// Spiral stripes, so it is clearly seen that the sand moves.
	float spiral = sin(atan(d.y, d.x) * 3.0 + r * 9.0 - TIME * 1.2) * 0.5 + 0.5;
	n = mix(n, n * (0.6 + 0.5 * spiral), smoothstep(1.0, 0.2, r));
	// Darker and wetter toward the middle, where it sucks.
	float sink = smoothstep(0.9, 0.0, r);
	ALBEDO = mix(light, dark, clamp(1.0 - n + sink * 0.45, 0.0, 1.0));
	ROUGHNESS = mix(0.95, 0.55, sink);
}
