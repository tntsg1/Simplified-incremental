shader_type canvas_item;
// Pause veil: the battle stays on screen, drained of colour, dimmed and softly out of focus
// (instead of a black sheet). The node's modulate alpha drives how far it has come in.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
// The command deck's glass opening (cockpit.gd): the veil stays inside it.
uniform vec2 view_size = vec2(1600.0, 900.0);
uniform float top_h = 0.0;
uniform float side_w = 0.0;
uniform float deck_h = 0.0;
uniform float plate_w = 0.0;
uniform float plate_h = 0.0;
varying float fade;

float sd_chamfer(vec2 p, vec2 half_size, float ch) {
	vec2 q = abs(p) - half_size;
	float box = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	return max(box, (q.x + q.y + ch) * 0.70710678);
}

void vertex() {
	fade = COLOR.a;
}

void fragment() {
	if (deck_h > 0.0) {
		vec2 p = SCREEN_UV * view_size;
		vec2 lo = vec2(side_w, top_h);
		vec2 hi = vec2(view_size.x - side_w, view_size.y - deck_h);
		float window = sd_chamfer(p - (lo + hi) * 0.5, (hi - lo) * 0.5, 30.0);
		float plate = max(abs(p.x - view_size.x * 0.5) - (plate_w * 0.5 - max(p.y - top_h, 0.0) * 0.9), p.y - (top_h + plate_h));
		if (max(window, -plate) > 0.0) {
			discard;
		}
	}
	vec3 c = textureLod(screen_tex, SCREEN_UV, 2.2 * fade).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 tone = mix(c, vec3(g) * vec3(1.0, 0.96, 0.9), 0.72 * fade);
	COLOR = vec4(tone * (1.0 - 0.42 * fade), 1.0);
}
