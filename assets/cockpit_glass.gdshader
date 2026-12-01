shader_type canvas_item;
// The command deck's curved glass over the battlefield (and what is projected on it).
// Reads the frame below and bends it: the centre stays put, the edges curve away (cockpit.gd
// glass_map is the same formula, so clicks land where things are seen). Adds edge colour
// fringing, vignette, reflections that slide with the cursor, fine scanlines, interference
// bands on hits, a darkening veil for menus and an amber edge heat for the core overload.
// The tube's own character: bright things bleed a soft phosphor glow (halation) and each chapter
// has its own grade (warm Earth, cold space, violet cosmos). Light: the defence core rims the
// threats near it in amber, and big blasts briefly light the threats' edges around them and
// flare the reflections on the glass.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 view_size = vec2(1600.0, 900.0);
uniform float bend = 0.03;          // edge curvature (0 = flat)
uniform vec2 mouse = vec2(800.0, 450.0);
uniform float time = 0.0;
uniform float glitch = 0.0;         // 0..1 interference
uniform float dim = 0.0;            // 0..1 menu veil
uniform float heat = 0.0;           // 0..1 overload edge heat
uniform float alarm = 0.0;          // 0..1 breach flash (red edge)
uniform float scan = 1.0;           // scanline strength (0 with interface motion off)
uniform float amount = 1.0;         // 0..1 how much of the glass is there (fades in and out)
uniform vec3 grade_low = vec3(0.0);   // tint lifted into the shadows
uniform vec3 grade_high = vec3(1.0);  // gain on the highlights
uniform float sat = 1.0;
uniform float halo = 1.0;           // phosphor glow strength
uniform vec2 core = vec2(800.0, 450.0);   // the defence core, scene px
uniform float core_r = 0.0;               // its rim-light reach (0 = off)
uniform vec2 light_pos = vec2(800.0, 450.0);
uniform float light = 0.0;          // 0..1 a blast's light, fading
uniform float light_r = 400.0;
// Player settings (cockpit.gd SCREEN_FX): how much of each tube trait to show.
uniform float fringe_k = 1.0;       // edge colour fringing
uniform float vignette_k = 1.0;     // dark corners
uniform float reflect_k = 1.0;      // reflections on the glass
uniform float grade_k = 1.0;        // the chapter's colour grade
uniform float brightness = 1.0;     // overall brightness
uniform float warm = 1.0;           // warm tint of the glow and the lights (0 = neutral white)
uniform float color_k = 1.0;        // final saturation (0 = grey)

float hash(float n) { return fract(sin(n) * 43758.5453); }
float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }

