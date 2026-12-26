shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Outline: draws the model again, slightly bigger and inside out.
uniform vec3 line_color : source_color = vec3(0.06, 0.04, 0.1);
uniform float thickness = 0.0025;

void vertex() {
	VERTEX += NORMAL * thickness;
}

void fragment() {
	ALBEDO = line_color;
}
