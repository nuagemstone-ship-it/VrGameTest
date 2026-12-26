shader_type spatial;
render_mode specular_disabled;
// Cel shading: light falls into flat bands instead of a smooth fade.
#include "res://shaders/toon.gdshaderinc"

uniform vec3 albedo : source_color = vec3(1.0);
uniform float grid = 0.0;
/// Colour this always has, even with no light on it. Keeps the hands orange and blue in the dark.
uniform vec3 fill : source_color = vec3(0.0);

void fragment() {
	vec3 c = albedo * COLOR.rgb;
	vec3 shine = c * (glow + (1.0 - COLOR.a) * marked_glow);
	// World position is only worked out by the materials that need it.
	if (grid > 0.0 || sleeps >= 0) {
		vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		if (grid > 0.0) {
			// One-metre checks, so movement and scale are easy to read.
			vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
			vec3 p = floor((world_pos - world_normal * 0.01) / grid);
			c *= mix(0.86, 1.0, mod(p.x + p.y + p.z, 2.0));
		}
		sleep(c, shine, world_pos);
	}
	EMISSION = shine + fill;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += toon_light(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, LIGHT_IS_DIRECTIONAL);
}
