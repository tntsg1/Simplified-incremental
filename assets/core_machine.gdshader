shader_type canvas_item;
render_mode blend_premul_alpha;
// The engine inside the defense core, drawn as heavy solid metal: turned steel with a conic sheen,
// bevels and a key light from the upper left, every part casting a soft shadow on the casting below
// it, and amber only where the machine is live. core_forge.gd lays it out; each part is two vec4:
//   a = x, y, radius, teeth (a cylinder: its heading; a rod, belt or strut: x1, y1, x2, y2)
//   b = angle (a rod: half width, negative for a plain one with no bosses; a belt: its run),
//       kind (0 gear, 1 ring gear, 2 turbine, 3 etched scale or socket, 4 cylinder, 5 knob, 6 rod,
//       7 belt, 8 strut, 9 block), lit 0..1, depth 0..1 (0 back, 1 front)
// Earlier parts sit behind later ones. Local units are the forge's.
uniform vec4 a[96];
uniform vec4 b[96];
uniform int count = 0;
uniform float time = 0.0;
uniform float power = 0.0;  // the engine: 0 still .. 1 at full speed
uniform float open = 1800.0;  // the hexagon the machine fills: the core's own heart
uniform float flash = 0.0;
uniform vec3 guide = vec3(0.0);  // a chevron ring round the part in hand: x, y, radius
uniform float guide_on = 0.0;
uniform vec2 rail = vec2(690.0, 410.0);  // the square main the controls stand on
uniform vec3 rail_lit = vec3(0.0, 1.0, 0.0);  // start angle, direction, turns lit so far 0..1
uniform float bare = 0.0;  // 1 for one control out on the battlefield: no bed, no main, only its parts and shadow
uniform float fade = 1.0;  // the same, coming up and going away

const vec3 AMBER = vec3(1.0, 0.76, 0.32);
const vec3 HOT = vec3(1.0, 0.94, 0.82);
const vec3 DEEP = vec3(0.95, 0.45, 0.12);
const vec3 STEEL = vec3(0.80, 0.82, 0.86);
const vec3 RED = vec3(1.0, 0.16, 0.08);
const vec2 KEY_LIGHT = vec2(-0.6, -0.8);
const vec2 SHADOW = vec2(9.0, 13.0);

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float line(float d, float width) {
	return smoothstep(width + 0.8, width - 0.3, abs(d));
}

float hex(vec2 p) {
	p = abs(p);
	return max(dot(p, vec2(0.866, 0.5)), p.y);
}

// The bright streaks turned steel throws, fixed to the light whatever the part's rotation.
float sheen(float angle) {
	float c = cos(angle * 2.0 + 0.8);
	return c * c * c * c;
}

float seg(vec2 p, vec2 from, vec2 to) {
	vec2 span = to - from;
	float h = clamp(dot(p - from, span) / max(dot(span, span), 1.0), 0.0, 1.0);
	return length(p - from - span * h);
}

