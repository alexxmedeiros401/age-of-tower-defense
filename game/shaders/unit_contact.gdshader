shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, fog_disabled;

// The platform and the animated soles share a local coordinate system. Keep
// the falloff on the upward-facing surface, even on steps and uneven planks.
uniform mat4 left_boot;
uniform mat4 right_boot;
uniform float boot_size = 1.0;
varying vec3 left_offset;
varying vec3 right_offset;
varying float level;

vec3 offset_from(vec3 p, mat4 boot) {
	vec3 delta = (p - boot[3].xyz) / boot_size;
	vec2 axis = normalize(boot[1].xz + vec2(0.0, 0.0001));
	return vec3(dot(delta.xz, vec2(axis.y, -axis.x)), dot(delta.xz, axis), delta.y);
}

void vertex() {
	left_offset = offset_from(VERTEX, left_boot);
	right_offset = offset_from(VERTEX, right_boot);
	level = smoothstep(0.26, 0.78, NORMAL.y);
}

float contact(vec3 offset) {
	vec2 d = abs(offset.xy);
	d.y = max(0.0, d.y - 0.061);
	float gap = max(0.0, abs(offset.z + 0.024) - 0.027);
	float radius = dot(d, d) + 2.6 * gap * gap;
	return 0.54 * exp2(-69.0 * radius) + 0.24 * exp2(-11.0 * radius);
}

void fragment() {
	float a = contact(left_offset);
	float b = contact(right_offset);
	ALBEDO = vec3(0.045, 0.027, 0.066);
	ALPHA = level * (a + b - a * b);
}
