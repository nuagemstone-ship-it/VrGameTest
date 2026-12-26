// Shared by toon.gdshader and plant.gdshader.

uniform vec3 shade_tint : source_color = vec3(0.45, 0.42, 0.7);
/// Makes the surface shine by itself, for glowing things in the cave.
uniform float glow : hint_range(0.0, 3.0) = 0.0;
/// Extra shine of the parts a model marks with vertex alpha below 1.
uniform float marked_glow : hint_range(0.0, 3.0) = 1.0;

/// Which cave layer this surface sleeps with. -1 never sleeps.
uniform int sleeps : hint_range(-1, 30) = -1;
global uniform vec3 wake_origin;
global uniform float wake_radius;
global uniform vec4 wake_color : source_color;
/// The layer the wave is moving through now, and one bit for every layer already awake.
global uniform int wake_layer;
global uniform int wake_awake;

const float WAKE_WIDTH = 1.5;

/// Turns the final colour into its sleeping version outside the wave, with a bright front at the edge.
void sleep(inout vec3 color, inout vec3 shine, vec3 world_pos) {
	if (sleeps < 0 || ((wake_awake >> sleeps) & 1) == 1) {
		return;
	}
	float behind = sleeps == wake_layer ? wake_radius - distance(world_pos, wake_origin) : -100.0;
	float awake = smoothstep(-0.5, 0.5, behind);
	float front = smoothstep(-0.5, 0.0, behind) * (1.0 - smoothstep(0.0, WAKE_WIDTH - 0.5, behind));
	float grey = dot(color, vec3(0.3, 0.55, 0.15));
	vec3 asleep = mix(vec3(grey), color, 0.25) * vec3(0.16, 0.22, 0.4);
	color = mix(asleep, color, awake);
	shine = shine * awake + wake_color.rgb * front;
}

/// Light in two flat steps. The shaded side keeps a tinted base, but only for the sun:
/// a small lamp must fade to nothing at the end of its reach.
vec3 toon_light(vec3 normal, vec3 light, float attenuation, vec3 light_color, bool sun) {
	float d = dot(normal, light) * (sun ? attenuation : 1.0);
	float band = smoothstep(0.02, 0.06, d) * 0.6 + smoothstep(0.5, 0.54, d) * 0.4;
	vec3 lit = sun ? mix(shade_tint * 0.35, vec3(1.0), band) : vec3(band * attenuation);
	return lit * light_color / PI;
}
