shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// The light behind the knife. UV.x is 0 at the old end and 1 at the blade, UV.y runs along the edge.
uniform vec3 tint : source_color = vec3(0.75, 0.95, 1.0);

void fragment() {
	float tip = smoothstep(0.55, 1.0, UV.y);
	ALBEDO = tint * UV.x * UV.x * (0.1 + 0.55 * tip);
}
