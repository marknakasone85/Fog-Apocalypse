shader_type spatial;
// The ground: dead grass, cracked earth, ash. The road is drawn here too.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 roads[12];
uniform int road_count = 0;
uniform float road_z = 19.0;
uniform float green = 0.0;         // after the fog: the grass comes back (0..1)
uniform float mended = 0.0;        // and the roads are patched and painted as the valley is rebuilt (0..1)
varying vec3 wpos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 5.2) * 0.27 + noise(p * 4.3 + 1.7) * 0.15 + noise(p * 9.1 + 8.3) * 0.08;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float a = fbm(p * 0.12);
	float b = fbm(p * 0.9 + 20.0);
	float f = noise(p * 13.0);
	vec3 earth = mix(vec3(0.052, 0.042, 0.03), vec3(0.085, 0.072, 0.05), b);
	vec3 grass = mix(vec3(0.075, 0.07, 0.034), vec3(0.11, 0.1, 0.055), b);
	vec3 ash = vec3(0.13, 0.13, 0.115);
	grass = mix(grass, mix(vec3(0.032, 0.08, 0.02), vec3(0.065, 0.135, 0.035), b), green);
	float lawn = smoothstep(mix(0.38, 0.16, green), mix(0.6, 0.42, green), a + 0.3 * (b - 0.5));
	vec3 c = mix(earth, grass, lawn);
	c = mix(c, ash, 0.6 * (1.0 - green) * smoothstep(0.58, 0.8, fbm(p * 0.3 + 40.0)));
	c *= 0.7 + 0.6 * f;
	float rough = 0.96;
	float bump = b * 0.5 + f * 0.12;
	// puddles of the black rain
	float pud = smoothstep(0.66, 0.7, fbm(p * 0.22 + 77.0));
	c = mix(c, mix(vec3(0.018, 0.02, 0.016), vec3(0.03, 0.05, 0.065), green), pud * 0.9);
	rough = mix(rough, 0.08, pud);
	// the road runs along x
	float wob = (noise(p * 0.4) - 0.5) * 0.5;
	float rd = 1000.0;                // how far to the middle of the nearest road
	float ra = 0.0;                   // and how far along it
	for (int i = 0; i < road_count; i++) {
		vec2 s0 = roads[i].xy;
		vec2 dv = roads[i].zw - s0;
		float len = length(dv);
		vec2 u = dv / len;
		float al = clamp(dot(p - s0, u), 0.0, len);
		float d0 = length(p - s0 - u * al);
		if (d0 < rd) {
			rd = d0;
			ra = al;
		}
	}
	float road = 1.0 - smoothstep(3.6 + wob, 3.9 + wob, rd);
	float crack = smoothstep(0.47, 0.5, abs(noise(p * 0.75) - 0.5) + 0.47) ;
	float cr = 1.0 - smoothstep(0.0, 0.035, abs(noise(p * 0.8 + 9.0) - 0.5));
	vec3 tar = vec3(0.045, 0.045, 0.047) * (0.7 + 0.5 * f) * (0.8 + 0.4 * a);
	float dash = step(fract(ra / 6.0), 0.5) * (1.0 - smoothstep(0.07, 0.1, rd)) * mix(step(0.35, noise(p * 2.0)), 1.0, mended);
	float side = (1.0 - smoothstep(0.05, 0.08, abs(rd - 3.2))) * mix(step(0.42, noise(p * 1.7 + 4.0)), 1.0, mended);
	tar = mix(tar, mix(vec3(0.3, 0.28, 0.2), vec3(0.62, 0.6, 0.5), mended), max(dash, side) * 0.7);
	tar *= 1.0 - 0.65 * cr * (1.0 - mended);
	c = mix(c, tar, road * mix(crack, 1.0, mended));
	rough = mix(rough, mix(0.8, 0.12, pud), road);
	// the worn path from the bunker door to the road
	float path = (1.0 - smoothstep(0.9, 1.7, abs(p.x + (noise(vec2(p.y * 0.3, 1.0)) - 0.5)))) * step(4.0, p.y) * step(p.y, road_z);
	c = mix(c, earth * 1.25 * (0.7 + 0.6 * f), path * 0.8 * (1.0 - road));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = mix(0.25, 0.6, pud);
	vec3 nn = normalize(vec3(dFdx(bump), 0.0, dFdy(bump)) * 0.0 + vec3(0.0, 1.0, 0.0));
	float e = 0.06;
	float bx = fbm((p + vec2(e, 0.0)) * 0.9 + 20.0) - b;
	float bz = fbm((p + vec2(0.0, e)) * 0.9 + 20.0) - b;
	float fade = clamp(1.0 - length(wpos - CAMERA_POSITION_WORLD) / 30.0, 0.0, 1.0) * (1.0 - pud);
	nn = normalize(vec3(-bx * 3.5 * fade, 1.0, -bz * 3.5 * fade));
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}
