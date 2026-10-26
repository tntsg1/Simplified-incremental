shader_type canvas_item;
// The deck's glass over full-screen menus (title, chapter select, star chart, defence circuit):
// the same reflections, scanlines and vignette as cockpit_glass.gdshader, but without bending
// (menu buttons must sit exactly where they are drawn), so nothing below is resampled.

uniform vec2 view_size = vec2(1600.0, 900.0);
uniform vec2 mouse = vec2(800.0, 450.0);
uniform float time = 0.0;
uniform float scan = 1.0;

void fragment() {
	vec2 uv = UV;
	vec2 c = uv * 2.0 - 1.0;
	float r2 = dot(c, c);
	vec2 m = mouse / view_size - 0.5;
	float d = uv.x * 0.75 + uv.y * 0.55 - m.x * 0.08 - m.y * 0.05;
	float f1 = abs(fract(d * 1.3 + time * 0.012) - 0.5);
	float f2 = abs(fract(d * 1.3 + 0.37 + time * 0.012) - 0.5);
	float light = smoothstep(0.02, 0.0, f1 - 0.004) * 0.022 + smoothstep(0.006, 0.0, f2) * 0.018;
	light += smoothstep(0.9, 0.0, length((uv - vec2(0.18 - m.x * 0.1, 0.12 - m.y * 0.08)) * vec2(1.6, 2.6))) * 0.028;
	float px = uv.y * view_size.y;
	float dark = scan * 0.045 * (0.5 + 0.5 * sin(px * 3.14159)) + smoothstep(0.6, 2.0, r2) * 0.4;
	// Light over dark: one premixed layer.
	float a = clamp(light + dark, 0.0, 1.0);
	COLOR = vec4(vec3(0.85, 0.9, 1.0) * (light / max(a, 1e-4)), a);
}
