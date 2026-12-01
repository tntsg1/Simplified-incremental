shader_type canvas_item;
render_mode blend_premul_alpha;
// The overload's lever, drawn as light like the game's other showpieces: one quad, working in
// the lever's own units (lever_art.gd: the crescent's middle at the origin, its centre of
// curvature down +Y). Machined edges, a graduated rack, a live channel that fills as it is
// hauled, a knurled knob. It sits under the tube glass, so the screen's filter reaches it.
uniform float time = 0.0;
uniform float pull = 0.0;    // handle travel 0..1
uniform float energy = 0.0;  // how much of the channel is lit 0..1
uniform float reveal = 1.0;  // sweeps in along the arc
uniform float heat = 0.0;    // under the hand
uniform float flash = 0.0;   // the lock
uniform float wait = 0.0;    // the time left, as a ring round the knob (0 hides it)
uniform float guide = 1.0;   // the chevrons running ahead of the handle
uniform float kick = 0.0;    // a notch jolts the handle

const float R = 250.0;
const float SPAN = 1.68;
const float KNOB = 32.0;
const vec3 AMBER = vec3(1.0, 0.76, 0.32);
const vec3 HOT = vec3(1.0, 0.94, 0.82);
const vec3 DEEP = vec3(0.95, 0.45, 0.12);
const vec3 STEEL = vec3(0.86, 0.87, 0.9);

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float hash(float x) {
	return fract(sin(x * 91.17) * 43758.5453);
}

float half_width(float t) {
	float k = clamp(t, 0.0, 1.0);
	return mix(20.0, 6.0, k * k);
}

vec2 arc_at(float t) {
	float a = -1.5707963 + SPAN * (0.5 - t);
	return vec2(cos(a), sin(a)) * R + vec2(0.0, R);
}

float line(float d, float width) {
	return smoothstep(width + 0.8, width - 0.3, abs(d));
}

float segment(vec2 p, vec2 a, vec2 b, float ra, float rb) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h) - mix(ra, rb, h);
}

