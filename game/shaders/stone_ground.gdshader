shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform sampler2D ground : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool snow = false;

void fragment() {
	// Use the authored road and ice markings. Mip bias suppresses high-frequency grass at gameplay scale.
	vec3 ink = texture(ground, UV).rgb;
	vec3 wash = texture(ground, UV, 1.6).rgb;
	vec3 color;
	if (snow) {
		float track = smoothstep(0.015, 0.105, ink.b - ink.r);
		color = mix(ink, wash, 0.42) * mix(vec3(0.73, 0.81, 0.91), vec3(0.62, 0.78, 0.95), track);
	} else {
		float grass = smoothstep(-0.025, 0.10, wash.g - wash.r);
		vec3 meadow = mix(ink, wash, 0.83) * vec3(0.69, 0.78, 0.68);
		vec3 road = mix(ink, wash, 0.23) * vec3(1.23, 1.08, 0.78);
		color = mix(road, meadow, grass);
	}
	// Meet the surrounding ground plane at its original edge tint on wide displays.
	vec2 margin = min(UV, 1.0 - UV);
	float interior = smoothstep(0.0, 0.105, min(margin.x, margin.y));
	ALBEDO = mix(ink * vec3(0.90, 0.90, 0.88), color, interior);
	ROUGHNESS = 1.0;
}
