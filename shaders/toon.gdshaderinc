// Shared by toon.gdshader and plant.gdshader.

uniform vec3 shade_tint : source_color = vec3(0.45, 0.42, 0.7);
/// Makes the surface shine by itself, for glowing things in the cave.
uniform float glow : hint_range(0.0, 3.0) = 0.0;
/// Extra shine of the parts a model marks with vertex alpha below 1.
uniform float marked_glow : hint_range(0.0, 3.0) = 1.0;

/// Which area this surface sleeps with, 0 to 4 from the farm down. -1 never sleeps.
uniform int sleeps : hint_range(-1, 30) = -1;

// The wake wave. scripts/gameplay/wake_wave.gd sets all of these and holds the same sums.
/// Where the front starts, how far it has come, and how wide its edge is. Metres, or degrees when it turns.
global uniform vec3 wake_origin;
global uniform float wake_radius;
global uniform float wake_width;
/// 0 height above the origin, 1 depth below it, 2 degrees around, 3 along the floor, up the walls and in under the ceiling, 4 a ball.
global uniform int wake_shape;
global uniform vec4 wake_color : source_color;
/// One bit for every area: already awake, changed by the front, and only crossed by its bright rim.
global uniform int wake_awake;
global uniform int wake_moving;
global uniform int wake_crossed;
/// Ahead of the front and behind it: 0 dimmed, 1 asleep, 2 awake.
global uniform vec2 wake_levels;

/// How far along the wave's way a point lies.
float wake_way(vec3 at) {
	vec3 from = at - wake_origin;
	if (wake_shape == 0) {
		return from.y;
	}
	if (wake_shape == 1) {
		return -from.y;
	}
	if (wake_shape == 2) {
		// The origin's y holds the angle it starts from.
		return mod(degrees(atan(from.z, from.x)) - wake_origin.y, 360.0);
	}
	if (wake_shape == 3) {
		// The origin's x is how far the wall is from the middle, and its z how high the ceiling is.
		float out_there = length(at.xz);
		return mix(out_there + from.y, wake_origin.x * 2.0 + wake_origin.z - out_there, smoothstep(wake_origin.z * 0.75, wake_origin.z, from.y));
	}
	return length(from);
}

/// Gives a colour its sleeping look, and the bright rim where the front is.
void sleep(inout vec3 color, inout vec3 shine, vec3 at) {
	if (sleeps < 0) {
		return;
	}
	bool awake = ((wake_awake >> sleeps) & 1) == 1;
	bool moving = ((wake_moving >> sleeps) & 1) == 1;
	bool crossed = ((wake_crossed >> sleeps) & 1) == 1;
	if (awake && !moving && !crossed) {
		return;
	}
	float level = awake ? 2.0 : 1.0;
	float rim = 0.0;
	if (moving || crossed) {
		// The middle of the edge is the front itself, so light and beat fall together.
		float x = (wake_radius - wake_way(at)) / wake_width;
		if (moving) {
			level = mix(wake_levels.x, wake_levels.y, smoothstep(-0.5, 0.5, x));
		}
		rim = smoothstep(-0.5, 0.5, x) * (1.0 - smoothstep(0.5, 1.5, x)) * wake_color.a;
	}
	vec3 full = color;
	float grey = dot(color, vec3(0.3, 0.55, 0.15));
	vec3 asleep = mix(vec3(grey), color, 0.25) * vec3(0.16, 0.22, 0.4) * mix(0.35, 1.0, min(level, 1.0));
	float woken = clamp(level - 1.0, 0.0, 1.0);
	// The rim takes the place of the lamp light instead of adding to it, so it stays a deep colour and never glares.
	color = mix(asleep, full, woken) * (1.0 - 0.75 * rim);
	shine = shine * woken + wake_color.rgb * (0.35 + 0.65 * full) * rim;
}

/// Light in two flat steps. The shaded side keeps a tinted base, but only for the sun:
/// a small lamp must fade to nothing at the end of its reach.
vec3 toon_light(vec3 normal, vec3 light, float attenuation, vec3 light_color, bool sun) {
	float d = dot(normal, light) * (sun ? attenuation : 1.0);
	float band = smoothstep(0.02, 0.06, d) * 0.6 + smoothstep(0.5, 0.54, d) * 0.4;
	vec3 lit = sun ? mix(shade_tint * 0.35, vec3(1.0), band) : vec3(band * attenuation);
	return lit * light_color / PI;
}
