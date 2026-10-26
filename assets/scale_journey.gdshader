shader_type canvas_item;
// Chapter select backdrop: the ten scales of the campaign on one zoom axis. `view` is the
// continuous chapter position (2.4 = 40% of the way from chapter 3 to chapter 4). Moving
// outward, the current scale shrinks toward the centre while the next, larger scale grows
// in around it - a powers-of-ten flight. Everything breathes slowly.
uniform float view = 0.0;
uniform float time = 0.0;
uniform vec2 res = vec2(1600.0, 900.0);
uniform vec2 focus = vec2(0.18, 0.0);  // scene centre offset (screen-height units) clear of the panel
const float ZOOM = 9.0;
const vec3 AMBER = vec3(1.0, 0.76, 0.32);
const vec3 HOT = vec3(1.0, 0.94, 0.84);
const vec3 ICE = vec3(0.62, 0.8, 1.0);
const vec3 DIM = vec3(0.55, 0.56, 0.58);

float sq(float x) { return x * x; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 hash2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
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
float ring(float r, float at, float w) { return exp(-sq((r - at) / w)); }
// Point stars: one per cell, twinkling, size in cell units.
float stars(vec2 p, float cells, float size, float seed) {
	vec2 c = floor(p * cells);
	vec2 o = hash2(c + seed) - 0.5;
	vec2 d = fract(p * cells) - 0.5 - o * 0.7;
	float tw = 0.6 + 0.4 * sin(time * (1.0 + hash(c) * 3.0) + hash(c + 3.0) * 6.28);
	return exp(-dot(d, d) / (size * size)) * step(0.55, hash(c + seed + 7.0)) * tw;
}
float orbit_dot(vec2 p, float r, float speed, float phase, float size) {
	float a = time * speed + phase;
	return exp(-dot(p - vec2(cos(a), sin(a)) * r, p - vec2(cos(a), sin(a)) * r) / (size * size));
}

// ---------------------------------------------------------------- the ten scales
vec3 city(vec2 p) {
	vec3 col = vec3(0.0);
	float ground = -0.46;
	// Skyline: towers of random height, lit windows twinkling.
	float x = p.x * 14.0;
	float cell = floor(x);
	float h = 0.08 + 0.5 * sq(hash(vec2(cell, 3.0)));
	float tower = step(p.y, ground + h) * step(ground, p.y);
	vec2 win = fract(vec2(x * 3.0, (p.y - ground) * 40.0));
	float lit = step(0.6, hash(floor(vec2(x * 3.0, (p.y - ground) * 40.0)) + floor(time * 0.5))) * step(0.3, win.x) * step(0.35, win.y);
	col += vec3(0.07) * tower + AMBER * lit * tower * 0.6;
	// The shield dome over the city breathing.
	float r = length(p - vec2(0.0, ground));
	col += AMBER * ring(r, 0.75, 0.01) * step(ground, p.y) * (0.35 + 0.15 * sin(time * 1.5));
	col += AMBER * exp(-sq(p.y - ground) / 0.002) * 0.2;
	// Interceptor trails rising.
	for (int k = 0; k < 4; k++) {
		float ph = fract(time * 0.18 + float(k) * 0.27);
		vec2 head = vec2(-0.5 + float(k) * 0.33, ground + ph * 0.9);
		float trail = exp(-sq((p.x - head.x) / 0.004)) * step(ground, p.y) * step(p.y, head.y) * exp(-(head.y - p.y) * 5.0);
		col += HOT * trail * (1.0 - ph) * 0.8 + HOT * exp(-dot(p - head, p - head) / 0.0001) * (1.0 - ph);
	}
	col += DIM * stars(p, 30.0, 0.05, 1.0) * step(ground + 0.5, p.y) * 0.5;
	return col;
}

vec3 earth(vec2 p) {
	float r = length(p);
	vec3 col = vec3(0.0);
	float disc = smoothstep(0.31, 0.3, r);
	vec2 sun_dir = normalize(vec2(-0.7, 0.4));
	float z = sqrt(max(0.0, 0.09 - r * r));
	vec3 n = normalize(vec3(p, z));
	float day = clamp(dot(n, vec3(sun_dir, 0.35)), 0.0, 1.0);
	float land = smoothstep(0.45, 0.6, fbm(n.xy * 4.0 + vec2(time * 0.03, 0.0)));
	col += disc * mix(vec3(0.05, 0.08, 0.12), vec3(0.25, 0.3, 0.35) + land * 0.15, day);
	col += disc * AMBER * land * step(0.55, noise(n.xy * 60.0)) * (1.0 - smoothstep(0.0, 0.15, day)) * 0.7;
	col += ICE * ring(r, 0.305, 0.012) * (0.4 + 0.6 * day) * 0.9;
	// Moon orbit and moon.
	col += DIM * ring(r, 0.74, 0.0015) * 0.35;
	col += HOT * orbit_dot(p, 0.74, 0.15, 1.0, 0.018);
	// Satellites glinting on low orbits.
	for (int k = 0; k < 5; k++) col += HOT * orbit_dot(p, 0.36 + float(k) * 0.035, 0.6 + float(k) * 0.2, float(k) * 1.9, 0.004) * 0.8;
	col += DIM * stars(p, 26.0, 0.05, 2.0) * 0.4 * (1.0 - disc);
	return col;
}

vec3 inner_system(vec2 p) {
	float r = length(p);
	vec3 col = HOT * exp(-r * r / 0.0018) * 1.4 + AMBER * exp(-r / 0.05) * 0.5;
	float orbits[4] = float[4](0.16, 0.26, 0.36, 0.48);
	for (int k = 0; k < 4; k++) {
		col += DIM * ring(r, orbits[k], 0.0015) * 0.35;
		col += (k == 2 ? ICE : HOT) * orbit_dot(p, orbits[k], 0.5 / (1.0 + float(k)), float(k) * 2.1, 0.008 + float(k) * 0.002);
	}
	float a = atan(p.y, p.x);
	float belt = ring(r, 0.62, 0.045) * smoothstep(0.62, 0.9, noise(vec2(a * 40.0 + time * 0.2, r * 60.0)));
	col += DIM * belt * 0.8;
	col += DIM * stars(p, 24.0, 0.04, 3.0) * 0.35;
	return col;
}

vec3 outer_system(vec2 p) {
	float r = length(p);
	vec3 col = HOT * exp(-r * r / 0.0003) + AMBER * exp(-r / 0.02) * 0.4;
	for (int k = 0; k < 3; k++) col += DIM * ring(r, 0.025 + float(k) * 0.015, 0.001) * 0.25;
	float orbits[4] = float[4](0.22, 0.36, 0.5, 0.64);
	for (int k = 0; k < 4; k++) {
		col += DIM * ring(r, orbits[k], 0.0015) * 0.3;
		vec2 at = vec2(cos(time * 0.08 / (1.0 + float(k)) + float(k) * 1.7), sin(time * 0.08 / (1.0 + float(k)) + float(k) * 1.7)) * orbits[k];
		float d = length(p - at);
		col += AMBER * exp(-d * d / 0.0004) * 0.9;
		if (k == 1) col += AMBER * ring(length((p - at) * vec2(1.0, 2.6)), 0.04, 0.004) * 0.7;
	}
	float a = atan(p.y, p.x);
	col += DIM * ring(r, 0.82, 0.06) * smoothstep(0.7, 0.95, noise(vec2(a * 70.0, r * 90.0))) * 0.7;
	col += DIM * stars(p, 22.0, 0.04, 4.0) * 0.3;
	return col;
}

vec3 oort(vec2 p) {
	float r = length(p);
	vec3 col = HOT * exp(-r * r / 0.00008);
	float shell = smoothstep(0.25, 0.45, r) * smoothstep(0.95, 0.75, r);
	float a = atan(p.y, p.x);
	col += ICE * shell * stars(vec2(a * 2.0, r * 3.0) + vec2(time * 0.01, 0.0), 30.0, 0.09, 5.0) * 1.8;
	col += ICE * shell * fbm(p * 5.0 + time * 0.05) * 0.16;
	// A few comets falling inward with tails.
	for (int k = 0; k < 3; k++) {
		float ph = fract(time * 0.05 + float(k) * 0.33);
		float ang = float(k) * 2.2 + 0.4;
		vec2 head = vec2(cos(ang), sin(ang)) * mix(0.9, 0.2, ph);
		vec2 dir = normalize(head);
		vec2 rel = p - head;
		float along = dot(rel, dir);
		float side = dot(rel, vec2(-dir.y, dir.x));
		col += ICE * exp(-sq(side / (0.004 + max(along, 0.0) * 0.05))) * smoothstep(0.0, 0.01, along) * exp(-max(along, 0.0) * 12.0) * (1.0 - ph) * 0.7;
	}
	col += DIM * stars(p, 20.0, 0.04, 6.0) * 0.3;
	return col;
}

vec3 neighbourhood(vec2 p) {
	float r = length(p);
	vec3 col = HOT * exp(-r * r / 0.0002) * 1.2;
	col += HOT * stars(p + vec2(time * 0.004, 0.0), 9.0, 0.08, 7.0) * 1.1;
	col += DIM * stars(p, 26.0, 0.05, 8.0) * 0.5;
	float bubble = ring(r + (fbm(p * 3.0) - 0.5) * 0.08, 0.62, 0.01);
	col += AMBER * bubble * (0.3 + 0.15 * sin(time));
	col += DIM * exp(-sq(dot(p, normalize(vec2(1.0, -0.25))) / 0.03)) * 0.06;
	return col;
}

vec3 galaxy(vec2 p) {
	float ang = -time * 0.03;
	p = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * p;
	vec2 q = p * vec2(1.0, 1.6);
	float r = length(q);
	float a = atan(q.y, q.x);
	float arms = pow(max(0.0, 0.5 + 0.5 * sin(2.0 * a - log(r + 0.02) * 4.2)), 3.0);
	float dust = fbm(q * 9.0);
	float disc = exp(-r / 0.32);
	vec3 col = mix(DIM, HOT, arms) * arms * disc * (0.6 + dust) * 0.9;
	col += AMBER * exp(-r * r / 0.004) * 1.3;
	col += HOT * stars(q, 60.0, 0.06, 9.0) * arms * disc * 1.5;
	col += DIM * stars(p, 30.0, 0.04, 10.0) * 0.3;
	return col;
}

vec3 supercluster(vec2 p) {
	// Cosmic web: bright filaments where Voronoi cells meet, galaxies strung along them.
	vec2 g = p * 4.0 + vec2(time * 0.01, 0.0);
	vec2 i = floor(g);
	vec2 f = fract(g);
	float d1 = 9.0;
	float d2 = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y));
		vec2 pt = o + hash2(i + o) * 0.8 + 0.1 * sin(time * 0.2 + hash(i + o) * 6.0);
		float d = length(f - pt);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
	}
	float fil = exp(-sq((d2 - d1) / 0.05));
	vec3 col = mix(DIM, AMBER, 0.35) * fil * 0.55;
	col += HOT * fil * stars(p, 40.0, 0.07, 11.0) * 1.6;
	col += HOT * exp(-dot(p, p) / 0.0015) * 0.8;
	return col;
}

