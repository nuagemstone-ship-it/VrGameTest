shader_type spatial;
// Cel shading: light falls into flat bands instead of a smooth fade.
uniform vec3 albedo : source_color = vec3(1.0);
uniform vec3 shade_tint : source_color = vec3(0.45, 0.42, 0.7);
uniform float grid = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 c = albedo * COLOR.rgb;
	if (grid > 0.0) {
		// One-metre checks, so movement and scale are easy to read.
		vec3 p = floor((world_pos - world_normal * 0.01) / grid);
		c *= mix(0.86, 1.0, mod(p.x + p.y + p.z, 2.0));
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float d = dot(NORMAL, LIGHT) * ATTENUATION;
	float band = smoothstep(0.02, 0.06, d) * 0.6 + smoothstep(0.5, 0.54, d) * 0.4;
	DIFFUSE_LIGHT += mix(shade_tint * 0.35, vec3(1.0), band) * LIGHT_COLOR / PI;
}