vec2 bent(vec2 uv) {
	vec2 c = uv * 2.0 - 1.0;
	float r2 = dot(c, c);
	c *= 1.0 + bend * r2 * r2;
	return c * 0.5 + 0.5;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	// Interference: a few torn horizontal bands slide sideways for a moment.
	if (glitch > 0.001) {
		float band = floor(uv.y * 38.0 + floor(time * 24.0) * 7.0);
		float tear = step(1.0 - glitch * 0.35, hash(band)) * (hash(band + 3.1) - 0.5);
		uv.x += tear * 0.04 * glitch;
	}
	// The beam wobbles very slightly across the tube (hardly visible, felt as "on a screen").
	uv.x += sin(uv.y * 310.0 + time * 7.0) * 0.00025 * scan;
	vec2 src = bent(uv);
	vec2 c = uv * 2.0 - 1.0;
	float r2 = dot(c, c);
	// Edge fringe: red and blue part a little towards the rim.
	// (Kept slight: near the rim a strong split doubled the HUD's text into red and blue.)
	vec2 fringe = ((src - 0.5) * 0.0011 * min(r2, 1.0) * (1.0 + glitch * 2.0) + vec2(0.0003, 0.0)) * fringe_k;
	vec3 col;
	col.r = textureLod(screen_tex, src + fringe, 0.0).r;
	col.g = textureLod(screen_tex, src, 0.0).g;
	col.b = textureLod(screen_tex, src - fringe, 0.0).b;
	// Halation: what is bright bleeds a soft warm glow, tight and wide.
	vec3 soft = textureLod(screen_tex, src, 3.0).rgb;
	vec3 wide = textureLod(screen_tex, src, 5.0).rgb;
	col += (max(soft - 0.3, 0.0) * 0.5 + max(wide - 0.12, 0.0) * 0.55) * mix(vec3(1.0), vec3(1.0, 0.86, 0.62), warm) * halo;
	// Light: the core rims nearby threats; a blast lights its surroundings and their edges.
	vec2 sp = src * view_size;
	vec2 to_l = sp - light_pos;
	float lit = light * exp(-dot(to_l, to_l) / (light_r * light_r));
	float rim_core = core_r > 0.0 ? smoothstep(core_r, core_r * 0.3, length(sp - core)) : 0.0;
	if (lit + rim_core > 0.01) {
		vec2 px1 = 1.5 / view_size;
		float gx = lum(textureLod(screen_tex, src + vec2(px1.x, 0.0), 0.0).rgb) - lum(textureLod(screen_tex, src - vec2(px1.x, 0.0), 0.0).rgb);
		float gy = lum(textureLod(screen_tex, src + vec2(0.0, px1.y), 0.0).rgb) - lum(textureLod(screen_tex, src - vec2(0.0, px1.y), 0.0).rgb);
		float edges = clamp((abs(gx) + abs(gy)) * 2.2, 0.0, 1.0);
		col += mix(vec3(0.85), vec3(1.0, 0.78, 0.42), warm) * edges * (rim_core * 0.28 + lit * 0.85);
		col += mix(vec3(0.9), vec3(1.0, 0.9, 0.75), warm) * lit * 0.09;
	}
	// Outside the bent glass: the dark of the housing.
	vec2 edge = smoothstep(vec2(0.0), vec2(0.004), src) * smoothstep(vec2(0.0), vec2(0.004), 1.0 - src);
	col *= edge.x * edge.y;
	// Scanlines and a slow refresh roll.
	float px = uv.y * view_size.y;
	// Scanlines show most on what is bright (text, flashes), as on a tube.
	float bright = smoothstep(0.35, 0.9, lum(col));
	// They fade towards the rim, where the HUD's text sits: lines through small text read as noise.
	float scan_edge = 1.0 - 0.8 * smoothstep(0.35, 1.2, r2);
	col *= 1.0 - scan * ((0.05 + 0.13 * bright * scan_edge) * (0.5 + 0.5 * sin(px * 3.14159)) * scan_edge + 0.025 * smoothstep(0.0, 1.0, sin(uv.y * 3.0 - time * 0.6)));
	// Reflections: two soft diagonal bands and a curved sheen, sliding against the cursor.
	vec2 m = mouse / view_size - 0.5;
	float d = uv.x * 0.75 + uv.y * 0.55 - m.x * 0.08 - m.y * 0.05;
	// Thin streaks rather than a wash, so the battlefield keeps its contrast.
	float f1 = abs(fract(d * 1.3 + time * 0.012) - 0.5);
	float f2 = abs(fract(d * 1.3 + 0.37 + time * 0.012) - 0.5);
	float bands = smoothstep(0.02, 0.0, f1 - 0.004) * 0.022 + smoothstep(0.006, 0.0, f2) * 0.018;
	float sheen = smoothstep(0.9, 0.0, length((uv - vec2(0.18 - m.x * 0.1, 0.12 - m.y * 0.08)) * vec2(1.6, 2.6))) * 0.028;
	col += vec3(0.85, 0.9, 1.0) * (bands + sheen) * (1.0 + light * 2.2) * (1.0 - dim) * reflect_k;
	// The chapter's grade (at the player's strength).
	vec3 ungraded = col;
	float l0 = lum(col);
	col = mix(vec3(l0), col, sat);
	col += grade_low * (1.0 - smoothstep(0.0, 0.55, l0));
	col *= mix(vec3(1.0), grade_high, smoothstep(0.2, 1.0, l0));
	col = mix(ungraded, col, grade_k);
	// Vignette towards the curved rim.
	col *= mix(1.0, 0.74, smoothstep(0.8, 2.0, r2) * vignette_k);
	// Overload heat and breach alarm glow in from the rim.
	float rim = smoothstep(0.75, 2.0, r2);
	col += vec3(1.0, 0.62, 0.18) * rim * heat * (0.35 + 0.15 * sin(time * 9.0));
	col += vec3(1.0, 0.2, 0.12) * rim * alarm * 0.6;
	// Menus: the glass dims and cools behind the projection.
	col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * 0.35, dim);
	col = mix(vec3(lum(col)), col, color_k);
	COLOR = vec4(mix(textureLod(screen_tex, SCREEN_UV, 0.0).rgb, col * brightness, amount), 1.0);
}
