// Accretion disk of a black hole, drawn on the disk torus (inner 1.4, outer 3.0 in model units).
// - Temperature of a thin disk goes as r^-3/4: hotter and whiter towards the inner edge, and
//   the radiated flux (~ T^4) falls off outwards, softened here so the outer disk stays coloured.
// - Spiral streaks wind round the hole and turn with `spin_phase` (set by BlackHoleView).
// - Doppler beaming: gas moving towards the camera is brighter, the receding side dimmer.
// Unshaded, additive, no screen texture: cheap on phones and in the Compatibility renderer.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

const float INNER_RADIUS = 1.4;
const float OUTER_RADIUS = 3.0;

uniform vec3 disk_color : source_color = vec3(1.0, 0.54, 0.24);
// Angle (radians, counter-clockwise seen from +Y) the streak pattern has turned by.
uniform float spin_phase = 0.0;
uniform float brightness = 1.0;
// Share of the inner-edge brightness the outer disk keeps (the flat disk before the shader was 0.75).
uniform float floor_brightness = 0.85;
// How white the hottest gas is (0 = stays disk_color, 1 = pure white at the inner edge).
uniform float whiteness = 0.5;
// Orbital speed as a fraction of c at the inner edge; the beaming strength.
uniform float beta = 0.45;
uniform float streak_contrast = 0.3;

varying vec2 local_xz;
varying float beaming;

void vertex() {
	local_xz = VERTEX.xz;
	float r = max(length(VERTEX.xz), 0.001);
	// Gas orbits counter-clockwise seen from +Y, the direction the streaks turn.
	vec3 tangent = vec3(VERTEX.z, 0.0, -VERTEX.x) / r;
	vec3 world_tangent = normalize(mat3(MODEL_MATRIX) * tangent);
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to_camera = normalize(CAMERA_POSITION_WORLD - world_pos);
	// Keplerian speed ~ r^-1/2. Doppler factor of a source moving at v: 1 / (1 - v.n), cubed for
	// the brightness of a continuous flow.
	float speed = beta * inversesqrt(r / INNER_RADIUS);
	float d = 1.0 / (1.0 - speed * dot(world_tangent, to_camera));
	beaming = d * d * d;
}

void fragment() {
	float r = length(local_xz);
	float u = r / INNER_RADIUS;
	float temperature = pow(u, -0.75);
	float cold = pow(OUTER_RADIUS / INNER_RADIUS, -0.75);
	float hot = clamp((temperature - cold) / (1.0 - cold), 0.0, 1.0);
	// Flux falls off outwards, but never below `floor_brightness`, so the whole disk keeps the
	// hole's colour: that colour is how players tell the holes apart.
	float flux = floor_brightness + (1.0 - floor_brightness) * pow(u, -1.5);

	float angle = atan(-local_xz.y, local_xz.x) - spin_phase;
	float arms = 0.5 + 0.5 * sin(3.0 * angle + 2.4 * log(u));
	float fine = 0.5 + 0.5 * sin(8.0 * angle - 4.0 * log(u) + 1.3);
	// Streaks modulate the brightness by +-streak_contrast and never carve dark gaps.
	float streaks = 1.0 + streak_contrast * (2.0 * arms * (0.6 + 0.4 * fine) - 1.0);

	// Beaming is softened and bounded: one side is clearly brighter, the other never vanishes.
	float doppler = clamp(mix(1.0, beaming, 0.4), 0.6, 1.5);

	float edge = smoothstep(OUTER_RADIUS, OUTER_RADIUS - 0.3, r) * smoothstep(INNER_RADIUS - 0.05, INNER_RADIUS + 0.15, r);
	float intensity = flux * streaks * doppler * brightness * edge;

	ALBEDO = mix(disk_color, vec3(1.0), hot * hot * whiteness);
	ALPHA = clamp(intensity, 0.0, 1.0);
}