void fragment() {
	vec2 p = local;
	vec2 v = p - vec2(0.0, R);
	float r = length(v);
	float a = atan(v.y, v.x);
	if (a > 1.5707963) {
		a -= 6.2831853;
	}
	float t = 0.5 - (a + 1.5707963) / SPAN;
	float tc = clamp(t, 0.0, 1.0);
	float w = half_width(t);
	float across = r - R;
	float u = across / w;
	float end = max(-t, t - 1.0) * SPAN * R;
	float over = max(end, 0.0);
	vec2 corner = vec2(abs(across) - w, end) + 11.0;
	float d = length(max(corner, 0.0)) + min(max(corner.x, corner.y), 0.0) - 11.0;
	float head = reveal * 1.08;
	float shown = smoothstep(head, head - 0.05, tc);
	float front = exp(-abs(tc - head) * 26.0) * (1.0 - smoothstep(0.97, 1.0, reveal));

	vec3 body = vec3(0.0);
	float alpha = 0.0;
	vec3 glow = vec3(0.0);

	// A soft shadow lifts it off a crowded field; there is no frame.
	float shade = 0.5 * exp(-max(d, 0.0) / 24.0) * shown;

	// The crescent: dark machined steel, brushed along its length, lit along the outer edge.
	float inside = smoothstep(0.9, -0.9, d);
	if (inside > 0.0) {
		float brushed = hash(floor(tc * 1400.0) + floor(u * 4.0) * 17.0) * 0.016;
		float lit = 0.05 + 0.055 * (1.0 - u * u) + 0.05 * smoothstep(-0.2, 1.0, u) + brushed;
		vec3 steel = vec3(lit) * vec3(0.98, 0.98, 1.03);
		// Engraved rack along the back of the crescent.
		float rack = step(0.42, u) * step(u, 0.9);
		float teeth = fract(tc * 96.0);
		float major = step(fract(tc * 19.2 + 0.02), 0.2 / 1.0);
		float cut = smoothstep(0.34, 0.1, abs(teeth - 0.5)) * rack;
		steel += STEEL * cut * mix(0.14, 0.34, major);
		// The channel down the middle.
		float channel = smoothstep(0.34, 0.26, abs(u));
		steel = mix(steel, vec3(0.012), channel);
		float seam = line(abs(u) - 0.33, 0.04) * 0.5;
		steel += STEEL * seam * 0.3;
		body = steel;
	}
	alpha = inside;
	// Machined edges: a bright chamfer and a fine inner line.
	glow += STEEL * line(d + 0.9, 0.7) * (0.62 + 0.32 * smoothstep(-1.0, 1.0, u)) * inside;
	glow += STEEL * line(d + 4.5, 0.25) * 0.2 * inside;

	// The live channel behind the handle.
	float within = smoothstep(1.0, 0.0, d);
	float lit_to = smoothstep(energy + 0.006, energy - 0.006, tc) * within;
	if (energy > 0.0) {
		float channel = exp(-u * u / 0.05);
		float flow = 0.72 + 0.28 * sin(tc * 64.0 - time * 13.0);
		glow += mix(DEEP, AMBER, channel) * channel * lit_to * (0.65 + 0.9 * flow);
		glow += HOT * exp(-u * u / 0.012) * lit_to * flow * 0.8;
	}
	if (energy > 0.0) {
		float ends = smoothstep(26.0, 0.0, over);
		glow += AMBER * 0.2 * exp(-max(d, 0.0) / 15.0) * smoothstep(energy + 0.01, energy - 0.01, tc) * ends;
	}
	// Chevrons run ahead of the handle, toward the seat.
	if (guide > 0.0) {
		float ahead = smoothstep(pull + 0.03, pull + 0.09, tc) * smoothstep(1.0, 0.94, tc);
		float beat = fract(tc * 15.0 + abs(u) * 0.55 - time * 1.5);
		float chevron = smoothstep(0.26, 0.08, abs(beat - 0.5)) * step(abs(u), 0.3) * within;
		float fall = 0.35 + 0.65 * smoothstep(pull, 1.0, tc);
		glow += AMBER * chevron * ahead * fall * guide * 0.75;
	}
	// A notch mark at each fifth, lit once passed.
	for (int i = 1; i < 5; i++) {
		float k = float(i) / 5.0;
		float near = abs(t - k) * SPAN * R;
		float reach = -across - w;
		float mark = smoothstep(1.7, 0.8, near) * smoothstep(2.0, 3.0, reach) * smoothstep(16.0, 15.0, reach);
		alpha = max(alpha, mark);
		glow += (tc <= pull ? AMBER : STEEL * 0.8) * mark;
	}

	// The seat at the tip breathes, so the eye knows where this is going.
	vec2 seat = arc_at(1.0);
	float sd = length(p - seat);
	float breath = 0.6 + 0.4 * sin(time * 4.0);
	float disc = smoothstep(14.0, 12.5, sd);
	body = mix(body, vec3(0.03), disc);
	alpha = max(alpha, disc);
	glow += AMBER * line(sd - 14.0, 1.1) * (0.8 + 0.2 * breath);
	glow += AMBER * line(sd - 7.0, 0.5) * 0.7;
	glow += HOT * exp(-sd * sd / 16.0) * (0.3 + 0.5 * breath);
	glow += AMBER * exp(-max(sd - 14.0, 0.0) / 13.0) * 0.26 * (0.5 + 0.5 * breath);
	float ping = fract(time * 0.8);
	glow += AMBER * line(sd - 14.0 - ping * 26.0, 0.6) * (1.0 - ping) * 0.5 * guide;

	// Everything above sweeps in; the sweep has a bright head.
	body *= shown;
	alpha *= shown;
	glow *= shown;
	glow += AMBER * front * exp(-max(d, 0.0) / 8.0) * smoothstep(18.0, 0.0, over);

	// The handle: its arm reaches in from the knob toward the core.
	vec2 pk = arc_at(pull);
	vec2 out_dir = normalize(pk - vec2(0.0, R));
	vec2 along = vec2(-out_dir.y, out_dir.x);
	pk += along * kick * 3.0;
	vec2 foot = pk - out_dir * 94.0;
	float arm = segment(p, pk, foot, 13.0, 6.5);
	float grip = reveal > 0.5 ? 1.0 : 0.0;
	float arm_in = smoothstep(0.9, -0.9, arm) * grip;
	if (arm_in > 0.0) {
		float side = dot(p - pk, along) / 12.0;
		vec3 steel = vec3(0.06 + 0.07 * (1.0 - side * side));
		body = mix(body, steel, arm_in);
		alpha = max(alpha, arm_in);
		glow *= 1.0 - arm_in;
		float slot = segment(p, pk - out_dir * 40.0, foot + out_dir * 14.0, 2.4, 1.6);
		body = mix(body, vec3(0.01), smoothstep(0.6, -0.6, slot) * arm_in);
		glow += STEEL * line(slot, 0.3) * 0.35 * arm_in;
	}
	glow += STEEL * line(arm + 0.9, 0.7) * 0.75 * grip;
	float fd = length(p - foot);
	float foot_in = smoothstep(7.5, 6.5, fd) * grip;
	body = mix(body, vec3(0.05), foot_in);
	alpha = max(alpha, foot_in);
	glow += STEEL * line(fd - 7.0, 0.7) * 0.8 * grip;
	glow += mix(STEEL, AMBER, step(0.001, pull)) * exp(-fd * fd / 6.0) * 0.8 * grip;

	// The knob: knurled rim, bevels, a fine-turned face, a live centre.
	vec2 q = p - pk;
	float kd = length(q);
	float kin = smoothstep(KNOB + 0.8, KNOB - 0.8, kd) * grip;
	if (kin > 0.0) {
		vec2 n = q / max(kd, 0.001);
		float rim_light = 0.5 + 0.5 * dot(n, vec2(-0.6, -0.8));
		float turned = 0.045 + 0.03 * rim_light + 0.012 * sin(kd * 2.6);
		vec3 face = vec3(turned);
		float angle = atan(q.y, q.x) + pull * 9.0;
		float knurl = smoothstep(23.5, 24.5, kd) * smoothstep(0.1, 0.55, sin(angle * 28.0) * sin(kd * 1.4 + angle * 12.0) + 0.2);
		face += STEEL * knurl * (0.13 + 0.25 * rim_light);
		// Three bolts hold the face.
		for (int i = 0; i < 3; i++) {
			float b = float(i) * 2.0943951 + pull * 6.0 + 0.5;
			float bd = length(q - vec2(cos(b), sin(b)) * 17.5);
			face = mix(face, vec3(0.02), smoothstep(3.2, 2.4, bd));
		}
		body = mix(body, face, kin);
		alpha = max(alpha, kin);
		glow *= 1.0 - kin;
		for (int i = 0; i < 3; i++) {
			float b = float(i) * 2.0943951 + pull * 6.0 + 0.5;
			float bd = length(q - vec2(cos(b), sin(b)) * 17.5);
			glow += STEEL * line(bd - 2.8, 0.4) * 0.6 * kin;
		}
	}
	vec3 edge = mix(STEEL, AMBER, clamp(heat + step(0.001, pull), 0.0, 1.0));
	glow += edge * line(kd - KNOB + 0.8, 1.0) * grip;
	glow += edge * line(kd - 24.0, 0.4) * 0.55 * grip;
	glow += STEEL * line(kd - 11.0, 0.8) * 0.85 * grip;
	float core_lit = 0.45 + 0.55 * clamp(heat + energy, 0.0, 1.0);
	glow += mix(AMBER, HOT, exp(-kd * kd / 9.0)) * exp(-kd * kd / 34.0) * core_lit * 1.5 * grip;
	glow += AMBER * exp(-max(kd - KNOB, 0.0) / 17.0) * (0.1 + 0.4 * heat) * grip;

	// The time left, as a thin ring round the knob.
	if (wait > 0.0) {
		float turn = fract(atan(q.x, -q.y) / 6.2831853);
		glow += AMBER * line(kd - KNOB - 8.0, 0.8) * step(turn, wait) * grip;
	}

	// The lock: the whole lever flares.
	glow += HOT * flash * (0.5 * inside + exp(-max(d, 0.0) / 26.0) * 0.8);
	glow += HOT * flash * exp(-max(kd - KNOB, 0.0) / 34.0) * grip;

	alpha = clamp(alpha, 0.0, 1.0);
	float a_out = 1.0 - (1.0 - alpha) * (1.0 - shade);
	vec3 rgb = body * alpha + glow;
	COLOR = vec4(rgb, a_out);
}
