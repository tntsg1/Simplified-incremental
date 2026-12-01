shader_type canvas_item;
// The duel's smoke and dust: one billow per quad, its edge broken up by noise, lit from above with
// darker folds inside, turning slowly. The quad's colour carries its state: r its shade, g a seed,
// b how strongly the top catches the light, a its opacity.

varying vec4 state;

void vertex() {
	state = COLOR;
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
		p = p * 2.03 + 7.1;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float seed = state.g * 97.0;
	float n = fbm(p * 1.6 + vec2(seed, seed * 1.3) + vec2(TIME * 0.05, -TIME * 0.08));
	float n2 = fbm(p * 3.5 + vec2(seed * 1.7, -TIME * 0.1));
	float mask = (1.0 - smoothstep(0.35, 0.92, r + (n - 0.5) * 0.75)) * (1.0 - smoothstep(0.72, 0.98, r));
	float light = clamp(0.55 - p.y * 0.55 + (n2 - 0.5) * 0.6, 0.0, 1.0);
	float shade = state.r * (0.65 + 0.9 * light * state.b + 0.25 * (1.0 - state.b)) * (0.8 + 0.4 * n2);
	COLOR = vec4(vec3(shade) * vec3(1.0, 0.97, 0.93), mask * state.a);
}
