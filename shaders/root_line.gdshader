shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// A root that shows itself behind a ball of light running along it, and keeps a faint glow.
// UV.x is the distance along it in metres.
uniform vec3 color : source_color = vec3(1.0, 0.8, 0.45);
uniform float reached = 0.0;
uniform float radius = 0.12;

void vertex() {
	// Not reached yet: thin as nothing. Right behind the light it swells.
	float behind = reached - UV.x;
	VERTEX -= NORMAL * radius * (1.0 - smoothstep(0.0, 0.8, behind));
}

void fragment() {
	float behind = reached - UV.x;
	float side = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = color * (0.22 + 0.14 * step(0.6, side)) + color * 1.2 * exp(-max(behind, 0.0) * 0.7);
}
