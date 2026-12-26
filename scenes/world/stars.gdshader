shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, depth_draw_never, cull_disabled;
// Large four-pointed stars on the sky. Every star is a small card; COLOR.a offsets its twinkle.

uniform float shown = 0.0;

void vertex() {
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX * 50.0, 1.0);
	POSITION.z = POSITION.w * 0.000002;
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float star = 1.0 - smoothstep(0.75, 1.0, pow(p.x, 0.5) + pow(p.y, 0.5));
	float slow = 0.8 + 0.2 * sin(TIME * 0.7 + COLOR.a * 40.0);
	ALBEDO = COLOR.rgb * star * shown * slow;
}
