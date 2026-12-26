shader_type spatial;
render_mode unshaded, shadows_disabled;
// Balls of a cartoon cloud: bright on top, two flat steps darker towards the bottom.

void fragment() {
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float light = 0.62 + 0.2 * step(-0.25, up) + 0.18 * step(0.35, up);
	ALBEDO = mix(COLOR.rgb * COLOR.rgb, COLOR.rgb, light);
}
