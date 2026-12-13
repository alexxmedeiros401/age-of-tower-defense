shader_type spatial;
// The painted ground of a lava map (v0.9.21). It draws like the plain ground material, but the glowing cracks and
// molten pools painted into it are alive: waves of heat roll slowly through them, they brighten and dim, and they
// shimmer. `lava_mask` marks the painted lava (tools/lava_mask.py writes ground_<map>_lava.png).
render_mode diffuse_burley, specular_schlick_ggx;
#include "ground_paint.gdshaderinc"
uniform sampler2D lava_mask : filter_linear, repeat_disable;
uniform vec3 hot : source_color = vec3(1.0, 0.72, 0.22);
uniform vec3 warm : source_color = vec3(1.0, 0.3, 0.04);
uniform float glow = 1.7;

void fragment() {
	vec2 uv = paint_uv();
	vec3 g = terrain_color(uv);
	float m = texture(lava_mask, uv).r;
	ALBEDO = g;
	ROUGHNESS = 1.0;
	if (m > 0.02) {
		float t = TIME;
		vec2 p = wp.xz;
		// slow waves of heat travelling across the field, and a faster flicker along each crack
		float wave = vnoise(p * 0.45 + vec2(t * 0.22, t * 0.11)) * 0.6 + vnoise(p * 1.3 - vec2(t * 0.35, -t * 0.2)) * 0.4;
		float pulse = smoothstep(0.25, 0.85, wave);
		float shimmer = 0.82 + 0.18 * sin(t * 4.0 + vnoise(p * 6.0) * 12.0);
		vec3 col = mix(warm, hot, pulse);
		ALBEDO = mix(g, g * vec3(0.45, 0.32, 0.25), m * 0.75);   // the painted glow dims, so the live glow leads
		EMISSION = col * glow * m * (0.25 + 0.95 * pulse) * shimmer;
	}
}
