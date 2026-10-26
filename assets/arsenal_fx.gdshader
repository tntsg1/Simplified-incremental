shader_type canvas_item;
render_mode blend_add;
// Named body weapons (scripts/body_arsenal.gd) drawn as light, not line art. Every effect is
// one quad on the battlefield's shade layer; its vertex colour carries the parameters so all
// quads share this material and batch together:
//   r = kind / 255, g = progress 0..1 over the effect's life, b = seed 0..1, a = an extra
//   per-kind value (spin, blast progress...). Each kind has a fixed quad size (half_of below;
//   the same table is HALF in body_arsenal_fx.gd), so the shader works in pixels.
uniform float time = 0.0;
uniform float gain = 1.0;  // the soft layer over a boss draws at a fraction
const vec3 AMBER = vec3(1.0, 0.76, 0.32);
const vec3 HOT = vec3(1.0, 0.94, 0.82);
const vec3 DEEP = vec3(0.95, 0.45, 0.12);
const vec3 ICE = vec3(0.72, 0.88, 1.0);
const vec3 SILVER = vec3(0.78, 0.8, 0.84);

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

// ---------------------------------------------------------------- shared pieces
float ring_band(float r, float at, float width) {
	return exp(-sq((r - at) / max(width, 0.001)));
}

// A tapered streak along -x from the origin: a comet tail or an exhaust.
float tail(vec2 px, float len, float width) {
	float back = max(-px.x, 0.0);
	float w = width * (1.0 - back / max(len, 1.0) * 0.8);
	return exp(-sq(px.y / max(w, 0.5))) * smoothstep(len, 0.0, back) * step(px.x, 2.0);
}

// ---------------------------------------------------------------- moving bodies
// Tower salvo: a missile flying along +x - hot nose, flickering exhaust flame.
vec3 salvo(vec2 px, float seed) {
	vec2 q = px - vec2(26.0, 0.0);
	float body = exp(-sq(q.x / 7.0) - sq(q.y / 2.6));
	float flick = 0.7 + 0.3 * noise(vec2(time * 40.0 + seed * 30.0, 0.0));
	float flame = tail(q + vec2(4.0, 0.0), 34.0 * flick, 4.5) * (0.6 + 0.4 * fbm(vec2(q.x * 0.15 + time * 30.0, q.y * 0.4)));
	return HOT * body * 1.6 + mix(AMBER, DEEP, smoothstep(0.0, 30.0, -q.x)) * flame * 1.3;
}

// Dyson flare in flight: a plasma blob with two strands twisting round its tail.
vec3 flare_head(vec2 px, float seed) {
	vec2 q = px - vec2(30.0, 0.0);
	float core = exp(-dot(q, q) / 90.0);
	float halo = exp(-dot(q, q) / 600.0);
	float tw = 0.0;
	for (int k = 0; k < 2; k++) {
		float y = sin(q.x * 0.18 - time * 18.0 + float(k) * 3.14159) * 7.0 * smoothstep(0.0, -40.0, q.x);
		tw += exp(-sq((q.y - y) / 2.4)) * smoothstep(-95.0, -5.0, q.x) * step(q.x, 4.0);
	}
	float body = tail(q, 90.0, 8.0) * (0.5 + 0.6 * fbm(vec2(q.x * 0.08 + time * 12.0, q.y * 0.2 + seed * 9.0)));
	return HOT * core * 2.0 + AMBER * (halo * 0.6 + tw * 0.9 + body);
}

