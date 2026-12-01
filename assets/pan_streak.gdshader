shader_type canvas_item;
// Auto push between zones (TODO 430/433): the quantum dash. The picture is pulled toward the core
// as it charges (zoom), smeared sideways as it tears away (blur), split along the motion
// (chroma), and broken into slipping horizontal bands at the jump (glitch). Flat and one-way —
// never the zone jump's radial bend.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur = 0.0;     // smear length, in screen widths (to the left of each point)
uniform float chroma = 0.0;
uniform float glitch = 0.0;   // 0..1 slipping bands
uniform float zoom = 0.0;     // > 0 pulls the picture in toward focus
uniform vec2 focus = vec2(0.5, 0.5);
uniform float lift = 0.0;
uniform float seed = 0.0;

float hash(float n) { return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453); }

void fragment() {
	vec2 uv = focus + (SCREEN_UV - focus) * (1.0 - zoom);
	float band = floor(SCREEN_UV.y * 46.0);
	bool slipped = hash(band) > 0.72;
	if (slipped) {
		uv.x += (hash(band + 17.0) - 0.5) * glitch * 0.06;
	}
	vec3 acc = vec3(0.0);
	float wsum = 0.0;
	for (int i = 0; i < 12; i++) {
		float k = float(i) / 11.0;
		float w = 1.0 - k * 0.7;
		vec2 p = vec2(clamp(uv.x + blur * k, 0.0, 1.0), clamp(uv.y, 0.0, 1.0));
		acc += texture(screen_tex, p).rgb * w;
		wsum += w;
	}
	vec3 col = acc / wsum;
	float off = chroma * 0.004 + glitch * 0.006;
	float r = texture(screen_tex, vec2(clamp(uv.x + off, 0.0, 1.0), uv.y)).r;
	float b = texture(screen_tex, vec2(clamp(uv.x - off, 0.0, 1.0), uv.y)).b;
	col = mix(col, vec3(max(col.r, r), col.g, max(col.b, b)), 0.55);
	// Fast, not muddy: the smear keeps the dark dark, and the slipped bands catch the light.
	col *= 1.0 - 0.4 * clamp(blur * 8.0, 0.0, 1.0);
	if (slipped) {
		col *= 1.0 + 0.6 * glitch;
	}
	col += vec3(1.0, 0.9, 0.7) * lift * 0.08;
	COLOR = vec4(col, 1.0);
}
