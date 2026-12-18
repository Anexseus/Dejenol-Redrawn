shader_type canvas_item;
// Tågeslør, der langsomt driver hen over dungeon-billedet.

uniform vec3 tint : source_color = vec3(0.84, 0.86, 0.90);
uniform float strength = 0.3;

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 p = UV * 3.0;
	float t = TIME * 0.06;
	float n = fbm(p + vec2(t, t * 0.4) + fbm(p * 0.7 - vec2(t * 0.6, 0.0)));
	COLOR = vec4(tint, strength * (0.45 + 0.75 * n));
}
