shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "unit_paint.gdshaderinc"
uniform float enamel = 0.0;

void fragment() {
	bool trim = UV.x < -0.5;
	vec3 dye = painted_surface(UV, 0.0);
	vec3 channels = finish_data(UV);
	float value = dot(dye, vec3(0.2126, 0.7152, 0.0722));
	// Preserve bright cloth and dark seams without blowing out skin under the map sun.
	ALBEDO = clamp(mix(vec3(value), dye, 1.16) * (1.10 - 0.17 * value), vec3(0.0), vec3(1.0));
	ALBEDO *= mix(vec3(1.0), vec3(0.675,0.728,0.775), enamel);
	METALLIC = channels.b;
	ROUGHNESS = clamp(channels.g, mix(0.48, 0.31, METALLIC), 0.94);
	SPECULAR = sheen * mix(0.77, 1.12, METALLIC);
	if (!trim && relief_depth > 0.0) {
		NORMAL_MAP = texture(relief, UV).rgb;
		NORMAL_MAP_DEPTH = relief_depth;
	}
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.7);
	vec3 rim = mix(vec3(0.20, 0.09, 0.04), vec3(0.09, 0.085, 0.23), smoothstep(-0.7, 0.1, NORMAL.x));
	float glow = trim ? smoothstep(0.80, 1.0, material_finish) : 0.0;
	EMISSION = ((rim + ALBEDO * 0.14) * edge + ALBEDO * (0.035 + glow * 0.65)) * channels.r;
}
