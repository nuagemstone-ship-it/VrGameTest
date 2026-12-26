shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Round toy clouds in two flat tones.

uniform vec3 light_color : source_color = vec3(1.0);
uniform vec3 shade_color : source_color = vec3(0.8);
uniform vec3 sun_way = vec3(0.45, 0.77, 0.45);

varying vec3 facing;

void vertex() {
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float lit = dot(normalize(facing), sun_way);
	float soft = fwidth(lit);
	ALBEDO = mix(shade_color, light_color, smoothstep(0.05 - soft, 0.05 + soft, lit));
}
