shader_type canvas_item;
render_mode blend_premul_alpha;
// The Defense Circuit board, rendered flat into a viewport, shown as a plane tilted in 3D.
// Each pixel casts a ray onto the plane (same maths as tech_tree.gd unproject()), then
// the cursor bends the board under it like a lens and lights it like a probe lamp.

uniform vec2 rect_size;          // display rect, base px
uniform vec2 canvas_size;        // board canvas, base px
uniform mat3 rot;                // plane orientation
uniform float dist = 1800.0;     // camera distance, base px
uniform float zoom = 1.0;
uniform vec2 offset;             // centres the projected board in the rect
uniform vec2 mouse = vec2(-9999.0); // cursor on the canvas, base px
uniform float lens = 0.0;        // 0..1 bulge under the cursor
uniform float lens_radius = 120.0;
uniform float light = 0.0;       // probe lamp strength
uniform float light_radius = 190.0;
uniform vec3 light_color = vec3(1.0, 0.82, 0.5);
uniform vec2 focus = vec2(-9999.0); // camera focus on the canvas, base px
uniform float dof = 0.0;            // 0..1: how far the camera has pushed in
uniform float dof_near = 140.0;
uniform float dof_far = 560.0;
uniform float grain = 0.0;          // surveillance feed: scanlines, film grain, refresh bar

varying float fade;

void vertex() {
	// Only the modulate alpha (closing fade): in fragment() COLOR already holds the
	// texture sampled the ordinary way, which would print the flat layout's gaps.
	fade = COLOR.a;
}

void fragment() {
	vec2 s = (UV - 0.5) * rect_size / zoom - offset;
	vec3 d = vec3(s, dist);
	vec3 n = rot * vec3(0.0, 0.0, 1.0);
	vec3 c = vec3(0.0, 0.0, dist);
	float dn = dot(d, n);
	float t = dot(c, n) / (abs(dn) < 1e-5 ? 1e-5 : dn);
	vec3 l = transpose(rot) * (t * d - c);
	vec2 p = l.xy + canvas_size * 0.5;
	// Lens: sample closer to the cursor near it, so the board swells under the pointer.
	vec2 q = p - mouse;
	float r = length(q);
	if (lens > 0.0 && r < lens_radius) {
		float f = 1.0 - r / lens_radius;
		p = mouse + q * (1.0 - lens * 0.32 * f * f);
	}
	vec2 uv = p / canvas_size;
	float edge = min(min(p.x, canvas_size.x - p.x), min(p.y, canvas_size.y - p.y));
	if (t <= 0.0 || edge < 0.0) {
		COLOR = vec4(0.0);
	} else {
		vec4 col = textureLod(TEXTURE, uv, 0.0);
		// Depth of field while pushed in: the focus stays sharp, the rest softens and dims.
		float blur = dof * smoothstep(dof_near, dof_far, length(p - focus));
		if (blur > 0.02) {
			vec2 step_uv = blur * 4.0 / canvas_size;
			vec4 acc = col * 0.2;
			for (int i = 0; i < 8; i++) {
				float a = float(i) * 0.785398;
				acc += textureLod(TEXTURE, uv + vec2(cos(a), sin(a)) * step_uv, 0.0) * 0.1;
			}
			col = acc;
			col.rgb *= 1.0 - 0.45 * blur;
		}
		col.rgb *= 1.0 - dof * 0.4 * smoothstep(0.32, 0.75, length(UV - 0.5));
		if (grain > 0.0) {
			col.rgb *= 1.0 - grain * 0.07 * (0.5 + 0.5 * sin(FRAGCOORD.y * 3.14159));
			float n = fract(sin(dot(FRAGCOORD.xy + vec2(TIME * 61.0, TIME * 37.0), vec2(12.9898, 78.233))) * 43758.5453);
			col.rgb += (n - 0.5) * grain * 0.04 * col.a;
			float bar = UV.y - fract(TIME * 0.11);
			col.rgb *= 1.0 + grain * 0.08 * exp(-bar * bar * 900.0);
		}
		// Probe lamp: lifts what is already there (fine traces surface) plus a faint warm pool.
		float g = exp(-r * r / (light_radius * light_radius)) * light;
		col.rgb += col.rgb * g * 1.6 + light_color * g * 0.045 * col.a;
		COLOR = col * clamp(edge, 0.0, 1.0) * fade;
	}
}
