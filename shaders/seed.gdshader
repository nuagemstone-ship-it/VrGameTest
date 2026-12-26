shader_type spatial;
render_mode unshaded, shadows_disabled;
// The small glowing seeds round the wrist: a pale heart in the colour of the plant.

void fragment() {
	float core = smoothstep(0.8, 0.88, dot(NORMAL, VIEW));
	ALBEDO = mix(COLOR.rgb, mix(COLOR.rgb, vec3(1.0), 0.6), core);
}
