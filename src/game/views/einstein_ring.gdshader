// Faint Einstein ring: a soft glow that peaks at RING_RADIUS and fades out on both sides, so
// it reads as light bent round the hole and not as a boundary or a grid line.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

const float RING_RADIUS = 3.5;
const float HALF_WIDTH = 0.6;

uniform vec3 ring_color : source_color = vec3(1.0);
uniform float strength = 0.3;

varying vec2 local_xz;

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	float d = abs(length(local_xz) - RING_RADIUS) / HALF_WIDTH;
	float glow = 1.0 - smoothstep(0.0, 1.0, d);
	ALBEDO = ring_color;
	ALPHA = strength * glow * glow;
}
