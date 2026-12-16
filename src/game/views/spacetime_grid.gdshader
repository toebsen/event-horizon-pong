// Spacetime "rubber sheet": each vertex sinks under the black holes' gravity
// as felt AT THAT VERTEX — i.e. from each hole's retarded position, looked up
// in a history texture (row 0 = player, row 1 = opponent; texel = x, z, mass).
// Keep constants in sync with res://src/core/sheet_math.gd.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

const float DEPTH_SCALE = 0.05;
const float DEPTH_SOFTENING = 0.45;
const float MAX_DEPTH = 2.4;
const float WAVE_NUMBER = 5.0;
const float WAVE_ENVELOPE = 1.4;
const float WAVE_SPREAD = 0.4;
const int MAX_WAVES = 8;
const int MAX_WELLS = 4;

uniform sampler2D hole_history : filter_nearest, repeat_disable;
uniform int history_head = 0;
uniform int history_count = 1;
uniform int history_capacity = 1;
uniform float fixed_dt = 0.0166667;
uniform float c_gravity = 10.0; // ripple speed only
uniform float inv_c = 0.1; // delay per unit distance: 1 / c, or 0 for instant gravity
uniform int retarded_iterations = 3;
uniform float now = 0.0;
uniform float wave_lifetime = 2.6;
uniform vec4 waves[8]; // x, z, start_time, amplitude — size must equal MAX_WAVES
uniform int wave_count = 0;
uniform vec4 wells[4]; // x, z, mass, radius² (unused here) — size must equal MAX_WELLS
uniform int well_count = 0;
uniform float field_half_length = 9.8;
uniform vec3 color_low : source_color; // set from Palette
uniform vec3 color_mid : source_color;
uniform vec3 color_high : source_color;
uniform float energy = 1.0;
uniform vec2 grid_cells = vec2(46.0, 80.0); // columns, rows; set from SpacetimeGrid
uniform float field_half_width = 4.0;
uniform float line_width = 1.25; // screen pixels

varying float v_depth;
varying float v_fade;
varying vec2 v_cell; // field position in grid cells; whole numbers are the lines

vec3 history_at(int row, float age) {
	float f = clamp(age / fixed_dt, 0.0, float(history_count - 1));
	int i0 = int(floor(f));
	int i1 = min(i0 + 1, history_count - 1);
	int idx0 = (history_head - i0 + history_capacity) % history_capacity;
	int idx1 = (history_head - i1 + history_capacity) % history_capacity;
	vec3 a = texelFetch(hole_history, ivec2(idx0, row), 0).rgb;
	vec3 b = texelFetch(hole_history, ivec2(idx1, row), 0).rgb;
	return mix(a, b, f - float(i0));
}

vec3 retarded_state(int row, vec2 p) {
	vec3 s = history_at(row, 0.0);
	for (int k = 0; k < retarded_iterations; k++) {
		s = history_at(row, distance(p, s.xy) * inv_c);
	}
	return s;
}

float wave_height(vec2 p, vec4 w) {
	float age = now - w.z;
	float r = distance(p, w.xy);
	float s = r - c_gravity * age;
	if (s < -2.2 || s > 0.6) {
		return 0.0;
	}
	float fade = max(0.0, 1.0 - age / wave_lifetime);
	return w.w * exp(-s * s * WAVE_ENVELOPE) * sin(s * WAVE_NUMBER) * fade / sqrt(1.0 + r * WAVE_SPREAD);
}

void vertex() {
	// The grid mesh sits at the world origin, so model space == world space.
	vec2 p = VERTEX.xz;
	float y = 0.0;
	for (int row = 0; row < 2; row++) {
		vec3 s = retarded_state(row, p);
		vec2 d = p - s.xy;
		y -= DEPTH_SCALE * s.z / sqrt(dot(d, d) + DEPTH_SOFTENING);
	}
	// Wells never move, so their dent has no delay.
	for (int i = 0; i < MAX_WELLS; i++) {
		if (i < well_count) {
			vec2 d = p - wells[i].xy;
			y -= DEPTH_SCALE * wells[i].z / sqrt(dot(d, d) + DEPTH_SOFTENING);
		}
	}
	y = max(y, -MAX_DEPTH);
	for (int i = 0; i < MAX_WAVES; i++) {
		if (i < wave_count) {
			y += wave_height(p, waves[i]);
		}
	}
	VERTEX.y = y;
	v_depth = clamp(-y / MAX_DEPTH, 0.0, 1.0);
	v_fade = max(0.0, 1.0 - pow(abs(p.y) / field_half_length, 6.0));
	v_cell = (p + vec2(field_half_width, field_half_length)) / vec2(field_half_width, field_half_length) * 0.5 * grid_cells;
}

void fragment() {
	vec3 col = mix(color_low, color_mid, min(1.0, v_depth * 2.2));
	if (v_depth > 0.45) {
		col = mix(col, color_high, clamp((v_depth - 0.45) * 1.2, 0.0, 1.0));
	}
	// Lines are drawn here, not as mesh lines, so they can be anti-aliased: coverage comes from
	// the distance in pixels to the nearest line (fwidth turns cell units into pixels).
	vec2 fw = max(fwidth(v_cell), vec2(1e-5));
	vec2 dist_px = abs(fract(v_cell - 0.5) - 0.5) / fw;
	vec2 cover = 1.0 - smoothstep(vec2(line_width * 0.5 - 0.5), vec2(line_width * 0.5 + 0.5), dist_px);
	// Where a cell shrinks to a few pixels the lines would alias into moire: blend to their average
	// brightness (line width / cell size) instead.
	vec2 resolved = smoothstep(vec2(2.0), vec2(5.0), 1.0 / fw);
	cover = mix(min(vec2(1.0), line_width * fw), cover, resolved);
	float line = 1.0 - (1.0 - cover.x) * (1.0 - cover.y);
	ALBEDO = col * line * v_fade * energy;
}
