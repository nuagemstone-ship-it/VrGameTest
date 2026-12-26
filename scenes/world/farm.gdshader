shader_type spatial;
render_mode specular_disabled;
// The farm: toon paint whose grass turns from dry to green in a growing circle round the hole.
// The farm never sleeps. When a wave crosses it, only the bright rim shows.
#include "res://shaders/toon.gdshaderinc"

/// Metres from the hole. Grass inside this is fresh green.
uniform float green_radius = 0.0;

void fragment() {
	vec3 c = COLOR.rgb;
	vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float grass = smoothstep(0.1, 0.18, c.g - max(c.r, c.b));
	if (grass > 0.0) {
		// The lightest patches would glare over such a wide area.
		c *= mix(vec3(1.0), vec3(0.50, 0.72, 0.9), grass * smoothstep(0.55, 0.66, c.g));
		// Small tufts at the edge instead of a drawn circle.
		float angle = atan(at.z, at.x);
		float edge = green_radius + 0.35 * abs(fract(angle * 12.0) - 0.5) + 0.6 * sin(angle * 5.0 + 1.0) * step(0.1, green_radius);
		float dry = smoothstep(edge - 0.05, edge + 0.05, length(at.xz));
		c = mix(c, vec3(0.74, 0.62, 0.20) * pow(c.g, 0.8) * 0.85, grass * dry);
	}
	vec3 shine = c * (glow + (1.0 - COLOR.a) * marked_glow);
	vec3 rim = vec3(0.0);
	vec3 unused = c;
	sleep(unused, rim, at);
	ALBEDO = c;
	EMISSION = shine + rim;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += toon_light(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, LIGHT_IS_DIRECTIONAL);
}
