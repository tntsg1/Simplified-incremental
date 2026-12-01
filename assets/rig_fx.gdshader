shader_type canvas_item;
// What the machines do to the whole picture (field_rigs.gd). The guillotine cuts it: a black slit tears
// open along the blade's line behind a running tip, the two halves slide apart and back, and the lips
// of the cut stay white hot. The hammer's shock bends the picture as it passes, and while the field
// is pinned everything goes cold and colourless, so only what the machine lit keeps its amber.
// Local units are the field's.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec2 cut_from = vec2(0.0);
uniform vec2 cut_way = vec2(0.0, 1.0);
uniform float cut_reach = 0.0;  // how far the tip has run each way
uniform float cut_gap = 0.0;  // how far the halves stand apart
uniform float cut_heat = 0.0;
uniform vec2 shock_at = vec2(0.0);
uniform float shock_r = 0.0;
uniform float shock_amp = 0.0;
uniform float pin = 0.0;
uniform float zoom = 1.0;

const vec3 AMBER = vec3(1.0, 0.76, 0.32);
const vec3 HOT = vec3(1.0, 0.95, 0.84);
const vec3 DEEP = vec3(0.95, 0.40, 0.10);

varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = local;
	vec2 shift = vec2(0.0);
	vec3 add = vec3(0.0);
	float slit_k = 0.0;
	if (cut_reach > 0.0) {
		vec2 q = p - cut_from;
		vec2 n = vec2(-cut_way.y, cut_way.x);
		float side = dot(q, n);
		float d = abs(side);
		float along = dot(q, cut_way);
		float grown = smoothstep(cut_reach, cut_reach - 300.0, abs(along));
		float gap = cut_gap * grown;
		float s = side < 0.0 ? -1.0 : 1.0;
		float fall = exp(-d / 620.0);
		shift += (n * s + cut_way * s * 1.5) * gap * fall;
		// The lips of the cut are torn, not ruled.
		float tear = (sin(along * 0.031 + s) + 0.6 * sin(along * 0.087 + 1.7 * s) + 0.3 * sin(along * 0.21)) * gap * 0.13;
		float slit = d - gap * 0.6 - tear;
		slit_k = smoothstep(1.5, -1.5, slit) * smoothstep(0.5, 3.0, gap);
		float lip = exp(-max(slit, 0.0) / 7.0);
		add += HOT * lip * grown * (0.25 + cut_heat) * (1.0 - slit_k);
		add += AMBER * exp(-max(slit, 0.0) / 34.0) * grown * cut_heat * 1.1 * (1.0 - slit_k);
		add += DEEP * exp(-max(slit, 0.0) / 190.0) * grown * cut_heat * 0.5 * (1.0 - slit_k);
		// The tip itself, running.
		float tip = length(vec2(side * 3.0, abs(along) - cut_reach));
		add += HOT * exp(-tip / 60.0) * cut_heat * 2.0;
	}
	if (shock_amp > 0.0) {
		vec2 q = p - shock_at;
		float r = length(q);
		float e = (r - shock_r) / 130.0;
		float band = exp(-e * e);
		shift += q / max(r, 1.0) * band * shock_amp;
		add += AMBER * band * shock_amp * 0.004;
	}
	vec2 uv = SCREEN_UV - shift * zoom * SCREEN_PIXEL_SIZE;
	vec2 fringe = shift * 0.1 * zoom * SCREEN_PIXEL_SIZE;
	vec3 col = vec3(texture(screen, uv + fringe).r, texture(screen, uv).g, texture(screen, uv - fringe).b);
	if (pin > 0.0) {
		float luma = dot(col, vec3(0.3, 0.59, 0.11));
		col = mix(col, vec3(luma * luma * 0.5 + luma) * vec3(0.8, 0.92, 1.12), pin * 0.92);
	}
	col = mix(col, vec3(0.012, 0.006, 0.004), slit_k);
	COLOR = vec4(col + add, 1.0);
}