// Dyson flare landed: a white flash and a crisp shock ring, then coronal loops - thin bright
// magnetic arches - rise out of the strike with plasma streaming along them, footpoints lit.
// No noisy fill: the threats under it stay readable.
vec3 flare_pool(vec2 px, float t, float seed) {
	float r = length(px);
	float burst = clamp(t / 0.14, 0.0, 1.0);
	float shock = ring_band(r, 100.0 * (1.0 - sq(1.0 - burst)), 6.0) * (1.0 - burst);
	float life = 1.0 - smoothstep(0.5, 1.0, t);
	float rise = 1.0 - sq(1.0 - clamp(t / 0.35, 0.0, 1.0));
	vec3 col = vec3(0.0);
	for (int k = 0; k < 3; k++) {
		float fk = float(k);
		float w = 24.0 + fk * 15.0 + seed * 8.0;
		float h = max(1.0, (28.0 + fk * 20.0) * rise);
		float xk = (fk - 1.0) * 9.0 + (seed - 0.5) * 14.0;
		vec2 q = vec2((px.x - xk) / w, px.y / h);
		float e = length(q);
		float above = smoothstep(4.0, -3.0, px.y);
		float line = exp(-sq((e - 1.0) * min(w, h) / 1.5));
		float flow = 0.55 + 0.45 * sin(atan(-q.y, q.x) * 7.0 - time * 9.0 + fk * 2.1);
		col += mix(AMBER, HOT, 0.35 + 0.2 * fk) * line * above * flow * (0.95 - fk * 0.2);
		// The arch's two feet glow where they meet the strike.
		for (int sgn = -1; sgn <= 1; sgn += 2) {
			vec2 foot = px - vec2(xk + float(sgn) * w, 0.0);
			col += HOT * exp(-dot(foot, foot) / 18.0) * 0.6;
		}
	}
	col += HOT * exp(-r * r / 160.0) * (0.3 + 0.7 * (1.0 - burst)) * 1.4;
	col *= life;
	col += AMBER * exp(-r * r / 2600.0) * 0.14 * life;
	col += HOT * shock * 1.2;
	return col;
}

// Pluto and Charon: two lit spheres tumbling round their barycentre, smeared by the spin.
vec3 bola(vec2 px, float spin) {
	float ang = spin * TAU;
	float r = length(px);
	float a = atan(px.y, px.x);
	vec3 col = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		float dist = k == 0 ? 7.0 : 46.0;
		float size = k == 0 ? 9.0 : 5.5;
		float body_ang = ang + (k == 0 ? 3.14159 : 0.0);
		vec2 at = vec2(cos(body_ang), sin(body_ang)) * dist;
		vec2 q = px - at;
		float sphere = smoothstep(size + 1.0, size - 1.0, length(q));
		float lit = clamp(0.4 + 0.6 * dot(normalize(q + vec2(0.001)), normalize(vec2(-1.0, -1.0))), 0.0, 1.0);
		col += mix(SILVER, HOT, lit) * sphere * (k == 0 ? 0.9 : 1.2);
		col += AMBER * exp(-dot(q, q) / (size * size * 6.0)) * 0.5;
		// Spin smear: a short arc of light trailing each body round its circle.
		float behind = mod(body_ang - a + TAU, TAU);
		col += (k == 0 ? SILVER : AMBER) * ring_band(r, dist, size * 0.6) * exp(-behind * 3.0) * 0.7;
	}
	return col;
}

// Voyager's golden record: a spinning gold disc whose grooves catch the light.
vec3 record(vec2 px, float seed) {
	vec2 q = (px - vec2(40.0, 0.0)) * 0.78;
	q.y /= 0.62;  // seen a little edge-on
	float r = length(q);
	float disc = smoothstep(14.0, 12.5, r);
	float grooves = 0.55 + 0.45 * sin(r * 3.2);
	float a = atan(q.y, q.x) - time * 14.0;
	float sheen = pow(max(0.0, cos(a * 2.0)), 6.0);
	float label = smoothstep(4.5, 3.5, r);
	vec3 col = mix(DEEP, AMBER, grooves) * disc * 0.7 + HOT * disc * sheen * grooves * 1.2 + HOT * label * 0.8;
	col += AMBER * tail(px - vec2(28.0, 0.0), 60.0, 7.0) * 0.45;
	col += AMBER * exp(-r * r / 500.0) * 0.4;
	return col;
}

// Sirius' white dwarf: a tiny blinding star with a blue-white tail.
vec3 hound(vec2 px) {
	vec2 q = px - vec2(40.0, 0.0);
	float core = exp(-dot(q, q) / 16.0);
	float halo = exp(-dot(q, q) / 260.0);
	float spikes = exp(-abs(q.x) / 14.0 - sq(q.y / 1.2)) + exp(-abs(q.y) / 14.0 - sq(q.x / 1.2));
	return HOT * core * 2.4 + ICE * (halo * 0.6 + spikes * 0.5 + tail(q, 70.0, 4.0) * 0.9);
}

