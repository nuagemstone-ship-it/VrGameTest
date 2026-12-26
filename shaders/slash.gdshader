shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// The short streak of light along a cut.
uniform vec3 tint : source_color = vec3(1.0);
uniform float fade = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = 1.0 - abs(p.x);
	ALBEDO = tint * smoothstep(0.0, 0.5, edge * edge - abs(p.y)) * fade;
}
