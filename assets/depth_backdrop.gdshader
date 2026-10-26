shader_type canvas_item;
// Depth behind the battlefield: three layers of stars and a faint nebula, each layer sliding a
// different amount against the cursor (far ones barely, near ones more), so the field sits in
// a deep space instead of on a flat sheet. Kept dim: it must never compete with the threats.

uniform vec2 view_size = vec2(1600.0, 900.0);
uniform vec2 mouse = vec2(800.0, 450.0);
uniform float time = 0.0;
uniform vec3 tint = vec3(1.0, 0.86, 0.62);   // the chapter's light
uniform float strength = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.07; a *= 0.5; } return v; }

float stars(vec2 p, float cell, float chance, float size) {
	vec2 id = floor(p / cell);
	vec2 f = p - id * cell;
	float h = hash(id);
	if (h > chance) {
		return 0.0;
	}
	vec2 at = vec2(hash(id + 3.7), hash(id + 9.1)) * cell;
	float d = length(f - at);
	float twinkle = 0.65 + 0.35 * sin(time * (1.0 + h * 3.0) + h * 40.0);
	return smoothstep(size, 0.0, d) * twinkle;
}

void fragment() {
	vec2 p = UV * view_size;
	vec2 m = mouse - view_size * 0.5;
	// Far, middle and near layers: the nearer, the more they slide.
	float far = stars(p - m * 0.010 + vec2(time * 1.5, 0.0), 22.0, 0.18, 1.1);
	float mid = stars(p - m * 0.025 + vec2(time * 3.0, 0.0) + 500.0, 46.0, 0.16, 1.5);
	float near = stars(p - m * 0.050 + vec2(time * 6.0, 0.0) + 900.0, 90.0, 0.12, 2.1);
	vec3 col = vec3(0.75, 0.8, 0.9) * far * 0.35 + vec3(0.85, 0.88, 0.95) * mid * 0.45 + mix(vec3(1.0), tint, 0.5) * near * 0.6;
	// A slow nebula in the chapter's light, drifting with the middle layer.
	vec2 q = (p - m * 0.02) * 0.0016 + vec2(time * 0.004, 0.0);
	float cloud = smoothstep(0.45, 0.95, fbm(q + fbm(q * 1.7) * 0.6));
	col += tint * cloud * 0.07;
	float a = clamp(max(max(far, mid), near) * 0.6 + cloud * 0.07, 0.0, 1.0) * strength;
	COLOR = vec4(col * strength, a);
}