// Crab pulsar pulse: a bowed radio wavefront with fainter echoes trailing it.
vec3 pulse(vec2 px) {
	vec3 col = vec3(0.0);
	for (int k = 0; k < 3; k++) {
		float bow = px.x + float(k) * 9.0 + sq(px.y) / 40.0;
		float front = exp(-sq(bow / (1.6 + float(k)))) * exp(-sq(px.y / 20.0));
		col += mix(HOT, AMBER, float(k) / 2.0) * front * (1.0 - float(k) * 0.3);
	}
	return col * 1.3 + HOT * exp(-dot(px, px) / 30.0) * 0.6;
}

// ---------------------------------------------------------------- fields
// Lunar tide (x along the Moon's pull, the Moon toward -x): soft moonlight that swells up,
// leans toward the Moon while it holds, and ebbs away spreading thin. Everything eased; the
// fill stays continuous (no bands, no dark gaps).
vec3 tide(vec2 px, float t, float seed) {
	float rise = smoothstep(0.0, 0.38, t);
	float ebb = 1.0 - smoothstep(0.55, 1.0, t);
	float grow = mix(0.55, 1.0, rise * rise) * mix(1.0, 1.18, smoothstep(0.55, 1.0, t));
	vec2 q = px / (vec2(135.0, 72.0) * grow);
	q.x += 0.18 * t;  // the bulge leans toward the Moon
	float r2 = dot(q, q);
	// One falling profile from centre to edge: a broad flat shoulder plus a soft core.
	float glow = smoothstep(1.15, 0.15, sqrt(r2)) * 0.55 + exp(-r2 * 3.0) * 0.45;
	// Long, low-contrast streams of light drawn toward the Moon: they modulate, never cut.
	float streams = fbm(vec2(px.x * 0.012 + time * 1.4, px.y * 0.05 + seed * 7.0));
	float sheen = 0.75 + 0.5 * streams;
	vec3 moon = mix(SILVER, HOT, 0.55);
	vec3 col = mix(moon, ICE, 0.18) * glow * sheen * 0.8;
	// One slow tidal front rolls across the bulge toward the Moon.
	float front = exp(-sq((q.x + 1.2 - t * 2.2) / 0.2)) * exp(-q.y * q.y * 1.5) * glow;
	col += HOT * front * 0.4;
	return col * rise * ebb;
}

// Kessler cloud: glints racing round the ring, smeared by their own speed.
vec3 kessler(vec2 px, float t, float seed) {
	float life = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.85, 1.0, t));
	float r = length(px);
	float a = atan(px.y, px.x);
	float band = exp(-sq((r - 78.0) / 18.0));
	float lane = floor(r / 4.0);
	float speed = 2.0 + hash(vec2(lane, seed)) * 1.6;
	float g = noise(vec2((a + time * speed) * 46.0, lane * 7.3 + seed * 11.0));
	float glint = smoothstep(0.72, 1.0, g) * band;
	float dust = band * 0.12 * (0.5 + fbm(vec2(a * 6.0 + time * 2.0, r * 0.1)));
	return (mix(SILVER, HOT, glint) * glint * 2.4 + SILVER * dust * 1.6) * life;
}

// Induction spike (landing point at y = +180): it falls as a needle of light, then an
// electromagnetic pulse with flickering dipole lobes spreads round it.
vec3 induction(vec2 px, float t, float seed) {
	vec2 q = px - vec2(0.0, 180.0);
	vec3 col = vec3(0.0);
	if (t < 0.26) {
		float fall = t / 0.26;
		float tip = -330.0 * (1.0 - fall * fall);
		float needle = exp(-sq(q.x / 2.2)) * smoothstep(tip - 90.0, tip, q.y) * step(q.y, tip + 4.0);
		col += mix(AMBER, HOT, smoothstep(tip - 40.0, tip, q.y)) * needle * 1.5;
		col += AMBER * exp(-(sq(q.x) + sq(q.y - tip)) / 60.0) * 1.2;
		col += AMBER * exp(-dot(q, q) / 900.0) * fall * 0.4;
		return col;
	}
	float k = (t - 0.26) / 0.74;
	float r = length(q);
	float a = atan(q.y, q.x);
	float front = 112.0 * (1.0 - sq(1.0 - min(1.0, k * 3.0)));
	float crackle = smoothstep(0.55, 0.9, fbm(vec2(a * 9.0, time * 14.0 + seed * 9.0)));
	col += mix(AMBER, HOT, crackle) * ring_band(r, front, 4.0 + 6.0 * crackle) * (1.0 - k);
	// Dipole lobes: field lines bulge left and right of the spike.
	float lobes = 0.0;
	float th = atan(abs(q.x), -q.y);
	for (int n = 1; n <= 3; n++) {
		float want = (34.0 + float(n) * 24.0) * sq(sin(th));
		lobes += exp(-sq((r - want) / 2.5)) * (0.7 - float(n) * 0.15);
	}
	float flicker = 0.6 + 0.4 * noise(vec2(time * 30.0, seed * 20.0));
	col += AMBER * lobes * flicker * (1.0 - k) * 1.2;
	col += HOT * exp(-dot(q, q) / 120.0) * (1.0 - k) * 1.5;
	return col;
}

