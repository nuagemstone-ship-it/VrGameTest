shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, depth_draw_never;
// The sky, drawn on a ball that is always infinitely far away. Flat bands, no textures.

uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
/// The sky that is being replaced, when a new one closes over it from the horizon up. See `closed`.
uniform vec3 old_top : source_color;
uniform vec3 old_horizon : source_color;
/// 0 to 1: how far the new sky has closed. 1 is only the new sky.
uniform float closed = 1.0;
uniform vec3 sun_way = vec3(0.45, 0.77, 0.45);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.8);
/// Half the width of the sun, as an angle.
uniform float sun_size = 0.055;

varying vec3 way;

void vertex() {
	way = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX * 50.0, 1.0);
	POSITION.z = POSITION.w * 0.000001;
}

vec3 bands(vec3 low, vec3 high, float up) {
	// Soft steps: calm and flat, but no hard rings.
	float t = clamp(up * 1.35, 0.0, 1.0) * 5.0;
	t = (floor(t) + smoothstep(0.35, 0.65, fract(t))) / 5.0;
	t = sqrt(t);
	// A bright middle, or warm and blue would meet in grey.
	vec3 middle = mix(high, vec3(1.0), 0.32) + low * 0.08;
	return t < 0.45 ? mix(low, middle, t / 0.45) : mix(middle, high, (t - 0.45) / 0.55);
}

void fragment() {
	vec3 d = normalize(way);
	vec3 c = bands(horizon, top, d.y);
	if (closed < 1.0) {
		float edge = mix(-0.1, 1.1, closed);
		float is_new = 1.0 - smoothstep(edge - 0.06, edge, d.y);
		float rim = smoothstep(edge - 0.12, edge - 0.03, d.y) * is_new;
		c = mix(bands(old_horizon, old_top, d.y), c, is_new) + vec3(0.5, 0.4, 0.2) * rim;
	}
	float off = acos(clamp(dot(d, sun_way), -1.0, 1.0));
	float soft = fwidth(off);
	c = mix(c, sun_color, 0.22 * (1.0 - smoothstep(sun_size * 2.4 - soft, sun_size * 2.4 + soft, off)));
	c = mix(c, sun_color, 1.0 - smoothstep(sun_size - soft, sun_size + soft, off));
	ALBEDO = c;
}
