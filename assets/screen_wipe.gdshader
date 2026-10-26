shader_type canvas_item;
// Screen-to-screen wipe: a still of the old screen sits on top of the new one. It swells a
// little (the view pushes through it) while an amber light front races out from the click
// and dissolves it; the front's edge is ragged so it reads as light, not a geometric circle.

uniform float t = 0.0;            // 0..1 through the wipe
uniform vec2 origin = vec2(0.5);  // where the front starts, UV
uniform float aspect = 1.7778;    // width / height
uniform float soft = 0.06;        // width of the dissolving edge, in screen heights
uniform vec3 glow = vec3(1.0, 0.79, 0.3);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 rel = (UV - origin) * vec2(aspect, 1.0);
	float d = length(rel);
	// Far corner distance, so the front always clears the whole screen.
	vec2 far = max(origin, 1.0 - origin) * vec2(aspect, 1.0);
	float reach = length(far) + soft * 2.0;
	float ease = 1.0 - pow(1.0 - t, 3.0);
	float a = atan(rel.y, rel.x);
	float ragged = (hash(vec2(floor(a * 18.0), 3.0)) - 0.5) * 0.035 + sin(a * 7.0 + t * 6.0) * 0.012;
	float front = ease * reach + ragged;
	// The still swells about the origin as it goes.
	vec2 uv = origin + (UV - origin) / (1.0 + 0.07 * ease);
	vec4 old = texture(TEXTURE, uv);
	old.rgb *= 1.0 - 0.25 * ease;
	float keep = smoothstep(front - soft, front, d);
	float band = exp(-pow((d - front + soft * 0.5) / (soft * 0.55), 2.0)) * (1.0 - ease * 0.6);
	vec3 col = old.rgb * keep + glow * band * 0.9;
	COLOR = vec4(col, clamp(keep + band * 0.85, 0.0, 1.0));
}