vec3 universe(vec2 p) {
	float r = length(p);
	vec3 col = supercluster(p * 2.2) * smoothstep(0.82, 0.6, r) * 0.7;
	float cmb = ring(r, 0.85, 0.035) * (0.5 + 0.8 * fbm(vec2(atan(p.y, p.x) * 6.0, time * 0.1)));
	col += mix(AMBER, HOT, 0.4) * cmb * 0.9;
	col += HOT * exp(-r * r / 0.0004);
	return col;
}

vec3 brane(vec2 p) {
	vec3 col = vec3(0.0);
	for (int k = 0; k < 7; k++) {
		float y = -0.5 + float(k) * 0.16;
		float wave = sin(p.x * 5.0 + time * 0.6 + float(k)) * 0.05 + sin(p.x * 11.0 - time * 0.9 + float(k) * 2.0) * 0.02;
		float sheet = exp(-sq((p.y - y - wave) / 0.006));
		col += mix(DIM, HOT, float(k) / 6.0) * sheet * 0.6;
	}
	// The other brane, closing in from above.
	float other = sin(p.x * 3.0 - time * 0.4) * 0.06 + 0.62;
	col += AMBER * exp(-sq((p.y - other) / 0.012)) * (0.6 + 0.3 * sin(time * 1.3));
	col += AMBER * exp(-sq((p.y - other) / 0.12)) * 0.08;
	col += universe(p * 2.6) * 0.5 * exp(-dot(p, p) * 8.0);
	return col;
}

