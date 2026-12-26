shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, depth_draw_never;
// The rising specks that show the breath. They stay around the player, so few are enough.

uniform vec3 color : source_color = vec3(1.0, 0.85, 0.55);
uniform float shown = 0.0;
/// Metres the air has moved so far.
uniform float moved = 0.0;
uniform float bottom = -20.0;
uniform float top = 2.0;
/// The wide part of the column: its top and bottom.
uniform vec2 wide = vec2(-21.0, -41.0);
uniform vec2 radius = vec2(2.7, 4.5);

const float SPAN = 22.0;

varying float bright;

void vertex() {
	// Random numbers of this speck: angle, distance from the middle, height, pace.
	vec4 r = INSTANCE_CUSTOM;
	float eye = CAMERA_POSITION_WORLD.y;
	float y = eye - SPAN * 0.5 + mod(r.z * SPAN + moved * (0.7 + 0.6 * r.w) - eye, SPAN);
	float in_wide = smoothstep(wide.x, wide.x - 4.0, y) * smoothstep(wide.y, wide.y + 1.0, y);
	float angle = r.x * TAU + 0.25 * sin(y * 0.35 + r.w * 9.0);
	float away = sqrt(r.y) * mix(radius.x, radius.y, in_wide);
	vec3 at = vec3(cos(angle) * away, y, sin(angle) * away);
	vec3 seen = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	bright = shown * smoothstep(bottom, bottom + 1.0, y) * smoothstep(top, top - 1.0, y);
	bright *= smoothstep(SPAN * 0.5, SPAN * 0.35, abs(y - eye));
	// Always turned to the eye, and gone when it would brush the face.
	float size = mix(0.03, 0.075, r.w) * smoothstep(0.3, 0.9, length(seen)) * step(0.001, bright);
	POSITION = PROJECTION_MATRIX * vec4(seen + vec3(VERTEX.xy * size, 0.0), 1.0);
}

void fragment() {
	float away = length(UV * 2.0 - 1.0);
	ALBEDO = color * bright * (smoothstep(1.0, 0.75, away) * 0.5 + smoothstep(0.6, 0.5, away));
}
