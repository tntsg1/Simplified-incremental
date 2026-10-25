shader_type canvas_item;
render_mode blend_add;
// Named body weapons (scripts/body_arsenal.gd) drawn as light, not line art. Every effect is
// one quad on the battlefield's shade layer; its vertex colour carries the parameters so all
// quads share this material and batch together:
//   r = kind / 255, g = progress 0..1 over the effect's life, b = seed 0..1, a = strength.
// UV spans the quad 0..1; `size` in pixels lets each kind keep round shapes on long quads.
uniform float time = 0.0;
const vec3 AMBER = vec3(1.0, 0.76, 0.32);
const vec3 HOT = vec3(1.0, 0.94, 0.82);
const vec3 DEEP = vec3(0.95, 0.45, 0.12);

varying vec4 params;

void vertex() {
	params = COLOR;
}

float sq(float x) {
	return x * x;  // pow(x, 2.0) is NaN for negative x
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

// Vega's loom: a disc of silk that catches light, shimmers while it holds, then twists shut.
vec4 loom(vec2 p, float t, float seed) {
	float drop = smoothstep(0.0, 0.13, t);
	float cinch = smoothstep(0.68, 0.94, t);
	float release = smoothstep(0.94, 1.0, t);
	float radius = mix(0.35, 1.0, drop) * (1.0 - 0.72 * cinch * cinch);
	float r = length(p) / max(radius, 0.001);
	float a = atan(p.y, p.x);
	if (r > 1.25) return vec4(0.0);
	// Warp the weave so the strands drift like fabric in a current.
	vec2 q = p / max(radius, 0.001);
	vec2 warp = vec2(fbm(q * 2.2 + seed * 7.0 + time * 0.35), fbm(q * 2.2 - seed * 3.0 - time * 0.3)) - 0.5;
	q += warp * 0.35;
	float twist = cinch * 4.0;
	float ra = atan(q.y, q.x) + twist * (1.0 - length(q));
	float rr = length(q);
	// Radial spokes and rings woven together; soft, bright crests read as fibre highlights.
	float spokes = pow(abs(sin(ra * 9.0 + seed * 3.0)), 24.0);
	float rings = pow(abs(sin(rr * 13.0 - time * 1.6 + seed * 5.0)), 18.0);
	float weave = spokes * (0.6 + 0.4 * rings) + rings * 0.55;
	float sheen = 0.5 + 0.5 * sin(ra * 2.0 + time * 2.4 + rr * 4.0);
	float disc = smoothstep(1.02, 0.85, r);
	float rim = exp(-sq((r - 0.98) * 9.0));
	float glints = step(0.985, hash(floor(q * 26.0) + floor(time * 8.0))) * disc;
	float core = exp(-rr * rr * 9.0) * cinch;
	vec3 col = mix(AMBER, HOT, sheen) * weave * disc * (0.55 + 0.9 * cinch);
	col += AMBER * rim * (0.65 + 0.6 * cinch);
	col += HOT * glints * 0.9;
	col += HOT * core * 1.6;
	col += HOT * exp(-r * r * 3.0) * release * 2.0;
	float fade = (1.0 - release * 0.85) * drop;
	return vec4(col * fade, 1.0);
}

// Quasar: x runs along the jets, y across the disc plane. A thin, doppler-bright accretion
// disc spins up, then twin turbulent jets punch out of its poles.
vec4 quasar(vec2 px, float t, float seed) {
	float jet_t = smoothstep(0.58, 0.62, t);
	float life = 1.0 - smoothstep(0.85, 1.0, t);
	// Disc: an ellipse thin along the jet axis.
	vec2 d = vec2(px.x / 0.42, px.y) / 100.0;
	float dr = length(d);
	float da = atan(d.y, d.x);
	float spin_up = smoothstep(0.0, 0.25, t);
	float swirl = fbm(vec2(da * 2.5 - time * 5.0 * spin_up, dr * 6.0 - time * 1.4) + seed * 11.0);
	float band = smoothstep(1.0, 0.45, dr) * smoothstep(0.1, 0.24, dr);
	float doppler = 0.55 + 0.45 * sin(da + time * 2.0);
	float lanes = 0.6 + 0.4 * sin(dr * 28.0 - time * 6.0 + swirl * 4.0);
	vec3 disc = mix(DEEP, HOT, smoothstep(0.8, 0.2, dr)) * band * (0.5 + 1.5 * swirl * swirl * 2.0) * doppler * lanes * 1.4;
	float horizon = smoothstep(0.16, 0.1, dr);
	disc *= (1.0 - horizon) * spin_up * (1.0 - 0.55 * jet_t);
	// Jets: tapered beams of turbulent plasma with knots racing outward.
	float along = abs(px.x);
	float reach = 215.0 * (1.0 - sq(1.0 - clamp((t - 0.59) / 0.12, 0.0, 1.0)));
	float width = mix(9.0, 22.0, clamp(along / 215.0, 0.0, 1.0));
	float turb = fbm(vec2(along * 0.035 - time * 9.0, px.y * 0.08 + sign(px.x) * 3.0 + seed * 5.0));
	float beam = exp(-sq(px.y / (width * (0.6 + 0.7 * turb)))) * smoothstep(reach + 20.0, reach - 30.0, along) * smoothstep(0.0, 14.0, along);
	float knots = 0.0;
	for (int k = 0; k < 3; k++) {
		float pos = fract((t - 0.59) * 2.6 + float(k) / 3.0) * reach;
		knots += exp(-sq((along - pos) / 10.0)) * exp(-sq(px.y / 7.0));
	}
	float jet_fade = 1.0 - smoothstep(0.75, 1.0, t);
	vec3 jet = (mix(AMBER, HOT, exp(-sq(px.y / 5.0))) * beam * 1.2 + HOT * knots * 1.4) * jet_t * jet_fade;
	// A flash at the poles the instant the jets fire.
	float pop = exp(-dot(px, px) / 900.0) * (1.0 - smoothstep(0.6, 0.72, t)) * jet_t;
	vec3 col = disc + jet + HOT * pop * 2.5;
	col += HOT * exp(-dr * dr * 60.0) * spin_up * 0.8;
	return vec4(col * life, 1.0);
}

// Virgo infall: twelve small galaxies stream in along curving paths and merge in one flash.
vec4 infall(vec2 px, float t, float seed) {
	float fall = clamp(t / 0.69, 0.0, 1.0);
	float merged = smoothstep(0.66, 0.72, t);
	vec3 col = vec3(0.0);
	float r_now = 236.0 * (1.0 - fall * fall);
	for (int j = 0; j < 12; j++) {
		float ang = seed * TAU + float(j) * TAU / 12.0 + fall * 1.4;
		vec2 at = vec2(cos(ang), sin(ang)) * r_now;
		vec2 rel = px - at;
		// Each galaxy: a soft core with two spiral arms, turning as it falls.
		float rr = length(rel);
		float aa = atan(rel.y, rel.x) - time * 4.0 - float(j);
		float arms = pow(max(0.0, 0.5 + 0.5 * sin(2.0 * aa + log(rr + 1.0) * 4.0)), 3.0) * exp(-rr / 14.0);
		float gal = exp(-rr * rr / 40.0) * 1.5 + arms * 0.9;
		// Its wake: a tidal stream stretched back along the path it came in on.
		vec2 radial = normalize(at + vec2(0.0001));
		vec2 tangent = vec2(-radial.y, radial.x);
		float back = dot(rel, radial);
		float side = dot(rel, tangent) + back * 0.25;
		float behind = max(back, 0.0);  // only the side it came from; keeps exp() finite
		float stream = exp(-side * side / (6.0 + behind * 0.25)) * smoothstep(0.0, 8.0, back) * exp(-behind / (35.0 + 40.0 * fall));
		col += (HOT * gal + AMBER * stream * 0.55) * (1.0 - merged);
	}
	// The merger: a hot core, a fresh spiral and a shock front racing out.
	float m = clamp((t - 0.69) / 0.31, 0.0, 1.0);
	float r = length(px);
	float a = atan(px.y, px.x) - time * 2.0;
	float spiral = pow(max(0.0, 0.5 + 0.5 * sin(2.0 * a + log(r + 1.0) * 5.0 - m * 6.0)), 6.0) * exp(-r / (16.0 + 22.0 * m)) * smoothstep(4.0, 14.0, r);
	float shock = exp(-sq((r - 30.0 - m * 90.0) / (8.0 + m * 10.0))) * (1.0 - m);
	vec3 burst = HOT * exp(-r * r / (200.0 + 1200.0 * m)) * (1.6 - m * 1.2) + AMBER * spiral * 1.2 + mix(HOT, AMBER, m) * shock * 1.3;
	col += burst * merged;
	// Before the merger the centre already glows as the mass gathers.
	col += AMBER * exp(-r * r / 300.0) * fall * 0.5 * (1.0 - merged);
	return vec4(col, 1.0);
}

void fragment() {
	int kind = int(round(params.r * 255.0));
	float t = params.g;
	float seed = params.b;
	float strength = params.a;
	vec2 p = UV * 2.0 - 1.0;
	vec4 c = vec4(0.0);
	if (kind == 1) {
		c = loom(p * 1.25, t, seed);
	} else if (kind == 2) {
		c = quasar(p * vec2(240.0, 120.0), t, seed);
	} else if (kind == 3) {
		c = infall(p * 250.0, t, seed);
	}
	// Nothing may reach the quad edge: fade the last stretch so no square ever shows.
	float edge = smoothstep(1.0, 0.8, max(abs(p.x), abs(p.y)));
	COLOR = vec4(c.rgb * strength * edge, 1.0);
}
