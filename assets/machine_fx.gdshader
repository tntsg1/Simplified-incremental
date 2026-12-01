shader_type canvas_item;
render_mode blend_premul_alpha;
// The lever's companions, drawn as light to the same standard (lever.gdshader), each on its own
// quad under the tube glass. mode 0: the core knock, 1: the last blow's reticle, 2: the code keys,
// 3: the jump throttle.
uniform int mode = 0;
uniform float time = 0.0;
// knock: hover 0..1, cool = cooldown left 0..1, ripple = shockwave progress (1 = none)
uniform float hover = 0.0;
uniform float cool = 0.0;
uniform float ripple = 1.0;
uniform float reach = 200.0;
uniform float implode = 1.0;  // the overload ending: its power falling back into the core (1 = none)
// last blow: size = the colossus's radius, left = time left 1..0
uniform float size = 60.0;
uniform float left = 1.0;
// code: the five directions, how many are done, the last press's pulse, and a wrong key's shake
uniform vec2 ways[8];
uniform int code_length = 5;
uniform int done = 0;
uniform float press = 0.0;
uniform float wrong = 0.0;
uniform float gap = 46.0;
uniform float gold = 0.0;  // the bonus keys: gold before they are pressed
uniform float red = 0.0;  // an enemy core's counter keys
uniform float keys_fade = 1.0;  // a string going, when the other one was taken
uniform float cold = 0.0;  // (the duel's right-hand player)
uniform float stamp = 0.0;  // the duel's right-hand keys: struck down into their seats instead of pulsing  // the duel's right-hand player: the same keys in ice instead of amber
// throttle: pull = handle travel 0..1, show = traced on 0..1, heat = under the hand, flash = engaged
uniform float pull = 0.0;
uniform float show = 1.0;
uniform float heat = 0.0;
uniform float flash = 0.0;

const vec3 AMBER = vec3(1.0, 0.76, 0.32);
const vec3 HOT = vec3(1.0, 0.94, 0.82);
const vec3 DEEP = vec3(0.95, 0.45, 0.12);
const vec3 STEEL = vec3(0.86, 0.87, 0.9);

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float line(float d, float width) {
	return smoothstep(width + 0.8, width - 0.3, abs(d));
}

// 1 on the first `fill` of `count` gapped arcs round the circle, from the top.
float segments(float angle, float count, float fill_gap) {
	float x = fract(angle * count);
	return smoothstep(fill_gap, fill_gap + 0.03, x) * smoothstep(1.0 - fill_gap, 1.0 - fill_gap - 0.03, x);
}

vec4 knock(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x) / TAU;
	vec3 glow = vec3(0.0);
	float k = 1.0 - cool;
	// The strike plate round the core: twelve machined segments, lit as it recharges.
	float turn = fract(a + 0.25);
	float segs = segments(fract(a + time * 0.02), 12.0, 0.08);
	float lit = step(turn, k);
	float shown = max(hover, 0.0);
	glow += mix(STEEL * 0.5, AMBER, lit) * line(r - 44.0, 1.4) * segs * shown;
	glow += STEEL * line(r - 50.0, 0.3) * 0.5 * shown;
	glow += AMBER * exp(-abs(r - 44.0) / 9.0) * 0.25 * lit * shown;
	for (int i = 0; i < 4; i++) {
		float q = fract(a + float(i) * 0.25 + time * 0.02);
		glow += STEEL * smoothstep(0.012, 0.004, abs(q)) * smoothstep(50.0, 51.0, r) * smoothstep(60.0, 59.0, r) * shown;
	}
	// The overload spent: its power closes back in, ring within ring, and goes into the core.
	if (implode < 1.0) {
		float e = implode * implode;
		float at = mix(reach + 40.0, 30.0, e);
		float fade = smoothstep(0.0, 0.15, implode) * (1.0 - smoothstep(0.86, 1.0, implode));
		glow += HOT * line(r - at, 1.8) * fade;
		glow += AMBER * step(at, r) * exp(-(r - at) / 42.0) * fade * 0.5;
		glow += AMBER * line(r - at * 1.32, 0.7) * fade * 0.7;
		glow += STEEL * line(r - at * 1.62, 0.4) * fade * 0.5;
		float streaks = smoothstep(0.3, 0.48, abs(fract(a * 36.0 + implode) - 0.5));
		glow += AMBER * streaks * smoothstep(at, at + 8.0, r) * smoothstep(at + 70.0, at + 8.0, r) * fade * 0.8;
		glow += HOT * exp(-r * r / 1800.0) * smoothstep(0.75, 1.0, implode) * (1.0 - smoothstep(0.92, 1.0, implode)) * 1.4;
	}
	// The blow: a hard metal ring running out to the edge of its reach, with a ringing trail.
	if (ripple < 1.0) {
		float e = 1.0 - (1.0 - ripple) * (1.0 - ripple);
		float at = mix(36.0, reach, e);
		float fade = 1.0 - ripple;
		glow += HOT * line(r - at, 1.6) * fade * 1.2;
		glow += AMBER * exp(-max(at - r, 0.0) / 30.0) * step(r, at) * fade * 0.5;
		glow += AMBER * line(r - at * 0.82, 0.6) * fade * 0.7;
		glow += STEEL * line(r - at * 0.66, 0.4) * fade * 0.5;
		float spokes = smoothstep(0.32, 0.5, abs(fract(a * 32.0) - 0.5));
		glow += AMBER * spokes * smoothstep(at, at - 8.0, r) * smoothstep(at - 46.0, at - 8.0, r) * fade * 0.8;
		glow += HOT * exp(-r * r / 2200.0) * fade * fade;
	}
	return vec4(glow, 0.0);
}

