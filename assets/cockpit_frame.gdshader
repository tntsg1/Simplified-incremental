shader_type canvas_item;
// The command deck around the glass (cockpit.gd sets the uniforms). Drawn in screen pixels:
// a top bezel with a hanging nameplate, two slim pillars and the deck below, all as one SDF,
// shaded with bevels lit by a lamp that follows the cursor. Four builds as the war grows:
// 0 ground command post (gunmetal, bolts, hazard stripes), 1 orbital station (graphite,
// panel seams, cool LED strips), 2 starship bridge (black glass, titanium trims, flowing amber
// lines), 3 cosmic console (the frame dissolves into a glowing lattice over starlight).
// `morph` sweeps a new build in from the top; `from_tier` is the one it replaces.

uniform vec2 view_size = vec2(1600.0, 900.0);
uniform float top_h = 26.0;
uniform float side_w = 18.0;
uniform float deck_h = 120.0;
uniform float plate_w = 380.0;
uniform float plate_h = 30.0;
uniform float tier = 0.0;
uniform float from_tier = 0.0;
uniform float morph = 1.0;          // 0..1 the new build sweeping in
uniform float time = 0.0;
uniform vec2 mouse = vec2(800.0, 450.0);
uniform float heat = 0.0;           // overload: lamps run hot
uniform float alarm = 0.0;          // breach: lamps flash red
uniform float converge = 0.0;       // ultimate ready: light runs along the deck lip to q_x
uniform float q_x = 800.0;
uniform float wave_beat = 0.0;      // a new wave: the nameplate sweeps

const vec3 AMBER = vec3(1.0, 0.79, 0.30);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }

// Signed distance to a box with chamfered corners (negative inside).
float sd_chamfer(vec2 p, vec2 half_size, float ch) {
	vec2 q = abs(p) - half_size;
	float box = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	float cut = (q.x + q.y + ch) * 0.70710678;
	return max(box, cut);
}

// Distance into the frame (positive in the frame, negative in the glass opening).
float frame_d(vec2 p) {
	vec2 lo = vec2(side_w, top_h);
	vec2 hi = vec2(view_size.x - side_w, view_size.y - deck_h);
	float window = sd_chamfer(p - (lo + hi) * 0.5, (hi - lo) * 0.5, 30.0);
	// The nameplate hangs from the top bezel (a trapezoid).
	float cx = abs(p.x - view_size.x * 0.5);
	float plate = max(cx - (plate_w * 0.5 - max(p.y - top_h, 0.0) * 0.9), p.y - (top_h + plate_h));
	return max(window, -plate);
}

vec3 build(float t, vec2 p, float d, vec2 n, float lit, out float alpha) {
	alpha = 1.0;
	bool deck = p.y > view_size.y - deck_h - 2.0;
	float lip = 1.0 - smoothstep(0.0, 5.0, d);            // bevel next to the glass
	float outer = smoothstep(0.0, 3.0, min(min(p.x, view_size.x - p.x), min(p.y, view_size.y - p.y)));
	vec3 col;
	if (t < 0.5) {
		// Ground command post: gunmetal with scratches, bolts, hazard stripes on the deck lip.
		float grain = fbm(p * vec2(0.6, 0.05)) * 0.5 + fbm(p * 0.08) * 0.5;
		col = vec3(0.13, 0.14, 0.15) * (0.75 + 0.5 * grain);
		float scratch = smoothstep(0.985, 1.0, noise(p * vec2(0.02, 0.9) + 3.0));
		col += scratch * 0.06;
		vec2 b = mod(p, vec2(64.0)) - 32.0;
		float bolt = smoothstep(3.6, 2.4, length(b)) * step(4.0, d);
		col = mix(col, vec3(0.32), bolt * 0.8);
		if (deck) {
			float lip_y = p.y - (view_size.y - deck_h);
			float stripe = step(0.5, fract((p.x + lip_y) / 22.0)) * (1.0 - smoothstep(6.0, 10.0, lip_y));
			col = mix(col, AMBER * 0.55, stripe * 0.55);
		}
	} else if (t < 1.5) {
		// Orbital station: graphite composite, panel seams, a cool LED strip along the glass.
		col = vec3(0.105, 0.115, 0.125) * (0.85 + 0.3 * fbm(p * 0.03));
		vec2 cell = abs(mod(p + vec2(40.0, 0.0), vec2(160.0, 56.0)) - vec2(80.0, 28.0));
		float seam = smoothstep(1.2, 0.0, min(80.0 - cell.x, 28.0 - cell.y));
		col -= seam * 0.05;
		col += vec3(0.75, 0.88, 1.0) * smoothstep(3.5, 1.5, abs(d - 6.0)) * 0.35;
	} else if (t < 2.5) {
		// Starship bridge: black glass with a sky reflection, titanium trims, flowing amber lines.
		col = vec3(0.035, 0.04, 0.05) + vec3(0.05) * smoothstep(0.0, 1.0, 1.0 - p.y / view_size.y);
		col += vec3(0.33, 0.35, 0.38) * smoothstep(1.0, 0.0, abs(d - 9.0)) * 0.6;
		float run = fract((p.x + p.y) / 220.0 - time * 0.35);
		col += AMBER * smoothstep(1.4, 0.0, abs(d - 14.0)) * (0.25 + 0.75 * smoothstep(0.9, 1.0, run));
	} else {
		// Cosmic console: the housing thins to a lattice of light over starlight.
		vec2 g = vec2(p.x / 40.0 + p.y / 69.28, p.y / 34.64);
		vec2 cell = fract(g);
		float line_d = min(min(cell.x, 1.0 - cell.x) * 40.0, min(cell.y, 1.0 - cell.y) * 34.64);
		float node_d = length(min(cell, 1.0 - cell) * vec2(40.0, 34.64));
		float stars = step(0.996, hash(floor(p / 2.0))) * (0.5 + 0.5 * sin(time * 2.0 + hash(floor(p)) * 6.0));
		col = vec3(0.02, 0.02, 0.035) + vec3(0.9, 0.85, 1.0) * stars * 0.6;
		float shimmer = 0.6 + 0.4 * sin(time * 0.8 + p.x * 0.012 - p.y * 0.008);
		col += AMBER * smoothstep(0.8, 0.0, line_d) * 0.07 * shimmer;
		col += AMBER * smoothstep(2.6, 0.5, node_d) * 0.45 * shimmer;
		float wisp = fbm(p * 0.01 + time * 0.05);
		alpha = clamp(0.55 + 0.45 * smoothstep(40.0, 4.0, d) + wisp * 0.2, 0.0, 1.0);
	}
	// Bevel: the lip by the glass catches the light, the outer edge falls into shadow.
	col += vec3(0.9, 0.85, 0.75) * lip * 0.22 * (0.45 + lit);
	col *= mix(0.55, 1.0, outer);
	// The cursor lamp: a soft specular on the housing near the cursor.
	col += vec3(1.0, 0.92, 0.8) * lit * 0.12;
	return col;
}

