shader_type spatial;
render_mode unshaded, cull_disabled;

// The model viewer has a fixed, camera-relative key, bounce and two soft edge lights.
// Shade in linear light on both the desktop and the web renderer.
#include "unit_paint.gdshaderinc"
uniform float enamel = 0.0;

// Two scales of pigment breakup anchored to the undeformed surface. A
// derivative cutoff removes marks smaller than a pixel on a moving model.
float daub(vec2 p) {
	vec2 u = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = vec4(dot(u, vec2(0.06711, 0.041253))) + vec4(0.0, 0.06711, 0.041253, 0.108363);
	vec4 s = fract(h * vec4(2.3117));
	s *= s + 19.63;
	s = fract(s * s * (s + 0.1216));
	return mix(mix(s.x, s.y, f.x), mix(s.z, s.w, f.x), f.y);
}

void fragment() {
	bool trim = UV.x < -0.5;
	vec3 ink = painted_surface(UV, -0.40);
	vec3 data = finish_data(UV);
	float ao = data.r;
	float gloss = 1.0 - clamp(data.g, 0.05, 0.97);
	float steel = clamp(data.b, 0.0, 1.0);
	float glow = trim ? smoothstep(0.80, 1.00, material_finish) : 0.0;
	vec3 n = normalize(NORMAL);
	if (!trim && relief_depth > 0.0) {
		vec2 bump = texture(relief, UV).rg * 2.0 - 1.0;
		n = normalize(n + (TANGENT * bump.x + BINORMAL * bump.y) * relief_depth);
	}
	if (OUTPUT_IS_SRGB) {
		ink = pow(max(ink,vec3(0.0)), vec3(2.2));
	}
	float luma = dot(ink, vec3(0.23,0.62,0.15));
	ink = max(mix(vec3(luma), ink, 1.036), vec3(0.0));
	float warm = smoothstep(0.042, 0.18, ink.r - ink.b);
	float skin = warm * (1.0-enamel) * (1.0 - smoothstep(0.13,0.42,steel));
	skin *= smoothstep(0.103,0.28,ink.g / max(ink.r,0.01)) * smoothstep(0.123,0.28,ink.r);

	float dark = 1.0 - smoothstep(0.021, 0.13, luma);
	float weave = 0.0;
	float tooth = 0.0;
	vec2 rate = fwidth(UV);
	if (UV.x < -3.0) {
		vec2 canvas = UV * vec2(19.3, 23.6);
		float size = max(rate.x,rate.y);
		float coarse = daub(canvas + vec2(129.1, 193.5)) - 0.5;
		float fine = daub(canvas * vec2(3.8, 3.47)) - 0.5;
		float fine_cut = 1.0 - smoothstep(0.006, 0.013, size);
		float stroke_cut = 1.0 - smoothstep(0.023, 0.052, size);
		float fabric = clamp(1.0 - smoothstep(0.23, 0.51, steel) - skin * 0.7,0.0,1.0);
		weave = coarse * stroke_cut + 0.71 * fine * fine_cut;
		tooth = fine * fine_cut;
		ink *= 1.0 + weave * (0.161 + 0.148*fabric + 0.084*dark - 0.036*skin);
		n = normalize(n + vec3(weave * 0.035, tooth * 0.052, 0.0) * (0.57 + fabric));
	}
	float nv = clamp(dot(n, VIEW), 0.0, 1.0);
	float polish = smoothstep(0.17,0.63,steel);
	vec3 key = normalize(vec3(-0.711, 0.496, 0.558));
	float ndl = dot(n, key);
	float lit = smoothstep(-0.293, 1.047, ndl);
	float bounce = clamp(0.50 - 0.50 * n.y,0.0,1.0);
	vec3 fill = mix(vec3(0.128,0.075,0.121), vec3(0.162,0.163,0.339), 0.5+0.5*n.y);
	vec3 diffuse = mix(fill,vec3(1.68,1.571,1.411),lit);
	diffuse += vec3(0.21,0.079,0.029) * bounce * bounce;
	diffuse += skin * vec3(0.095,0.093,0.105) * (1.0-lit);
	ink = mix(ink, ink*vec3(0.994,1.083,1.11) + vec3(0.0052,0.003,0.0031),skin);
	float contact = mix(0.29,1.0,sqrt(ao));
	float bounce_mask = mix(0.32, 1.0, smoothstep(0.001,0.054,luma));
	vec3 c = ink * diffuse * contact;

	// A dark horizon and a bright stripe of sky are reflected in curved metal.
	vec3 r = reflect(-VIEW, n);
	float band = smoothstep(-0.28,-0.114,r.y) - smoothstep(-0.025,0.114,r.y);
	float strip = smoothstep(0.71,0.78,r.y)-smoothstep(0.81,0.95,r.y);
	vec3 sky = mix(vec3(0.16,0.072,0.111),vec3(1.48,1.22,1.112),smoothstep(0.08,0.74,r.y));
	vec3 env = sky + vec3(2.59,1.93,0.95)*band + vec3(1.36,0.916,0.61)*strip;
	env *= mix(0.78, 1.14, smoothstep(-0.80, 0.61, r.x));
	c = mix(c, ink * (env + 0.22*lit) * contact, polish);

	// Soft key reflection, with a bright core narrower on polished surfaces.
	float spec = clamp(dot(n, normalize(key + VIEW)), 0.0, 1.0);
	float beam = pow(spec, mix(30.0,198.0,gloss));
	float soft = pow(spec,11.0);
	float silk = soft * (0.024 + skin*0.014) + beam * (0.041+gloss*0.207+skin*0.064);
	vec3 highlight = mix(vec3(1.0,0.89,0.74), ink+0.42, polish);
	c += highlight * (silk * (0.73+sheen) + beam * polish * 1.42) * contact * bounce_mask;
	float box = smoothstep(0.72,0.997,dot(r,normalize(vec3(0.89,0.47,-0.34))));
	c += vec3(0.46,0.48,0.99)*box*box*(0.045+0.064*gloss+0.42*polish)*ao;

	float right_sky = pow(max(dot(n, normalize(vec3(0.78,0.54,0.30))),0.0), 5.0);
	c += vec3(0.015,0.018,0.037)*right_sky*contact;
	float brush = smoothstep(0.53,0.96, dot(r,normalize(vec3(-0.65,0.68,0.4))));
	c += highlight * (0.022 + 0.033*skin + 0.337*polish) * brush*brush * contact * bounce_mask;
	float edge = pow(1.0-nv, 2.63);
	float left = smoothstep(0.39, 0.97, dot(n, normalize(vec3(-0.92,0.35,-0.22))));
	float right = smoothstep(0.24, 0.98, dot(n, normalize(vec3(0.94,0.46,-0.19))));
	float top = smoothstep(0.31,0.99,dot(n,normalize(vec3(0.04,0.87,-0.27))));
	vec3 rim = mix(vec3(1.0,0.54,0.13),vec3(0.42,0.28,1.0),smoothstep(-0.32,0.29,n.x));
	rim = mix(rim, vec3(0.39,0.47,0.65), enamel * 0.65);
	float edge_bright = max(top,max(left,right));
	float reach = mix(0.46,1.0,smoothstep(0.004,0.116,luma));
	c += rim * (edge * (0.018 + 0.70*edge_bright) + right*right*0.22 + left*left*0.335) * ao * reach;
	c += vec3(0.107,0.083,0.123) * top * top * contact * reach;
	// Satin enamel keeps surface seams visible on the bright machine shells.
	c *= mix(vec3(1.0), vec3(0.49,0.533,0.54), enamel);
	c += ink * glow * 0.75;

	// Roll off bright edges, keeping texture in gold and ivory.
	c = max((c - 0.15) * 1.064 + 0.1471, vec3(0.0016));
	float peak = max(c.r, max(c.g, c.b));
	c *= (peak < 0.69) ? 1.0 : (1.0 - 0.31*exp(-(peak-0.69)/0.31)) / peak;
	ALBEDO = OUTPUT_IS_SRGB ? pow(c,vec3(1.0/2.2)) : c;
}
