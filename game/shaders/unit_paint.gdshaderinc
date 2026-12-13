// Original atlas islands use U >= 0. Sculpted parts share the same surface.
// A bias below -3 stores a projection of the bind pose in UV and the finish
// in vertex alpha. Older solid trim at U = -1 stores its finish in V.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform float relief_depth = 0.0;
uniform float metal = 1.0;
uniform float rough = 1.0;
uniform float sheen = 0.35;

varying vec3 pigment;
varying float recolor;
varying float material_finish;

void vertex() {
	recolor = 1.0 - COLOR.a;
	material_finish = UV.x < -3.0 ? COLOR.a : UV.y;
	pigment = OUTPUT_IS_SRGB ? max(1.055 * pow(COLOR.rgb, vec3(1.0 / 2.4)) - 0.055, vec3(0.0)) : COLOR.rgb;
}

vec3 painted_surface(vec2 uv, float bias) {
	if (uv.x < -0.5) {
		return pigment;
	}
	vec3 texel = texture(paint, uv, bias).rgb;
	float tone = dot(texel, vec3(0.30, 0.56, 0.14));
	return pigment * mix(texel, vec3(0.22 + 1.38 * tone), recolor);
}

vec3 finish_data(vec2 uv) {
	if (uv.x < -0.5) {
		return vec3(1.0, 0.68 - material_finish * 0.52, material_finish < 0.8 ? material_finish : 0.14);
	}
	return texture(orm, uv).rgb * vec3(1.0, rough, metal);
}
