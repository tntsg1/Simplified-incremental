shader_type canvas_item;
// The command deck's curved glass over the battlefield (and what is projected on it).
// Reads the frame below and bends it: the centre stays put, the edges curve away (cockpit.gd
// glass_map is the same formula, so clicks land where things are seen). Adds edge colour
// fringing, vignette, reflections that slide with the cursor, fine scanlines, interference
// bands on hits, a darkening veil for menus and an amber edge heat for the core overload.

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

float hash(float n) { return fract(sin(n) * 43758.5453); }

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
	vec2 src = bent(uv);
	vec2 c = uv * 2.0 - 1.0;
	float r2 = dot(c, c);
	// Edge fringe: red and blue part a little towards the rim.
	vec2 fringe = (src - 0.5) * 0.006 * r2 * (1.0 + glitch * 2.0);
	vec3 col;
	col.r = textureLod(screen_tex, src + fringe, 0.0).r;
	col.g = textureLod(screen_tex, src, 0.0).g;
	col.b = textureLod(screen_tex, src - fringe, 0.0).b;
	// Outside the bent glass: the dark of the housing.
	vec2 edge = smoothstep(vec2(0.0), vec2(0.004), src) * smoothstep(vec2(0.0), vec2(0.004), 1.0 - src);
	col *= edge.x * edge.y;
	// Scanlines and a slow refresh roll.
	float px = uv.y * view_size.y;
	col *= 1.0 - scan * (0.05 * (0.5 + 0.5 * sin(px * 3.14159)) + 0.025 * smoothstep(0.0, 1.0, sin(uv.y * 3.0 - time * 0.6)));
	// Reflections: two soft diagonal bands and a curved sheen, sliding against the cursor.
	vec2 m = mouse / view_size - 0.5;
	float d = uv.x * 0.75 + uv.y * 0.55 - m.x * 0.08 - m.y * 0.05;
	// Thin streaks rather than a wash, so the battlefield keeps its contrast.
	float f1 = abs(fract(d * 1.3 + time * 0.012) - 0.5);
	float f2 = abs(fract(d * 1.3 + 0.37 + time * 0.012) - 0.5);
	float bands = smoothstep(0.02, 0.0, f1 - 0.004) * 0.022 + smoothstep(0.006, 0.0, f2) * 0.018;
	float sheen = smoothstep(0.9, 0.0, length((uv - vec2(0.18 - m.x * 0.1, 0.12 - m.y * 0.08)) * vec2(1.6, 2.6))) * 0.028;
	col += vec3(0.85, 0.9, 1.0) * (bands + sheen) * (1.0 - dim);
	// Vignette towards the curved rim.
	col *= mix(1.0, 0.55, smoothstep(0.55, 1.9, r2));
	// Overload heat and breach alarm glow in from the rim.
	float rim = smoothstep(0.75, 2.0, r2);
	col += vec3(1.0, 0.62, 0.18) * rim * heat * (0.35 + 0.15 * sin(time * 9.0));
	col += vec3(1.0, 0.2, 0.12) * rim * alarm * 0.6;
	// Menus: the glass dims and cools behind the projection.
	col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * 0.35, dim);
	COLOR = vec4(col, 1.0);
}
