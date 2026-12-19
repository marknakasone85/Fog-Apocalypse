shader_type spatial;
// Every building, prop and monster: vertex colour + a pattern picked by COLOR.a, with grime in mesh space.
// COLOR.a: 0 plain, 0.1 concrete, 0.2 brick, 0.3 siding, 0.4 planks, 0.5 metal sheet, 0.6 tiles, 0.7 skin, 0.8 rock,
// 0.9 the living walls of the cave.
// CUSTOM0: roughness, metallic, dirt (more near the ground), glow.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float grime = 1.0;
// @uniforms (kit.gd adds the melting here for the creatures)

varying vec3 opos;
varying vec3 onrm;
varying vec4 mat;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float a = mix(hash13(i), hash13(i + vec3(1.0, 0.0, 0.0)), u.x);
	float b = mix(hash13(i + vec3(0.0, 1.0, 0.0)), hash13(i + vec3(1.0, 1.0, 0.0)), u.x);
	float c = mix(hash13(i + vec3(0.0, 0.0, 1.0)), hash13(i + vec3(1.0, 0.0, 1.0)), u.x);
	float d = mix(hash13(i + vec3(0.0, 1.0, 1.0)), hash13(i + vec3(1.0, 1.0, 1.0)), u.x);
	return mix(mix(a, b, u.y), mix(c, d, u.y), u.z);
}
float fbm(vec3 p) {
	return vnoise(p) * 0.6 + vnoise(p * 2.13 + 7.31) * 0.28 + vnoise(p * 4.37 + 1.73) * 0.12;
}
vec3 lin(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}
// lines of a grid, softened so they don't shimmer far away
float lines(float x, float w) {
	float fw = fwidth(x) + 0.0001;
	float d = abs(fract(x + 0.5) - 0.5);
	return (1.0 - smoothstep(w, w + fw * 1.5, d)) * clamp(1.0 - fw * 1.5, 0.0, 1.0);
}

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
	mat = CUSTOM0;
}

void fragment() {
	vec3 n = normalize(onrm);
	vec3 an = abs(n);
	// along the wall, up the wall
	vec2 uv = an.y > 0.7 ? opos.xz : vec2(an.x > an.z ? opos.z : opos.x, opos.y);
	vec3 c = lin(COLOR.rgb);
	float rough = mat.r;
	float metal = mat.g;
	int k = int(COLOR.a * 10.0 + 0.5);
	float big = fbm(opos * 0.45 + 3.0);
	float fine = vnoise(opos * 17.0);
	if (k == 1) {                                   // poured concrete: boards' seams, stains, pits
		c *= 0.78 + 0.4 * big;
		c *= 0.93 + 0.14 * fine;
		c *= 1.0 - 0.22 * max(lines(uv.y / 1.2, 0.006), lines(uv.x / 2.4, 0.004));
	} else if (k == 2) {                            // bricks
		float row = floor(uv.y / 0.085);
		float bx = uv.x / 0.25 + 0.5 * mod(row, 2.0);
		float tone = hash13(vec3(floor(bx), row, 3.0));
		c *= 0.72 + 0.5 * tone;
		float m = max(lines(uv.y / 0.085, 0.06), lines(bx, 0.025));
		c = mix(c, vec3(0.2, 0.19, 0.17), m * 0.75);
	} else if (k == 3) {                            // wooden siding with peeling paint
		float r = uv.y / 0.16;
		c *= 0.86 + 0.16 * hash13(vec3(floor(r), 1.0, 2.0)) + 0.1 * fract(r);
		c *= 1.0 - 0.5 * lines(r, 0.04);
		float peel = smoothstep(0.56, 0.62, fbm(opos * vec3(1.3, 3.5, 1.3)));
		c = mix(c, vec3(0.1, 0.08, 0.065) * (0.8 + 0.5 * fine), peel * 0.8);
	} else if (k == 4) {                            // planks
		float r = (an.y > 0.7 ? uv.x : uv.x) / 0.19;
		float g = vnoise(vec3(uv.x * 30.0, uv.y * 1.6, floor(r)));
		c *= 0.7 + 0.35 * hash13(vec3(floor(r), 5.0, 2.0)) + 0.25 * g;
		c *= 1.0 - 0.7 * lines(r, 0.03);
	} else if (k == 5) {                            // corrugated sheet, rusting
		float w = sin(uv.x * 42.0);
		c *= 0.86 + 0.14 * w;
		float rust = smoothstep(0.5, 0.68, fbm(opos * vec3(1.1, 0.6, 1.1) + 9.0));
		c = mix(c, vec3(0.13, 0.055, 0.025) * (0.7 + 0.6 * fine), rust);
		metal *= 1.0 - rust;
	} else if (k == 6) {                            // floor tiles
		vec2 t = uv / 0.45;
		c *= 0.84 + 0.2 * hash13(vec3(floor(t + 0.5), 4.0));
		c *= 1.0 - 0.5 * max(lines(t.x + 0.5, 0.015), lines(t.y + 0.5, 0.015));
	} else if (k == 7) {                            // the things' hide: veined and wet
		float v = fbm(opos * vec3(9.0, 4.0, 9.0));
		float sinew = abs(vnoise(opos * vec3(26.0, 3.0, 26.0)) - 0.5) * 2.0;        // stringy muscle
		c *= (0.35 + 1.1 * v) * (0.55 + 0.6 * sinew);
		c = mix(c, vec3(0.07, 0.018, 0.015), smoothstep(0.56, 0.66, vnoise(opos * 8.0 + 4.0)) * 0.75);
		rough = mix(rough, 0.5, smoothstep(0.55, 0.75, v));
	} else if (k == 8) {                            // rock: layers, cracks and moss
		float lay = vnoise(vec3(opos.x * 0.5, opos.y * 2.6 + fbm(opos * 0.7) * 2.0, opos.z * 0.5));
		c *= 0.5 + 0.55 * lay + 0.35 * fbm(opos * 2.3);
		c *= 1.0 - 0.6 * (1.0 - smoothstep(0.0, 0.05, abs(vnoise(opos * 1.4 + 2.0) - 0.5)));
		c *= 0.85 + 0.3 * fine;
	} else if (k == 9) {                            // living walls: wet folds and veins
		float f = fbm(opos * vec3(1.6, 2.6, 1.6));
		float vein = 1.0 - smoothstep(0.0, 0.07, abs(vnoise(opos * 1.9 + f * 2.0) - 0.5));
		c *= 0.45 + 1.1 * f;
		c = mix(c, vec3(0.2, 0.015, 0.012), vein * 0.7);
		rough = mix(0.65, 0.2, smoothstep(0.4, 0.7, f));
	} else {
		c *= 0.92 + 0.12 * fine;
	}
	if (k < 7 && mat.a < 0.01) {                    // fallout dust, damp and drips
		float g = fbm(opos * vec3(0.9, 0.5, 0.9) + 11.0);
		float drip = vnoise(vec3(opos.x * 6.0, opos.y * 0.45, opos.z * 6.0)) * (1.0 - an.y);
		c *= 1.0 - grime * 0.3 * smoothstep(0.5, 0.85, drip);
		c = mix(c, vec3(0.085, 0.08, 0.05), grime * clamp(mat.b * 0.75 * g + 0.3 * smoothstep(0.55, 0.85, g) * max(n.y, 0.15), 0.0, 0.8));
		rough = mix(rough, 0.95, mat.b * g);
	}
	ALBEDO = c;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = metal;
	EMISSION = lin(COLOR.rgb) * mat.a * 9.0;
	// @melt
}
