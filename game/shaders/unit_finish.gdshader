shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform float relief_depth = 0.0;
uniform float metal = 1.0;
uniform float rough = 1.0;
uniform float sheen = 0.35;

void fragment() {
	vec3 dye = texture(paint, UV).rgb;
	vec3 channels = texture(orm, UV).rgb;
	float value = dot(dye, vec3(0.2126, 0.7152, 0.0722));
	// Keep dark seams, bring out the colour of leather and cloth, soften hot spots on plate.
	ALBEDO = clamp(mix(vec3(value), dye, 1.22) * (1.09 - 0.14 * value), vec3(0.0), vec3(1.0));
	METALLIC = channels.b * metal;
	ROUGHNESS = clamp(channels.g * rough, 0.32, 0.94);
	SPECULAR = sheen;
	if (relief_depth > 0.0) {
		NORMAL_MAP = texture(relief, UV).rgb;
		NORMAL_MAP_DEPTH = relief_depth;
	}
	// A cool edge separates silhouettes from the ground even on maps with no backlight.
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = (vec3(0.045, 0.085, 0.19) + ALBEDO * 0.18) * edge;
}