vec4 blow(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x) / TAU;
	vec3 glow = vec3(0.0);
	float k = clamp(left, 0.0, 1.0);
	float beat = 0.5 + 0.5 * sin(time * 16.0);
	float tight = size + 16.0;
	// Four heavy brackets close on the target as the seconds run out.
	float at = tight + 86.0 * k;
	float bracket = step(0.17, abs(fract(fract(a + time * 0.1) * 4.0) - 0.5));
	glow += AMBER * line(r - at, 2.2) * bracket * (0.8 + 0.3 * beat);
	glow += AMBER * exp(-abs(r - at) / 12.0) * bracket * 0.3;
	glow += STEEL * line(r - at - 9.0, 0.4) * 0.5;
	// A fine ranging scale, turning the other way.
	float ticks = smoothstep(0.34, 0.46, abs(fract(fract(a - time * 0.05) * 72.0) - 0.5));
	glow += STEEL * ticks * smoothstep(tight - 1.0, tight, r) * smoothstep(tight + 8.0, tight + 7.0, r) * 0.7;
	// The fuse: what is left of the two seconds.
	float fuse = step(fract(atan(p.x, -p.y) / TAU), k);
	glow += HOT * line(r - tight + 7.0, 1.6) * fuse;
	glow += AMBER * exp(-abs(r - tight + 7.0) / 8.0) * fuse * 0.35;
	// Sights pressing in from the four quarters.
	for (int i = 0; i < 4; i++) {
		float t = float(i) * TAU * 0.25;
		vec2 d = vec2(cos(t), sin(t));
		vec2 n = vec2(-d.y, d.x);
		float along = dot(p, d) - at - 6.0;
		float side = abs(dot(p, n));
		float mark = step(0.0, along) * step(along, 34.0) * step(side, 1.8 + along * 0.05);
		glow += HOT * mark;
	}
	// The thing about to go: a hot heart behind everything.
	glow += AMBER * exp(-r * r / (size * size * 1.4)) * (0.14 + 0.2 * beat);
	glow += HOT * exp(-r * r / (size * size * 0.1)) * (0.08 + 0.1 * beat);
	// The blow itself.
	if (ripple < 1.0) {
		float e = 1.0 - (1.0 - ripple) * (1.0 - ripple);
		float out_at = mix(size, reach, e);
		float fade = 1.0 - ripple;
		glow += HOT * line(r - out_at, 3.0) * fade * 1.4;
		glow += AMBER * step(r, out_at) * exp(-(out_at - r) / 60.0) * fade * 0.6;
	}
	return vec4(glow, 0.0);
}

float arrow(vec2 q, vec2 way, float s) {
	vec2 side = vec2(-way.y, way.x);
	vec2 u = vec2(abs(dot(q, side)), dot(q, way));
	vec2 n = normalize(vec2(s, s * 0.86));
	float head = max(dot(u - vec2(0.0, s), n), -u.y);
	float shaft = max(u.x - s * 0.34, abs(u.y + s * 0.45) - s * 0.45);
	return min(head, shaft);
}

