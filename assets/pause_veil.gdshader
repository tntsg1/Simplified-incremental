shader_type canvas_item;
// Pause veil: the battle stays on screen, drained of colour, dimmed and softly out of focus
// (instead of a black sheet). The node's modulate alpha drives how far it has come in.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
varying float fade;

void vertex() {
	fade = COLOR.a;
}

void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 2.2 * fade).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 tone = mix(c, vec3(g) * vec3(1.0, 0.96, 0.9), 0.72 * fade);
	COLOR = vec4(tone * (1.0 - 0.42 * fade), 1.0);
}
