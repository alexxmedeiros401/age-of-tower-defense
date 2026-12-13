// One continuous sheet under the arena and its apron. The painted image and the
// small, scene-specific footprint map are both registered in world coordinates.
uniform sampler2D ground : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D footprints : filter_linear, repeat_disable;
uniform vec4 paint_rect;
uniform vec4 field_rect;
uniform vec3 ground_grade : source_color;
uniform vec3 road_pigment : source_color;
uniform bool engineered;
uniform bool electric;
uniform bool earthen;
uniform bool frozen;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h21(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec2 paint_uv() {
	// The last metre of each painting fades to a flat fill. Fold inside the fade,
	// continuing the banks, tilework and river masks along the same seam.
	vec2 lo = paint_rect.xy + vec2(0.10, 1.25);
	vec2 hi = paint_rect.xy + paint_rect.zw - vec2(0.10, 1.25);
	vec2 edge = clamp(wp.xz, lo, hi);
	vec2 p = edge + clamp((edge - wp.xz) * 0.41, vec2(-2.0), vec2(2.0));
	return (p - paint_rect.xy) / paint_rect.zw;
}

// Twin shallow ruts follow the very same distance ramp as the simulated
// route. Break up the edges in world space so the grain stays put on zoom.
vec3 dirt_lane(vec3 col, vec2 p, float trail, float pools, float slope, float footprint) {
	float aa = clamp(footprint*0.52, 0.009, 0.048);
	float wear = vnoise(p*2.83 + vec2(23.2, 12.7));
	float marks = h21(floor(p*7.5 + 0.24));
	float lane = trail + (wear - 0.5)*0.038 + (marks - 0.5)*0.012;
	float edge = 1.0 - smoothstep(0.005, 0.044 + aa, abs(lane-0.537));
	float skirt = smoothstep(0.295, 0.41, lane)*(1.0-smoothstep(0.45, 0.526, lane));
	float wheel = 1.0 - smoothstep(0.008, 0.038 + aa, abs(lane-0.736));
	float shoulder = 1.0 - smoothstep(0.012, 0.039 + aa, abs(lane-0.695));
	float strength = clamp(0.779 + pools*0.63 + (wear-0.5)*0.92, 0.20, 1.0);
	col *= 1.0 + strength * (0.055*shoulder - 0.122*wheel);
	col *= 1.0 + (0.061 + 0.51*slope)*edge;
	col *= 1.0 + (marks-0.5)*0.052 + (wear-0.5)*0.11;
	// Stones sink into the soft edge, with a small shaded face on the
	// opposite side from the key light. Keep the route centre open.
	vec2 tile = p * vec2(2.29,2.73);
	vec2 key = floor(tile);
	float seed = h21(key+vec2(7.61,1.72));
	vec2 xy = fract(tile) - 0.5 + vec2(seed-0.5,h21(key.yx)-0.5)*0.44;
	float r = abs(xy.x+xy.y*(seed-0.6)) + 1.29*abs(xy.y);
	float chip = (1.0-smoothstep(0.095,0.273,r)) * smoothstep(0.34,0.65,seed);
	float mask = smoothstep(0.248,0.438,lane)*(1.0-smoothstep(0.56,0.689,lane));
	float side = smoothstep(-0.081,0.022,xy.x - xy.y);
	vec3 rock = mix(col*vec3(0.47,0.41,0.35), road_pigment*0.81+vec3(0.142,0.137,0.095), side);
	col *= 1.0 - 0.094*skirt;
	return mix(col,rock,0.80*chip*mask);
}

vec3 terrain_color(vec2 uv) {
	vec2 p = wp.xz;
	vec2 field_uv = (p - field_rect.xy) / field_rect.zw;
	vec3 field = texture(footprints, field_uv).rgb;
	float trail = field.r;
	float road = smoothstep(0.44, 0.57, trail);
	float lip = smoothstep(0.34, 0.46, trail) * (1.0 - smoothstep(0.48, 0.59, trail));
	float verge = smoothstep(0.14, 0.37, trail) * (1.0 - smoothstep(0.41, 0.54, trail));
	vec2 to_sun = vec2(-0.59, 0.81) * 0.14 / field_rect.zw;
	float slope = texture(footprints, field_uv + to_sun).r - texture(footprints, field_uv - to_sun).r;
	vec3 ink = texture(ground, uv).rgb;
	vec3 wash = texture(ground, uv, 1.65).rgb;
	vec3 meadow = mix(ink, wash, engineered ? 0.36 : 0.70) * ground_grade;
	vec3 track = mix(ink, wash, 0.085) * vec3(1.02, 0.95, 0.85);
	// Keep the painted grain, railway ties, warning stripes and arrows visible through the stain.
	track = mix(track, road_pigment, electric ? 0.115 : (engineered ? 0.17 : 0.235));
	vec3 col = mix(meadow, track, road);
	float pools = (vnoise(p * 0.245 + vec2(11.3, 4.7)) + 0.36 * vnoise(p * 0.71)) - 0.68;
	col *= 1.0 + pools * (engineered ? 0.14 : 0.345) * (1.0 - road * 0.64);
	if (!engineered) {
		float eddies = vnoise(p * 1.134 + vec2(pools * 1.33)) - 0.46;
		float turf = smoothstep(0.01, 0.11, ink.g - ink.r);
		float loam = 1.0 - smoothstep(0.26, 0.57, trail);
		col *= vec3(1.0) + loam * turf * (eddies * vec3(0.27, 0.081, -0.29) + vec3(-0.139, -0.062, 0.18));
		col *= 1.0 - verge * 0.27 * eddies;
	}
	col *= 1.0 - verge * (electric ? 0.16 : 0.235);
	col *= 1.0 + lip * (0.045 + slope * 1.26);
	col += lip * road_pigment * (electric ? 0.25 : 0.054);
	float footprint = fwidth(trail);
	if (earthen && trail > 0.18) {
		float feather = smoothstep(0.18,0.43,trail);
		col = mix(col, dirt_lane(col,p,trail,pools,slope,footprint), feather);
	}
	// Packed blue ice, a narrow compressed edge and the pale cap of the snowbank.
	if (frozen) {
		float track_depth = smoothstep(0.35, 0.62, trail);
		float drift = smoothstep(0.25, 0.386, trail) * (1.0 - smoothstep(0.39, 0.54, trail));
		float groove = 1.0 - smoothstep(0.046, 0.14 + footprint * 0.23, abs(trail - 0.596));
		col *= 1.0 - track_depth * vec3(0.49, 0.27, 0.105);
		col *= 1.0 - groove * vec3(0.455, 0.36, 0.22);
		col += drift * vec3(0.24, 0.23, 0.18);
		// Soft diagonal facets in the exposed ice.
		float face = fract((dot(p, vec2(0.837, 0.663)) + pools * 0.214) * 0.46);
		float glint = smoothstep(0.38, 0.51, face) * (1.0 - smoothstep(0.53, 0.64, face));
		col += road * (0.76 + pools) * glint * vec3(0.054, 0.073, 0.092);
	}
	// Two soft terms keep stones and trees attached to the ground on shadowless devices too.
	col *= 1.0 - field.g * vec3(0.49, 0.44, 0.37);
	col *= 1.0 - field.b * vec3(0.26, 0.235, 0.18);
	float outer = smoothstep(8.5, 17.0, abs(p.y)) + smoothstep(15.8, 21.0, abs(p.x));
	return col * mix(vec3(1.0), vec3(0.68, 0.76, 0.84), min(outer, 1.0));
}