vec4 code(vec2 p) {
	vec3 TINT = mix(AMBER, vec3(0.44, 0.83, 1.0), cold);
	vec3 body = vec3(0.0);
	vec3 glow = vec3(0.0);
	float alpha = 0.0;
	float shade = 0.0;
	float half_row = gap * float(code_length - 1) * 0.5;
	p.x += sin(wrong * 30.0) * wrong * 9.0;
	for (int i = 0; i < code_length; i++) {
		vec2 c = vec2(-half_row + gap * float(i), 0.0);
		vec2 q = p - c;
		vec2 seat = q;
		bool passed = i < done;
		bool next = i == done;
		float beat = 0.5 + 0.5 * sin(time * 9.0);
		float s = next ? 19.0 + beat : 16.0;
		if (i == done - 1) {
			s += press * 7.0 * (1.0 - stamp) - press * 4.0 * stamp;
			q.y -= press * 5.0 * stamp;
		}
		float d = arrow(q, ways[i], s);
		float fill = smoothstep(0.9, -0.9, d);
		shade = max(shade, 0.6 * exp(-max(d, 0.0) / 9.0));
		if (passed) {
			float heart = clamp(0.5 - d / 12.0, 0.0, 1.0);
			body = mix(body, mix(TINT, HOT, heart), fill);
			glow += TINT * exp(-max(d, 0.0) / 9.0) * 0.55;
		} else if (next) {
			// The key to press now: a bright frame and nothing inside, so the eye is not pulled to the empty ones.
			vec3 rim = mix(mix(HOT, TINT, gold), vec3(1.0, 0.35, 0.25), red);
			// Gold row (TODO 346): the next key is the one filled gold, the waiting ones stay dark.
			body = mix(body, mix(vec3(0.04), TINT * (0.75 + 0.25 * beat), gold), fill);
			glow += rim * line(d + 0.8, 1.1) * (1.1 + 0.4 * beat);
			glow += rim * exp(-max(d, 0.0) / 7.0) * (0.12 + 0.18 * beat);
		} else {
			body = mix(body, mix(mix(vec3(0.06), TINT * 0.16, gold), vec3(0.55, 0.08, 0.05), red), fill);
			glow += vec3(1.0, 0.2, 0.12) * line(d + 0.6, 0.6) * 0.8 * red;
			glow += mix(STEEL, TINT * 0.7, gold) * line(d + 0.6, 0.6) * 0.75;
		}
		alpha = max(alpha, fill);
		// A seating mark below each key.
		float pad = smoothstep(1.2, 0.2, abs(seat.y - 31.0)) * smoothstep(14.0, 13.0, abs(seat.x));
		glow += (passed ? TINT : STEEL * 0.45) * pad;
		if (i == done - 1 && press > 0.0) {
			float ring = 20.0 + (1.0 - press) * 34.0;
			glow += TINT * line(length(q) - ring, 1.0) * press * (1.0 - stamp);
			// Struck home: the seat flashes and a flat burst runs out along it.
			glow += TINT * pad * press * 4.0 * stamp;
			glow += TINT * exp(-abs(seat.y - 31.0) / 2.5) * smoothstep(16.0 + (1.0 - press) * 26.0, 0.0, abs(seat.x)) * press * 1.6 * stamp;
		}
	}
	float out_a = 1.0 - (1.0 - alpha) * (1.0 - shade * (1.0 - alpha));
	return vec4(body * alpha + glow, out_a) * keys_fade;
}

