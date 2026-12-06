shader_type canvas_item;
// Expedition card (TODO 451): the card as a thing in the hand. The whole drawing is turned in
// perspective toward the pointer (the corner under it pressed away), catches a moving band of
// light, and forms out of / breaks into specks along a noise edge (materialize / dissolve).
// VERTEX here is the card's own local space (0..card_size), before its transform.
uniform vec2 card_size = vec2(240.0, 124.0);
uniform vec2 tilt = vec2(0.0);      // where the press is, -1..1 from the card's middle
uniform float amt = 0.0;            // how far it turns (radians at the edge)
uniform float sheen = 0.0;          // 0..1 the band of light
uniform float dissolve = 0.0;       // 0 whole .. 1 gone
uniform vec4 edge_col : source_color = vec4(1.0, 0.79, 0.3, 1.0);
uniform float seed = 0.0;

varying vec2 local;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	local = VERTEX / card_size;
	vec2 p = VERTEX - card_size * 0.5;
	float ay = tilt.x * amt;
	float ax = tilt.y * amt;
	float x1 = p.x * cos(ay);
	float z1 = p.x * sin(ay);
	float y2 = p.y * cos(ax) - z1 * sin(ax);
	float z2 = p.y * sin(ax) + z1 * cos(ax);
	float s = 760.0 / (760.0 + z2);
	VERTEX = vec2(x1, y2) * s + card_size * 0.5;
}

void fragment() {
	vec4 c = COLOR;
	if (dissolve > 0.001) {
		// Formed as a scan, left to right, its edge broken a little by noise (not snow).
		vec2 q = local * card_size / 26.0 + vec2(seed * 7.0, seed * 3.0);
		float n = noise(q) * 0.3 + (1.0 - local.x) * 0.7;
		float t = dissolve * 1.15 - 0.05;
		if (n < t) {
			discard;
		}
		float rim = 1.0 - smoothstep(t, t + 0.05, n);
		c.rgb = mix(c.rgb, edge_col.rgb * 1.4, rim * c.a);
	}
	if (sheen > 0.001) {
		float d = local.x * 0.8 + local.y * 0.55 - (0.55 + tilt.x * 0.55 + tilt.y * 0.25 + sin(TIME * 0.6 + seed * 6.0) * 0.18);
		float b = exp(-d * d * 55.0) * 0.16 + exp(-d * d * 6.0) * 0.04;
		c.rgb += vec3(b * sheen) * c.a;
	}
	COLOR = c;
}