// A stunned threat crackles: small arcs flicker round it.
vec3 static_spark(vec2 px, float seed) {
	float r = length(px);
	float a = atan(px.y, px.x);
	float arc = smoothstep(0.7, 0.95, noise(vec2(a * 5.0 + seed * 40.0, time * 25.0)));
	return mix(AMBER, HOT, arc) * ring_band(r, 13.0 + 2.0 * noise(vec2(a * 9.0, time * 30.0)), 1.6) * arc * 1.6;
}

// Uranus crystal: while t < 0.142 a flying ice shard; then faceted spikes grow on the host.
vec3 crystal(vec2 px, float t, float seed) {
	if (t < 0.142) {
		float shard = exp(-sq(px.x / 7.0) - sq(px.y / 2.4));
		return HOT * shard * 1.5 + ICE * exp(-dot(px, px) / 120.0) * 0.6;
	}
	float grown = (t - 0.142) / 0.858;
	vec3 col = vec3(0.0);
	for (int k = 0; k < 7; k++) {
		float ang = seed * TAU + float(k) * TAU / 7.0 + sin(float(k) * 3.1) * 0.3;
		vec2 dir = vec2(cos(ang), sin(ang));
		vec2 nrm = vec2(-dir.y, dir.x);
		float along = dot(px, dir);
		float reach = (6.0 + 24.0 * grown) * (0.7 + 0.3 * sin(float(k) * 2.7));
		float w = (2.0 + 3.5 * grown) * (1.0 - clamp(along / reach, 0.0, 1.0));
		float spike = smoothstep(w + 0.8, w - 0.8, abs(dot(px, nrm))) * step(0.0, along) * step(along, reach);
		float facet = step(0.0, dot(px, nrm));
		col += mix(ICE, HOT, facet * 0.7) * spike * (0.6 + 0.4 * facet);
	}
	float glint = pow(max(0.0, sin(time * 6.0 + seed * 20.0)), 30.0);
	col += HOT * exp(-dot(px, px) / 30.0) * (0.6 + glint);
	col += ICE * exp(-dot(px, px) / (200.0 + 600.0 * grown)) * 0.35;
	return col;
}

// Crystal shatter: shards of ice fly outward with a cold flash.
vec3 crystal_burst(vec2 px, float t, float seed) {
	float r = length(px);
	float a = atan(px.y, px.x);
	float out_r = 92.0 * (1.0 - sq(1.0 - t));
	float lanes = step(0.55, hash(vec2(floor((a + 3.14159) * 3.2), seed)));
	float shard = lanes * exp(-sq((r - out_r) / 7.0)) * (1.0 - t);
	return ICE * shard * 1.8 + HOT * ring_band(r, out_r * 0.9, 3.0) * (1.0 - t) * 0.8 + HOT * exp(-r * r / 200.0) * sq(1.0 - t) * 2.0;
}