vec4 throttle(vec2 p) {
	const float H = 206.0;
	const float W = 16.0;
	float hy = mix(186.0, -186.0, pull);
	float sweep = mix(240.0, -240.0, show);
	float shown = smoothstep(sweep - 6.0, sweep + 6.0, p.y);
	float head = exp(-abs(p.y - sweep) / 9.0) * (1.0 - step(1.0, show));
	vec3 body = vec3(0.0);
	vec3 glow = vec3(0.0);
	float alpha = 0.0;
	// The rail: machined steel with a rack cut down both sides.
	vec2 b = abs(p) - vec2(W, H) + 9.0;
	float d = length(max(b, 0.0)) + min(max(b.x, b.y), 0.0) - 9.0;
	float inside = smoothstep(0.9, -0.9, d);
	float x = abs(p.x);
	float lit = 0.05 + 0.06 * (1.0 - (p.x / W) * (p.x / W));
	vec3 steel = vec3(lit) * vec3(0.98, 0.98, 1.03);
	float rack = step(8.5, x) * step(x, 14.0) * smoothstep(0.34, 0.1, abs(fract(p.y / 6.0) - 0.5));
	steel += STEEL * rack * 0.3;
	float channel = smoothstep(5.0, 4.0, x);
	steel = mix(steel, vec3(0.012), channel);
	body = steel;
	alpha = inside;
	glow += STEEL * line(d + 0.9, 0.7) * 0.8 * inside;
	glow += STEEL * line(x - 5.0, 0.2) * 0.3 * inside;
	// The live channel below the handle, and the arrows above it, climbing to the stop.
	float lit_part = smoothstep(hy - 2.0, hy + 2.0, p.y) * smoothstep(1.0, 0.0, d);
	float core_line = exp(-p.x * p.x / 7.0);
	float flow = 0.7 + 0.3 * sin(p.y * 0.3 + time * 13.0);
	glow += mix(DEEP, AMBER, core_line) * core_line * lit_part * (0.7 + 0.9 * flow);
	glow += HOT * exp(-p.x * p.x / 1.8) * lit_part * flow * 0.8;
	glow += AMBER * 0.18 * exp(-max(d, 0.0) / 16.0) * smoothstep(hy - 8.0, hy + 8.0, p.y);
	float ahead = smoothstep(hy - 34.0, hy - 56.0, p.y) * smoothstep(-192.0, -176.0, p.y) * step(x, 4.0);
	float beat = fract(p.y / 26.0 - x * 0.045 + time * 1.5);
	glow += AMBER * smoothstep(0.24, 0.08, abs(beat - 0.5)) * ahead * 0.85;
	// A detent mark either side at each fifth.
	for (int i = 1; i < 5; i++) {
		float my = mix(186.0, -186.0, float(i) / 5.0);
		float mark = smoothstep(1.6, 0.8, abs(p.y - my)) * smoothstep(W + 3.0, W + 4.0, x) * smoothstep(W + 21.0, W + 20.0, x);
		alpha = max(alpha, mark);
		glow += (hy < my ? AMBER : STEEL * 0.8) * mark;
	}
	// The stop at the top breathes.
	vec2 stop_at = vec2(0.0, -186.0);
	float sd = length(p - stop_at);
	float breath = 0.6 + 0.4 * sin(time * 4.0);
	glow += AMBER * line(sd - 15.0, 1.1) * (0.8 + 0.2 * breath);
	glow += HOT * exp(-sd * sd / 18.0) * (0.3 + 0.5 * breath);
	glow += AMBER * exp(-max(sd - 15.0, 0.0) / 14.0) * 0.28 * (0.5 + 0.5 * breath);
	float ping = fract(time * 0.8);
	glow += AMBER * line(sd - 15.0 - ping * 30.0, 0.6) * (1.0 - ping) * 0.5;
	body *= shown;
	alpha *= shown;
	glow *= shown;
	// The T-handle.
	vec2 q = p - vec2(0.0, hy);
	vec2 c = abs(q) - vec2(94.0, 17.0) + 11.0;
	float hd = length(max(c, 0.0)) + min(max(c.x, c.y), 0.0) - 11.0;
	float hin = smoothstep(0.9, -0.9, hd) * step(0.6, show);
	if (hin > 0.0) {
		float top_light = 0.5 - 0.5 * q.y / 17.0;
		vec3 grip = vec3(0.05 + 0.05 * top_light);
		float knurl = step(44.0, abs(q.x)) * step(abs(q.x), 88.0) * step(abs(q.y), 12.0);
		float cuts = smoothstep(0.0, 0.6, sin((q.x + q.y) * 1.6) * sin((q.x - q.y) * 1.6));
		grip += STEEL * knurl * cuts * (0.14 + 0.2 * top_light);
		body = mix(body, grip, hin);
		alpha = max(alpha, hin);
		glow *= 1.0 - hin;
	}
	vec3 edge = mix(STEEL, AMBER, clamp(heat + step(0.02, pull), 0.0, 1.0));
	float on = step(0.6, show);
	glow += edge * line(hd + 0.9, 1.0) * on;
	glow += STEEL * line(hd + 5.0, 0.25) * 0.3 * on;
	float cd = length(q);
	float core_on = 0.5 + 0.5 * clamp(heat + pull, 0.0, 1.0);
	glow += STEEL * line(cd - 11.0, 0.7) * 0.9 * on;
	glow += mix(AMBER, HOT, exp(-cd * cd / 9.0)) * exp(-cd * cd / 36.0) * core_on * 1.5 * on;
	glow += AMBER * exp(-max(hd, 0.0) / 18.0) * (0.1 + 0.4 * heat) * on;
	// The time left, closing in on the handle from both ends of a thin line under it.
	float bar = smoothstep(1.4, 0.6, abs(q.y - 30.0)) * step(abs(q.x), 94.0 * left);
	glow += AMBER * bar * on * step(0.0, left - 0.001);
	glow += AMBER * head;
	// Engaged: the whole rail flares, hard.
	glow += HOT * flash * (0.6 * inside + exp(-max(d, 0.0) / 30.0) + exp(-max(hd, 0.0) / 40.0));
	float shade = 0.5 * exp(-max(min(d, hd), 0.0) / 24.0) * shown;
	alpha = clamp(alpha, 0.0, 1.0);
	return vec4(body * alpha + glow, 1.0 - (1.0 - alpha) * (1.0 - shade));
}

void fragment() {
	if (mode == 3) {
		COLOR = throttle(local);
	} else if (mode == 0) {
		COLOR = knock(local);
	} else if (mode == 1) {
		COLOR = blow(local);
	} else {
		COLOR = code(local);
	}
}
