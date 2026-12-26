shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
// Outline: draws the model again, slightly bigger and inside out.
uniform vec3 line_color : source_color = vec3(0.06, 0.04, 0.1);
/// Metres, up close. Grows with distance so the line does not vanish.
uniform float thickness = 0.0025;

void vertex() {
	float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * thickness * clamp(away * 0.6, 1.0, 3.0);
}

void fragment() {
	ALBEDO = line_color;
}
