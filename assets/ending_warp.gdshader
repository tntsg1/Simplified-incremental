shader_type canvas_item;
// The ending's bent space (ending_scene.gd): `pull` > 0 draws the picture into the centre (the
// crunch), < 0 pushes it out (a bang's shock); `twist` winds it round the centre; `chroma`
// splits the colours along the bend; `hole` darkens the middle as everything falls in.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float pull = 0.0;
uniform float twist = 0.0;
uniform float chroma = 0.0;
uniform float hole = 0.0;
uniform vec2 aspect = vec2(1.7778, 1.0);

vec2 bend(vec2 uv) {
	vec2 d = (uv - 0.5) * aspect;
	float r = length(d);
	float k = pull * exp(-r * 1.4);
	float a = twist * exp(-r * 2.2);
	float s = sin(a);
	float c = cos(a);
	d = vec2(c * d.x - s * d.y, s * d.x + c * d.y) * (1.0 + k);
	return d / aspect + 0.5;
}

void fragment() {
	vec2 uv = bend(SCREEN_UV);
	// A faint warm/cool split along the bend (the game's palette, never a rainbow).
	vec2 off = (SCREEN_UV - 0.5) * chroma * 0.012;
	vec3 mid = texture(screen_tex, uv).rgb;
	vec3 outer = texture(screen_tex, uv + off).rgb;
	vec3 inner = texture(screen_tex, uv - off).rgb;
	vec3 col = mix(mid, vec3(max(mid.r, outer.r), mid.g, min(mid.b, inner.b)), 0.6);
	// Whatever the bend pulls in from beyond the frame is empty space.
	vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	col *= inside.x * inside.y;
	float r = length((SCREEN_UV - 0.5) * aspect);
	col *= 1.0 - hole * smoothstep(0.32, 0.0, r) * 0.85;
	COLOR = vec4(col, 1.0);
}