void fragment() {
	vec2 p = local;
	float r0 = length(p);
	vec3 col = vec3(0.0);
	vec3 glow = vec3(0.0);
	float cover = 0.0;  // bare: how much of the field behind is hidden
	// The bed casting: dark iron, hex-panelled seams, a warm pool of light round the engine.
	if (bare < 0.5) {
		col = vec3(0.034, 0.035, 0.040) * (1.0 + 0.5 * exp(-r0 / 520.0));
		float seam = fract(hex(p) / 210.0);
		col *= 1.0 - 0.45 * smoothstep(0.03, 0.0, abs(seam - 0.5));
		col += STEEL * 0.02 * smoothstep(0.018, 0.0, abs(seam - 0.47));
		float rivet = length((fract(p / 70.0) - 0.5) * 70.0);
		col += STEEL * 0.012 * smoothstep(3.0, 2.0, rivet) * (0.5 + 0.5 * sin(p.x * 0.01 + p.y * 0.013));
		glow = AMBER * exp(-r0 / 300.0) * (0.02 + 0.2 * power);
	}

	// The main: one heavy square pipe round the engine, its corners cut like the frame's, clamped
	// at even spacing, with the work done so far running along inside it.
	if (bare < 0.5) {
		vec2 q = p / rail;
		float box = max(abs(p.x) - rail.x, abs(p.y) - rail.y);
		float corner = (abs(p.x) + abs(p.y) - (rail.x + rail.y - 110.0)) * 0.7071;
		float d = max(box, corner);
		float sd = abs(d) - 11.0;
		float shadow_d = abs(d - 9.0) - 11.0;
		col *= 1.0 - 0.55 * exp(-max(shadow_d, 0.0) / 14.0);
		if (sd < 30.0) {
			float mask = smoothstep(0.9, -0.9, sd);
			float across = d / 11.0;
			float offset_a = across + 0.35;
			float tube = 0.05 + 0.13 * pow(max(1.0 - offset_a * offset_a, 0.0), 2.0);
			vec3 tube_col = vec3(tube);
			float turn = atan(q.y, q.x) / 6.2831853;
			float along = abs(p.x) - rail.x > abs(p.y) - rail.y ? p.y : p.x;
			float clamp_at = abs(fract(along / 110.0) - 0.5) * 110.0;
			float clamp_in = step(clamp_at, 8.0) * step(abs(d), 17.0);
			tube_col = mix(tube_col, vec3(0.16), clamp_in);
			col = mix(col, tube_col, max(mask, clamp_in));
			float travelled = fract((turn - rail_lit.x) * rail_lit.y);
			float lit_on = step(travelled, rail_lit.z);
			float pulse = 0.7 + 0.3 * sin(travelled * 90.0 - time * 8.0);
			glow += mix(DEEP, AMBER, exp(-across * across * 4.0)) * exp(-across * across * 3.0) * lit_on * pulse * mask;
			glow += AMBER * lit_on * exp(-max(sd, 0.0) / 14.0) * 0.14;
		}
	}

	for (int i = 0; i < count; i++) {
		vec4 pa = a[i];
		vec4 pb = b[i];
		int kind = int(pb.y + 0.5);
		float lit = pb.z;
		float tone = mix(0.55, 1.0, pb.w);
		vec3 part = vec3(0.0);
		float mask = 0.0;
		float shadow_d = 1000.0;
		vec3 add = vec3(0.0);

		if (kind >= 6) {
			vec2 from = pa.xy;
			vec2 to = pa.zw;
			vec2 span = to - from;
			float len = max(length(span), 1.0);
			vec2 way = span / len;
			float h = clamp(dot(p - from, way), 0.0, len);
			vec2 near_p = from + way * h;
			vec2 off = p - near_p;
			float dist = length(off);
			vec2 normal = vec2(-way.y, way.x);
			float side = dot(off, normal);
			bool bosses = pb.x >= 0.0;
			float width = kind == 6 || kind == 9 ? abs(pb.x) : (kind == 7 ? 8.0 : 26.0);
			float reach = width + 44.0;
			if (dist > reach && length(p - from) > reach && length(p - to) > reach) {
				continue;
			}
			float sd = dist - width;
			shadow_d = seg(p - SHADOW * mix(0.5, 1.0, pb.w), from, to) - width;
			mask = smoothstep(0.9, -0.9, sd);
			float across = clamp(side / width, -1.0, 1.0);
			float round_off = sqrt(max(1.0 - across * across, 0.0));
			float side_sign = across < 0.0 ? -1.0 : 1.0;
			float top = 0.5 + 0.5 * dot(normal * side_sign, KEY_LIGHT);
			if (kind == 6) {
				part = vec3(0.045 + 0.13 * round_off * round_off * round_off + 0.1 * top * (1.0 - round_off)) * tone;
				if (bosses) {
					float d0 = length(p - from);
					float d1 = length(p - to);
					float dn = min(d0, d1);
					float boss_r = width + 7.0;
					float boss = smoothstep(boss_r + 0.8, boss_r - 0.8, dn);
					vec2 boss_at = d0 < d1 ? from : to;
					vec2 n = (p - boss_at) / max(dn, 1.0);
					vec3 cap = vec3(0.1 + 0.22 * sheen(atan(n.y, n.x)) * smoothstep(0.0, boss_r, dn)) * tone;
					cap = mix(cap, vec3(0.018), smoothstep(boss_r * 0.5, boss_r * 0.42, dn));
					part = mix(part, cap, boss);
					mask = max(mask, boss);
					add += STEEL * line(dn - boss_r + 0.8, 0.5) * 0.4 * tone * (0.5 + 0.5 * dot(n, KEY_LIGHT));
				}
				add += AMBER * lit * exp(-across * across * 5.0) * mask * 0.9;
				add += AMBER * lit * exp(-max(sd, 0.0) / 12.0) * 0.16;
			} else if (kind == 7) {
				float run = fract(dot(p - from, way) / 20.0 - pb.x);
				float tooth = step(abs(run - 0.5), 0.26);
				part = vec3(0.022 + 0.05 * tooth * round_off) * tone;
				add += AMBER * lit * tooth * round_off * 0.5;
			} else if (kind == 9) {
				// A block: a solid machined slab with its corners cut, riveted at each corner.
				vec2 mid = p - (from + to) * 0.5;
				vec2 uv = abs(vec2(dot(mid, way), dot(mid, normal)));
				vec2 half_size = vec2(len * 0.5, width);
				float box = max(uv.x - half_size.x, uv.y - half_size.y);
				sd = max(box, (uv.x + uv.y - (half_size.x + half_size.y - 16.0)) * 0.7071);
				mask = smoothstep(0.9, -0.9, sd);
				part = vec3(0.075 + 0.2 * sheen(atan(mid.y, mid.x))) * tone;
				part *= 1.0 - 0.5 * line(sd + 9.0, 1.2);
				part = mix(part, vec3(0.24) * tone, smoothstep(6.0, 5.0, length(uv - half_size + vec2(20.0))));
				add += STEEL * line(sd + 0.9, 0.7) * 0.4 * tone;
				add += AMBER * lit * line(sd + 0.9, 1.2);
				add += AMBER * lit * exp(-max(sd, 0.0) / 12.0) * 0.16;
			} else {
				// A strut: an I-beam from the engine's frame out to a control.
				float web = step(abs(across), 0.62);
				part = mix(vec3(0.10 + 0.05 * top), vec3(0.035), web) * tone;
				float along = dot(p - from, way);
				float holes = length(vec2((fract(along / 62.0) - 0.5) * 62.0, side));
				part = mix(part, vec3(0.012), smoothstep(9.0, 8.0, holes) * web);
				float studs = length(vec2((fract(along / 30.0) - 0.5) * 30.0, abs(side) - 21.0));
				part += STEEL * smoothstep(2.6, 1.6, studs) * 0.3 * tone;
				add += STEEL * line(sd + 0.8, 0.4) * 0.25 * tone;
			}
		} else if (kind == 4) {
			// A finned cylinder, heading out along a.w, the piston working in its open throat.
			vec2 q = p - pa.xy;
			float r = pa.z;
			if (length(q) > r + 120.0) {
				continue;
			}
			vec2 way = vec2(cos(pa.w), sin(pa.w));
			vec2 side = vec2(-way.y, way.x);
			vec2 u = vec2(dot(q, way), dot(q, side));
			float hw = 40.0;
			vec2 box = abs(u) - vec2(r, hw);
			float sd = length(max(box, 0.0)) + min(max(box.x, box.y), 0.0);
			vec2 su = vec2(dot(q - SHADOW, way), dot(q - SHADOW, side));
			vec2 sb = abs(su) - vec2(r, hw);
			shadow_d = length(max(sb, 0.0)) + min(max(sb.x, sb.y), 0.0);
			mask = smoothstep(0.9, -0.9, sd);
			float ratio = clamp(u.y / hw, -1.0, 1.0);
			float round_off = sqrt(max(1.0 - ratio * ratio, 0.0));
			float fin = 0.5 + 0.5 * cos(u.x * 0.72);
			float side_sign = u.y < 0.0 ? -1.0 : 1.0;
			float lit_side = 0.5 + 0.5 * dot(side * side_sign, KEY_LIGHT);
			part = vec3(0.04 + (0.10 + 0.13 * fin) * round_off * round_off + 0.04 * lit_side) * tone;
			// The cylinder head: a solid cap with its ring of bolts.
			float head = smoothstep(r - 34.0, r - 33.0, u.x);
			part = mix(part, vec3(0.13 + 0.12 * round_off) * tone, head);
			float bolts = length(vec2(u.x - (r - 16.0), fract(u.y / 26.0 + 0.5) * 26.0 - 13.0));
			part = mix(part, vec3(0.22), smoothstep(5.0, 4.0, bolts) * head);
			// The throat, open at the crank end, with the piston going up and down in it.
			float stroke = sin(pb.x) * r * 0.42;
			float throat = step(u.x, -6.0 + r * 0.42) * step(abs(u.y), hw - 9.0) * step(-r, u.x);
			float crown = step(abs(u.x - stroke - 16.0), 18.0) * throat;
			float wall = smoothstep(0.0, 8.0, -(abs(u.y) - hw + 9.0));
			vec3 bore = vec3(0.01 + 0.02 * wall);
			part = mix(part, bore, throat);
			if (throat > 0.0 && crown <= 0.0 && u.x < stroke - 2.0) {
				// Below the piston the bore stands open and the connecting rod shows through.
				mask = 0.0;
			}
			if (crown > 0.0) {
				float rings = step(0.72, fract((u.x - stroke) / 11.0));
				part = vec3(0.16 + 0.12 * round_off - 0.1 * rings) * tone;
			}
			float swing = (sin(pb.x) - 1.0) * 3.0;
			float fired = exp(-swing * swing) * power;
			add += AMBER * head * fired * 0.35 * mask;
			add += AMBER * throat * exp(-max(u.x - stroke, 0.0) / 36.0) * step(stroke, u.x) * (0.05 + 0.7 * power) * mask;
			add += STEEL * line(sd + 0.8, 0.5) * 0.3 * tone;
		} else {
			vec2 q = p - pa.xy;
			float d = length(q);
			float r = pa.z;
			if (d > r * 1.3 + 50.0) {
				continue;
			}
			vec2 n = q / max(d, 1.0);
			float world = atan(q.y, q.x);  // the light does not turn with the part
			float spin = world + pb.x;
			float lighting = dot(n, KEY_LIGHT);
			if (kind == 0) {
				float teeth = floor(pa.w);
				float blur = pa.w - teeth;  // too fast for the frame rate: the teeth smear round
				float h = min(11.0, r * 0.12);
				float wave = mix(smoothstep(-0.34, 0.34, cos(spin * teeth)), 0.5, blur);
				float rim = r + (wave * 2.0 - 1.0) * h;
				float sd = d - rim;
				shadow_d = length(q - SHADOW) - r - h * 0.4;
				mask = smoothstep(0.9, -0.9, sd);
				float shine = sheen(world);
				float rim_band = smoothstep(r * 0.74, r * 0.78, d);
				float hub_band = smoothstep(r * 0.34, r * 0.3, d);
				vec3 steel = vec3(0.075 + 0.20 * shine) * tone;
				vec3 web = vec3(0.04 + 0.06 * shine) * tone;
				part = mix(web, steel, max(rim_band, hub_band));
				// Round lightening holes through the web, bored clean.
				float bore_count = floor(4.0 + mod(teeth, 3.0));
				float slice = fract(spin / 6.2831853 * bore_count) - 0.5;
				vec2 hole_at = vec2(d - r * 0.55, slice * 6.2831853 / bore_count * r * 0.55);
				float hole_r = r * 0.13;
				float hole = length(hole_at);
				part = mix(part, vec3(0.008), smoothstep(hole_r + 0.8, hole_r - 0.8, hole) * (1.0 - blur));
				part = mix(part, vec3(0.02), blur * 0.6 * smoothstep(hole_r + 2.0, hole_r * 0.4, abs(d - r * 0.55)));
				part += STEEL * line(hole - hole_r, 0.3) * 0.18 * tone * (0.5 - 0.5 * lighting) * (1.0 - blur);
				// Bevels: the rim and hub catch the key light.
				part += STEEL * line(d - r * 0.76, 0.6) * 0.3 * (0.5 - 0.5 * lighting) * tone;
				part *= 1.0 - 0.6 * line(d - r * 0.72, 1.5);
				part += STEEL * line(d - r * 0.32, 0.6) * 0.34 * (0.5 + 0.5 * lighting) * tone;
				part *= 1.0 - 0.6 * line(d - r * 0.36, 1.5);
				float bolt_ring = abs(d - r * 0.2);
				float bolts = smoothstep(0.86, 0.94, cos(spin * 6.0)) * (1.0 - blur);
				part = mix(part, vec3(0.24) * tone, bolts * smoothstep(4.0, 3.0, bolt_ring));
				add += STEEL * line(sd + 0.9, 0.7) * 0.34 * tone * (0.6 + 0.4 * lighting);
				add += AMBER * exp(-d * d / (r * r * 0.012)) * (0.14 + 1.0 * power) * tone;
				add += AMBER * lit * line(sd + 0.9, 1.2) * mask;
				add += AMBER * lit * exp(-max(sd, 0.0) / 15.0) * (1.0 - mask) * 0.3;
			} else if (kind == 1) {
				// A heavy annular gear.
				float teeth = floor(pa.w);
				float blur = pa.w - teeth;
				float wave = mix(smoothstep(-0.3, 0.3, cos(spin * teeth)), 0.5, blur);
				float inner = r * 0.86 + wave * 10.0;
				float sd = max(d - r, inner - d);
				shadow_d = abs(length(q - SHADOW) - r * 0.93) - r * 0.07;
				mask = smoothstep(0.9, -0.9, sd);
				part = vec3(0.06 + 0.16 * sheen(world)) * tone;
				float pips = mix(step(abs(fract(spin * teeth * 0.08) - 0.5), 0.24), 0.5, blur);
				part += STEEL * pips * step(r * 0.93, d) * step(d, r * 0.97) * 0.18 * tone;
				add += STEEL * line(d - r + 1.0, 0.6) * 0.4 * tone * (0.6 + 0.4 * lighting);
				add += AMBER * lit * line(d - r + 1.0, 1.1);
			} else if (kind == 2) {
				// A turbine: swept solid blades, hot at the root once the engine is running.
				float blades = pa.w;
				float sweep = fract(spin / 6.2831853 * blades + d * 0.0045);
				float blade = smoothstep(0.08, 0.14, sweep) * smoothstep(0.72, 0.66, sweep);
				float sd = d - r;
				shadow_d = length(q - SHADOW) - r;
				mask = smoothstep(0.9, -0.9, sd);
				float bend = 0.5 + 0.5 * cos(sweep * 6.2831853 + 1.0);
				part = mix(vec3(0.008), vec3(0.05 + 0.22 * bend * (0.4 + 0.6 * sheen(world))) * tone, blade);
				part = mix(part, vec3(0.1 + 0.2 * sheen(world)) * tone, smoothstep(r * 0.24, r * 0.2, d));
				add += mix(DEEP, AMBER, blade) * blade * power * 0.5 * exp(-d / (r * 0.14));
				add += HOT * exp(-d * d / (r * r * 0.012)) * (0.08 + 1.0 * power);
				add += STEEL * line(sd + 0.8, 0.6) * 0.35 * tone;
			} else if (kind == 3) {
				if (r > 100.0) {
					// An etched scale on the bed.
					float ticks = smoothstep(0.34, 0.46, abs(fract(spin * pa.w / 6.2831853) - 0.5));
					add += STEEL * line(d - r, 0.5) * 0.14 * tone;
					add += STEEL * ticks * step(r, d) * step(d, r + 10.0) * 0.22 * tone;
				} else {
					// A socket or contact block: a solid collar round a dark bore.
					float sd = d - r;
					shadow_d = length(q - SHADOW) - r;
					mask = smoothstep(0.9, -0.9, sd);
					part = vec3(0.07 + 0.2 * sheen(world)) * tone;
					part = mix(part, vec3(0.008), smoothstep(r * 0.56, r * 0.52, d));
					add += STEEL * line(d - r * 0.54, 0.5) * 0.4 * (0.5 - 0.5 * lighting) * tone;
					add += AMBER * lit * line(d - r * 0.54, 1.2) * (0.6 + 0.4 * sin(time * 6.0));
					add += AMBER * lit * exp(-d * d / (r * r * 0.1)) * 0.3;
				}
			} else {
				// A grip: knurled rim, machined face, a live centre.
				float sd = d - r;
				shadow_d = length(q - SHADOW) - r;
				mask = smoothstep(0.9, -0.9, sd);
				float rim_band = smoothstep(r * 0.68, r * 0.72, d);
				float cuts = smoothstep(0.0, 0.6, sin(spin * 22.0) * sin(d * 1.3 + spin * 9.0) + 0.2);
				part = mix(vec3(0.06 + 0.14 * sheen(world)), vec3(0.09) + STEEL * cuts * (0.1 + 0.2 * (0.5 + 0.5 * lighting)), rim_band);
				vec3 lamp = pa.w > 0.5 ? RED : AMBER;  // a tooth count of 1 marks the red button
				if (pa.w > 0.5) {
					part = mix(part, RED * (0.2 + 0.5 * sheen(world)), smoothstep(r * 0.72, r * 0.68, d));
				}
				vec3 edge = mix(STEEL * 0.6, lamp, lit);
				add += edge * line(sd + 0.9, 0.9);
				add += STEEL * line(d - r * 0.38, 0.6) * 0.5;
				add += mix(lamp, HOT, exp(-d * d / 14.0)) * exp(-d * d / (r * r * 0.1)) * (0.25 + 1.0 * lit);
				add += lamp * lit * exp(-max(sd, 0.0) / 15.0) * (1.0 - mask) * 0.4;
			}
		}
		// The part's shadow falls on whatever lies under it, then the part goes on top.
		float fall = 0.62 * exp(-max(shadow_d, 0.0) / 16.0) * (1.0 - mask);
		col *= 1.0 - fall;
		cover = mix(1.0 - (1.0 - cover) * (1.0 - fall), 1.0, mask);
		col = mix(col, part * 1.45, mask);
		glow *= 1.0 - mask * 0.75;
		glow += add;
	}

	// The chevrons running round the wheel in hand, the way it must turn.
	if (guide_on > 0.0) {
		vec2 q = p - guide.xy;
		float d = length(q);
		float angle = atan(q.y, q.x) / 6.2831853;
		float beat = fract(angle * 24.0 - time * 1.6 + abs(d - guide.z - 18.0) * 0.03);
		float band = step(abs(d - guide.z - 18.0), 8.0);
		glow += AMBER * smoothstep(0.24, 0.08, abs(beat - 0.5)) * band * guide_on * 0.8;
	}

	if (bare > 0.5) {
		// On the field its light adds to what is behind it, and the part covers the rest.
		COLOR = vec4((col + glow + HOT * flash * 0.5 * cover) * fade, cover * fade);
	} else {
	glow += HOT * flash * (0.12 + 0.6 * exp(-r0 / 420.0));
	float vignette = 1.0 - smoothstep(620.0, 1300.0, r0) * 0.45;
	vec3 rgb = (col + glow) * vignette;
	// The machine fills the core's heart, a hexagon: there is no edge to it but the shell's.
	float mask_out = smoothstep(open, open - 6.0, hex(p.yx));
	COLOR = vec4(rgb * mask_out, mask_out);
	}
}