void fragment() {
	vec2 p = UV * view_size;
	float d = frame_d(p);
	if (d < -1.0) {
		discard;
	}
	float cover = smoothstep(-1.0, 0.5, d);
	// Surface normal from the distance field for the cursor lamp.
	vec2 e = vec2(1.0, 0.0);
	vec2 n = normalize(vec2(frame_d(p + e.xy) - frame_d(p - e.xy), frame_d(p + e.yx) - frame_d(p - e.yx)) + 1e-5);
	vec2 to_m = mouse - p;
	float lit = exp(-dot(to_m, to_m) / (2.0 * 180.0 * 180.0)) * (0.6 + 0.4 * max(dot(-n, normalize(to_m + 1e-3)), 0.0));
	float a_new; float a_old;
	vec3 now = build(tier, p, d, n, lit, a_new);
	vec3 col = now; float alpha = a_new;
	if (morph < 1.0) {
		// The new build sweeps in from the top, a bright seam leading it.
		vec3 old = build(from_tier, p, d, n, lit, a_old);
		float front = morph * (view_size.y + 120.0) - 60.0;
		float k = smoothstep(front + 30.0, front - 30.0, p.y + fbm(p * 0.05) * 40.0);
		col = mix(old, now, k);
		alpha = mix(a_old, a_new, k);
		col += AMBER * smoothstep(18.0, 0.0, abs(p.y - front)) * (1.0 - morph) * 1.4;
	}
	// Lamp strip along the glass edge: idle glow, overload heat, breach alarm.
	float strip = smoothstep(2.0, 0.0, abs(d - 3.0));
	vec3 lamp = AMBER * (0.18 + 0.6 * heat * (0.7 + 0.3 * sin(time * 12.0 - p.y * 0.05)));
	lamp = mix(lamp, vec3(1.0, 0.18, 0.1), alarm);
	col += lamp * strip;
	// The ultimate is ready: light runs along the deck lip from both ends to the Q key.
	float deck_top = view_size.y - deck_h;
	if (converge > 0.001 && abs(p.y - deck_top) < 6.0) {
		float span = max(q_x, view_size.x - q_x);
		float run = fract(time * 0.7);
		float pos = abs(p.x - q_x) / span;
		col += AMBER * smoothstep(0.08, 0.0, abs(pos - (1.0 - run))) * converge * 1.2 * smoothstep(6.0, 0.0, abs(p.y - deck_top));
	}
	// A new wave: the nameplate's lip sweeps with light.
	if (wave_beat > 0.001 && p.y < top_h + plate_h + 4.0 && abs(p.x - view_size.x * 0.5) < plate_w * 0.5) {
		float sx = (p.x - view_size.x * 0.5) / plate_w + 0.5;
		col += AMBER * smoothstep(0.06, 0.0, abs(sx - (1.0 - wave_beat))) * 0.9;
	}
	COLOR = vec4(col, alpha * cover);
}