// Neptune's dark spot: storm bands spiral round a calm, dark eye in an oval.
vec3 vortex(vec2 px, float t, float seed) {
	float open = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.8, 1.0, t));
	vec2 e = px / vec2(1.3, 0.78);
	float r = length(e);
	float a = atan(e.y, e.x);
	float swirl = a + log(r + 1.0) * 2.6 + time * 4.0;
	float bands = fbm(vec2(swirl * 2.0, r * 0.08 - time * 0.5) + seed * 9.0);
	float storm = smoothstep(88.0, 50.0, r) * smoothstep(10.0, 26.0, r);
	float streak = pow(max(0.0, sin(swirl * 3.0 + bands * 4.0)), 8.0) * storm;
	vec3 col = mix(ICE, HOT, bands) * bands * storm * 0.8 + HOT * streak * 0.7;
	col += AMBER * ring_band(r, 84.0, 6.0) * 0.25;
	return col * open;
}

// Lens magnifier: an Einstein ring with lensed arcs and a faint inner brightening.
vec3 magnify(vec2 px, float t, float seed) {
	float open = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.85, 1.0, t));
	float r = length(px);
	float a = atan(px.y, px.x);
	float ring = ring_band(r, 118.0, 3.0) * 0.7 + ring_band(r, 112.0, 10.0) * 0.25;
	float arcs = 0.0;
	for (int k = 0; k < 4; k++) {
		float c = time * 0.6 + float(k) * TAU / 4.0 + seed * TAU;
		float d = abs(mod(a - c + 3.14159, TAU) - 3.14159);
		arcs += exp(-sq(d / 0.35)) * ring_band(r, 104.0, 4.0);
	}
	float inner = smoothstep(118.0, 60.0, r) * 0.12 * (0.7 + 0.3 * sin(time * 3.0));
	return (HOT * ring + AMBER * arcs * 1.3 + AMBER * inner) * open;
}

// A threat inside the magnifier: a small focus ring that breathes.
vec3 amp_mark(vec2 px, float seed) {
	return AMBER * ring_band(length(px), 13.0 + sin(time * 6.0 + seed * 20.0), 1.5) * 1.3;
}

// One of the three suns: a hot disc with a boiling corona.
vec3 sun(vec2 px, float seed) {
	float r = length(px);
	float a = atan(px.y, px.x);
	float corona = fbm(vec2(a * 3.0 + seed * 10.0, r * 0.15 - time * 3.0));
	float disc = smoothstep(9.0, 7.0, r);
	float flames = exp(-max(r - 8.0, 0.0) / (4.0 + 10.0 * corona));
	return HOT * disc * 1.8 + mix(DEEP, AMBER, corona) * flames * (1.0 - disc) * 1.4;
}

// Coma dark mine: nearly invisible until it goes - then annihilation, a white collapse and shock.
vec3 darkmine(vec2 px, float t, float boom) {
	float r = length(px);
	if (boom < 0.0) {
		float a = atan(px.y, px.x);
		float shimmer = smoothstep(0.7, 1.0, noise(vec2(a * 8.0 + time * 1.5, t * 20.0)));
		return SILVER * ring_band(r, 14.0 + 2.0 * sin(time * 3.0), 1.2) * (0.15 + 0.35 * shimmer) + AMBER * exp(-r * r / 6.0) * 0.4;
	}
	float shock = ring_band(r, 72.0 * (1.0 - sq(1.0 - boom)), 5.0 + 6.0 * boom) * (1.0 - boom);
	float flash = exp(-r * r / (80.0 + 700.0 * boom)) * sq(1.0 - boom) * 1.5;
	float rays = pow(max(0.0, cos(atan(px.y, px.x) * 6.0)), 20.0) * exp(-r / 40.0) * (1.0 - boom);
	return HOT * (shock * 1.4 + flash + rays);
}

// Sloan wall (x along the wall): a filament of galaxy knots threaded with glowing gas.
vec3 wall(vec2 px, float t, float seed) {
	float rise = smoothstep(0.0, 0.11, t);
	float fade = 1.0 - smoothstep(0.85, 1.0, t);
	float half_len = 92.0 * rise;
	float inside = smoothstep(half_len + 6.0, half_len - 6.0, abs(px.x));
	float wobble = (fbm(vec2(px.x * 0.03 + seed * 7.0, time * 0.4)) - 0.5) * 18.0;
	float gas = exp(-sq((px.y - wobble) / 9.0)) * (0.4 + 0.6 * fbm(vec2(px.x * 0.06 - time * 0.8, px.y * 0.1)));
	float knots = 0.0;
	for (int k = 0; k < 9; k++) {
		float x = (float(k) - 4.0) * 21.0 + sin(float(k) * 2.7 + seed * 9.0) * 6.0;
		float y = (fbm(vec2(x * 0.03 + seed * 7.0, time * 0.4)) - 0.5) * 18.0;
		knots += exp(-(sq(px.x - x) + sq(px.y - y)) / (6.0 + 4.0 * hash(vec2(float(k), seed))));
	}
	return (AMBER * gas * 0.7 + HOT * knots * 1.6) * inside * fade;
}