vec3 scene(int k, vec2 p) {
	if (k <= 0) return city(p);
	if (k == 1) return earth(p);
	if (k == 2) return inner_system(p);
	if (k == 3) return outer_system(p);
	if (k == 4) return oort(p);
	if (k == 5) return neighbourhood(p);
	if (k == 6) return galaxy(p);
	if (k == 7) return supercluster(p);
	if (k == 8) return universe(p);
	return brane(p);
}

varying float fade;

void vertex() {
	// The screen's own fade (modulate alpha), so the journey can crossfade with the title.
	fade = COLOR.a;
}

void fragment() {
	vec2 p = (UV * res - res * 0.5) / res.y * 2.0 - focus * 2.0;
	p.y = -p.y;  // scenes are written with y up
	float v = clamp(view, 0.0, 9.0);
	int i = int(floor(v));
	float f = v - float(i);
	float breathe = 0.92 + 0.08 * sin(time * 0.8);
	// Ease the crossing so the scales settle when the view rests on a chapter.
	float e = f * f * (3.0 - 2.0 * f);
	// A scene is only evaluated while it shows: far outside its own scale a formula can
	// overflow, and inf * 0 is NaN (a black wedge), so a zero weight must not be multiplied.
	vec3 col = vec3(0.0);
	float w_near = 1.0 - smoothstep(0.55, 1.0, e);
	if (w_near > 0.001) {
		col += scene(i, p * pow(ZOOM, e)) * w_near;
	}
	float w_far = smoothstep(0.0, 0.6, e);
	if (i < 9 && w_far > 0.001) {
		col += scene(i + 1, p * pow(ZOOM, e - 1.0)) * w_far;
	}
	// Streaks of light flowing toward the centre while the view travels.
	float speed = abs(f - 0.5) < 0.49 ? sin(f * 3.14159) : 0.0;
	float a = atan(p.y, p.x);
	float streak = pow(max(0.0, noise(vec2(a * 30.0, 0.0))), 8.0) * smoothstep(0.0, 1.2, length(p));
	col += HOT * streak * speed * 0.35;
	// Motes drifting inward all the time: the screen never sits still.
	float motes = stars(p * (1.0 + fract(time * 0.05) * 0.5), 14.0, 0.05, 20.0) * 0.25;
	col += DIM * motes;
	float vignette = smoothstep(1.9, 0.4, length((UV - 0.5) * vec2(res.x / res.y, 1.0) * 2.0));
	col = col * breathe * vignette;
	col = col / (1.0 + col * 0.5);
	COLOR = vec4(col + vec3(0.018, 0.018, 0.02), fade);
}
