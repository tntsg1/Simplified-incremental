shader_type canvas_item;
// Expedition cards (TODO 446): the art in black and white — luminance only (gold is for money).
uniform float lift = 1.12;
void fragment() {
	float l = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
	COLOR = vec4(vec3(l * lift), COLOR.a);
}
