shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
// Outline: draws the model again, slightly bigger and inside out.
uniform vec3 line_color : source_color = vec3(0.06, 0.04, 0.1);
/// Width in metres seen from one metre away. It follows the distance, so the line looks equally thick everywhere.
uniform float thickness = 0.0035;
uniform float thinnest = 0.0006;
uniform float thickest = 0.045;

void vertex() {
	// Measured from the eye being drawn, so it is right in both eyes.
	float away = distance((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, EYE_OFFSET);
	float width = clamp(thickness * away, thinnest, thickest);
	// In world metres, whatever the size of the model.
	VERTEX += NORMAL * width / length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	ALBEDO = line_color;
}