// Time anchor: a clock of light - glowing ticks, slow blades for hands, ripples drifting in.
vec3 chrono(vec2 px, float t, float seed) {
	float open = smoothstep(0.0, 0.1, t);
	float r = length(px);
	float a = atan(px.y, px.x);
	float face = ring_band(r, 116.0 * open, 2.5) * 0.8;
	float tick_a = abs(mod(a + 3.14159 / 12.0, TAU / 12.0) - 3.14159 / 12.0);
	float ticks = exp(-sq(tick_a * r / 1.6)) * smoothstep(96.0, 102.0, r) * smoothstep(112.0, 106.0, r);
	float ripple = ring_band(r, 116.0 * fract(1.0 - time * 0.25 + seed), 6.0) * 0.18;
	vec3 col = HOT * face + AMBER * ticks * 1.2 + ICE * ripple;
	for (int k = 0; k < 2; k++) {
		float hand = -1.5708 + (k == 0 ? t * 3.6 : t * 0.6);
		float len = k == 0 ? 80.0 : 52.0;
		vec2 dir = vec2(cos(hand), sin(hand));
		float along = dot(px, dir);
		float side = abs(dot(px, vec2(-dir.y, dir.x)));
		float blade = exp(-sq(side / (k == 0 ? 1.6 : 2.6))) * smoothstep(len, len - 10.0, along) * smoothstep(-4.0, 6.0, along);
		col += (k == 0 ? HOT : AMBER) * blade * 1.2;
	}
	col += HOT * exp(-r * r / 20.0);
	return col * open;
}

// Time snapping back: everything rushes to the centre, then rings out in a burst.
vec3 chrono_snap(vec2 px, float t) {
	float r = length(px);
	float a = atan(px.y, px.x);
	if (t < 0.5) {
		float k = t / 0.5;
		return HOT * ring_band(r, 116.0 * (1.0 - k), 4.0) * (0.6 + k)
			+ AMBER * pow(max(0.0, cos(a * 12.0)), 16.0) * smoothstep(140.0 - 120.0 * k, 120.0 - 120.0 * k, r) * k * 0.6;
	}
	float k = (t - 0.5) / 0.5;
	return HOT * exp(-r * r / (60.0 + 3000.0 * k)) * sq(1.0 - k) * 3.0 + mix(HOT, AMBER, k) * ring_band(r, 130.0 * k, 6.0) * (1.0 - k) * 1.4;
}

// Ghost protocol on a hijacked threat: amber lock corners and glitching scan bands.
vec3 ghost(vec2 px, float t, float failed) {
	float flick = step(0.25, noise(vec2(time * 20.0, 3.0)));
	vec2 q = abs(px);
	float size = 20.0 + 3.0 * sin(time * 18.0) + (failed > 0.5 ? t * 24.0 : 0.0);
	float corner = exp(-sq((q.x - size) / 1.4)) * step(size - 8.0, q.y) * step(q.y, size + 1.0)
		+ exp(-sq((q.y - size) / 1.4)) * step(size - 8.0, q.x) * step(q.x, size + 1.0);
	float glitch = step(0.82, hash(vec2(floor(px.y / 3.0), floor(time * 14.0)))) * step(max(q.x, q.y), size - 2.0);
	float fade = failed > 0.5 ? 1.0 - t : 1.0;
	return (AMBER * corner * 1.5 + HOT * glitch * 0.35 * flick + AMBER * exp(-dot(px, px) / 300.0) * 0.25) * fade;
}

