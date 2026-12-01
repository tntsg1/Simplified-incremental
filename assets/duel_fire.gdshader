shader_type canvas_item;
render_mode blend_add;
// The duel's flames: one burning ball per quad, its edge licked into tongues by noise, its colour
// falling from white-hot through yellow and orange to a dull red as it ages. The quad's colour
// carries its state: r how far through its life, g a seed, b how hot it burns (1 a fresh blast,
// lower for the glow left inside a cloud), a its strength.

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

vec3 ramp(float t) {
	vec3 c = mix(vec3(0.0), vec3(0.45, 0.06, 0.02), smoothstep(0.0, 0.25, t));
	c = mix(c, vec3(1.0, 0.38, 0.08), smoothstep(0.2, 0.5, t));
	c = mix(c, vec3(1.0, 0.78, 0.32), smoothstep(0.45, 0.75, t));
	return mix(c, vec3(1.0, 0.97, 0.88), smoothstep(0.72, 1.0, t));
}

void fragment() {
	float u = state.r;
	float seed = state.g * 97.0;
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 q = p * 1.9 + vec2(seed, seed * 0.7);
	// Tongues climbing out of it as it burns: the noise is drawn down through the ball, so its shapes rise.
	float n = fbm(q + vec2(0.0, u * 2.4 + TIME * 0.6));
	float n2 = fbm(q * 2.4 + vec2(-u * 1.5, u * 3.0 + TIME * 0.9));
	float edge = 0.55 + 0.35 * u;
	float body = (1.0 - smoothstep(edge - 0.35, edge + 0.05, r + (n - 0.5) * 0.75 - p.y * 0.12)) * (1.0 - smoothstep(0.72, 0.98, r));
	float core = 1.0 - smoothstep(0.0, 0.6 + 0.3 * u, r);
	float temp = (body * (0.55 + 0.6 * core) + (n2 - 0.5) * 0.4 * body) * (1.0 - 0.85 * u) * (0.6 + 0.4 * state.b) + 0.25 * state.b * (1.0 - u) * core;
	temp = clamp(temp * 1.12, 0.0, 1.0);
	COLOR = vec4(ramp(temp), body * smoothstep(0.02, 0.15, temp) * state.a);
}
