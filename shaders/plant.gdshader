shader_type spatial;
render_mode specular_disabled;
// Toon shading for things that can be sliced. Vertex alpha 0.5 to 1 is skin, with 0.5
// fully glowing. Alpha 0 is a cut face, where red is the depth from the skin and green/blue the place on the face.
#include "res://shaders/toon.gdshaderinc"

uniform vec3 inside_color : source_color = vec3(1.0, 0.8, 0.5);
uniform vec3 rind_color : source_color = vec3(1.0, 0.95, 0.8);

vec3 cut_face(vec3 mark) {
	float depth = mark.r;
	vec2 at = mark.gb * 2.0 - 1.0;
	float soft = max(fwidth(depth), 0.002);
	// A rind following the skin, juicy flesh with short rays, and a pale heart.
	float rays = sin(atan(at.y, at.x) * 11.0) * 0.5 + 0.5;
	float ray = smoothstep(0.62, 0.7, rays) * smoothstep(0.34, 0.36, depth) * (1.0 - smoothstep(0.64, 0.66, depth));
	vec3 c = mix(inside_color, inside_color * vec3(0.82, 0.66, 0.72), ray);
	c = mix(c, mix(inside_color, rind_color, 0.45), smoothstep(0.78 - soft, 0.78 + soft, depth) * step(dot(at, at), 0.3));
	c = mix(inside_color * 0.72, c, smoothstep(0.15 - soft, 0.15 + soft, depth));
	return mix(rind_color, c, smoothstep(0.11 - soft, 0.11 + soft, depth));
}

void fragment() {
	bool skin = COLOR.a > 0.25;
	vec3 c = skin ? COLOR.rgb : cut_face(COLOR.rgb);
	// Half the light of a cut face is its own, so the purple shade never turns fresh flesh grey.
	vec3 shine = c * (skin ? glow + (2.0 - 2.0 * COLOR.a) * marked_glow : max(glow, 0.5));
	c *= skin ? 1.0 : 0.55;
	if (sleeps >= 0) {
		sleep(c, shine, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	}
	ALBEDO = c;
	EMISSION = shine;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += toon_light(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, LIGHT_IS_DIRECTIONAL);
}