// Grey goo on a host: a metallic swarm of specks crawling and glittering over the hull.
vec3 goo(vec2 px, float age) {
	float r = length(px);
	vec2 cell = floor((px + vec2(time * 6.0, -time * 4.0)) / 3.0);
	float speck = step(0.8, hash(cell)) * smoothstep(22.0, 9.0, r);
	float crawl = fbm(px * 0.15 + time * 1.5);
	float glint = step(0.97, hash(cell + floor(time * 12.0)));
	float life = smoothstep(0.0, 0.07, age) * (1.0 - smoothstep(0.9, 1.0, age));
	return (SILVER * speck * (0.9 + 1.2 * crawl) + HOT * glint * speck * 1.6 + SILVER * exp(-r * r / 220.0) * crawl * 0.55) * life;
}

vec2 half_of(int kind) {
	if (kind == 1) return vec2(120.0);
	if (kind == 2) return vec2(240.0, 120.0);
	if (kind == 3) return vec2(250.0);
	if (kind == 4) return vec2(170.0, 100.0);
	if (kind == 5) return vec2(120.0);
	if (kind == 6) return vec2(150.0, 330.0);
	if (kind == 7) return vec2(24.0);
	if (kind == 8) return vec2(70.0, 40.0);
	if (kind == 9) return vec2(120.0);
	if (kind == 10) return vec2(44.0);
	if (kind == 11) return vec2(110.0);
	if (kind == 12) return vec2(120.0);
	if (kind == 13) return vec2(70.0);
	if (kind == 14) return vec2(70.0, 30.0);
	if (kind == 15) return vec2(140.0);
	if (kind == 16) return vec2(22.0);
	if (kind == 17) return vec2(36.0);
	if (kind == 18) return vec2(60.0, 22.0);
	if (kind == 19) return vec2(30.0);
	if (kind == 20) return vec2(90.0);
	if (kind == 21) return vec2(120.0, 36.0);
	if (kind == 22) return vec2(130.0);
	if (kind == 23) return vec2(140.0);
	if (kind == 24) return vec2(44.0);
	if (kind == 25) return vec2(30.0);
	if (kind == 26) return vec2(50.0, 18.0);
	return vec2(30.0);
}

void fragment() {
	int kind = int(round(params.r * 255.0));
	float t = params.g;
	float seed = params.b;
	float extra = params.a;
	vec2 p = UV * 2.0 - 1.0;
	vec2 px = p * half_of(kind);
	vec3 c = vec3(0.0);
	if (kind == 1) c = loom(p * 1.25, t, seed).rgb;
	else if (kind == 2) c = quasar(px, t, seed).rgb;
	else if (kind == 3) c = infall(px, t, seed).rgb;
	else if (kind == 4) c = tide(px, t, seed);
	else if (kind == 5) c = kessler(px, t, seed);
	else if (kind == 6) c = induction(px, t, seed);
	else if (kind == 7) c = static_spark(px, seed);
	else if (kind == 8) c = flare_head(px, seed);
	else if (kind == 9) c = flare_pool(px, t, seed);
	else if (kind == 10) c = crystal(px, t, seed);
	else if (kind == 11) c = crystal_burst(px, t, seed);
	else if (kind == 12) c = vortex(px, t, seed);
	else if (kind == 13) c = bola(px, extra);
	else if (kind == 14) c = record(px, seed);
	else if (kind == 15) c = magnify(px, t, seed);
	else if (kind == 16) c = amp_mark(px, seed);
	else if (kind == 17) c = sun(px, seed);
	else if (kind == 18) c = hound(px);
	else if (kind == 19) c = pulse(px);
	else if (kind == 20) c = darkmine(px, t, extra * 2.0 - 1.0);
	else if (kind == 21) c = wall(px, t, seed);
	else if (kind == 22) c = chrono(px, t, seed);
	else if (kind == 23) c = chrono_snap(px, t);
	else if (kind == 24) c = ghost(px, t, extra);
	else if (kind == 25) c = goo(px, extra);
	else if (kind == 26) c = salvo(px, seed);
	// Nothing may reach the quad edge: fade the last stretch so no square ever shows.
	float edge = smoothstep(1.0, 0.8, max(abs(p.x), abs(p.y)));
	// Roll off the highlights so one effect never burns to flat white, and overlaps stay readable.
	c = max(c, vec3(0.0));
	c = c / (1.0 + 0.45 * c);
	COLOR = vec4(c * edge * gain, 1.0);
}
