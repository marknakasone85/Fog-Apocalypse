shader_type canvas_item;
// Over the whole picture: night vision, thermal, the gas mask, radiation, hurt. One full-screen rectangle.
render_mode unshaded;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform int mode = 0;               // 0 eyes, 1 night vision, 2 thermal
uniform float level = 1.0;          // 1..3: better scopes have less noise
uniform float mask = 0.0;           // the gas mask over your face
uniform float hurt = 0.0;
uniform float fog_sick = 0.0;       // breathing the fog
uniform float dead = 0.0;
uniform float blood = 0.0;          // splashed on your face (or your mask)
uniform float crack = 0.0;          // 0..1: the mask's glass
uniform float dust = 0.0;           // fallout on the glass: wipe it off
uniform float scope = 0.0;          // looking down the sniper's scope

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

vec3 heat(float t) {
	vec3 c = mix(vec3(0.01, 0.0, 0.07), vec3(0.16, 0.02, 0.34), smoothstep(0.0, 0.3, t));
	c = mix(c, vec3(0.75, 0.1, 0.3), smoothstep(0.35, 0.55, t));
	c = mix(c, vec3(1.0, 0.55, 0.08), smoothstep(0.55, 0.75, t));
	return mix(c, vec3(1.0, 0.98, 0.8), smoothstep(0.75, 1.0, t));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 q = (uv - 0.5) * vec2(aspect, 1.0);
	float r = length(q);
	if (fog_sick > 0.0) {
		uv += vec2(sin(TIME * 1.7 + uv.y * 9.0), cos(TIME * 1.3 + uv.x * 8.0)) * 0.006 * fog_sick;
	}
	vec3 c = texture(screen, uv).rgb;
	float n = hash(floor(uv / SCREEN_PIXEL_SIZE / 2.0) + fract(TIME) * 731.0);
	if (mode == 1) {
		float l = dot(c, vec3(0.35, 0.5, 0.15));
		l = 1.0 - exp(-l * 5.5);
		l += (n - 0.5) * 0.22 / level;
		l *= 0.92 + 0.08 * sin(uv.y / SCREEN_PIXEL_SIZE.y * 1.6);
		c = vec3(0.12, 1.0, 0.28) * l + vec3(0.6, 0.9, 0.6) * pow(max(l, 0.0), 4.0) * 0.5;
		c *= 1.0 - smoothstep(0.42, 0.78, r) * 0.85;
	} else if (mode == 2) {
		float l = dot(c, vec3(0.3, 0.5, 0.2));
		// the cold world is kept in the purples; only the hot things (drawn bright) reach orange and white
		float t = l > 0.8 ? mix(0.72, 1.0, clamp((l - 0.8) * 4.0, 0.0, 1.0)) : 0.42 * (1.0 - exp(-l * 5.0));
		c = heat(clamp(t + (n - 0.5) * 0.05 / level, 0.0, 1.0));
		c *= 1.0 - smoothstep(0.45, 0.85, r) * 0.7;
	}
	if (mask > 0.0) {
		// two round eyepieces that nearly meet, misted at the edges
		vec2 e = vec2(abs(q.x) - 0.36 * aspect * 0.5, q.y + 0.02);
		float d = length(e * vec2(0.8, 1.0)) - 0.53;
		d = min(d, length(q * vec2(0.62, 1.25)) - 0.5);
		d += (1.0 - mask) * 0.0;
		float rim = smoothstep(-0.015, 0.03, d - (1.0 - mask) * 0.8);
		float mist = smoothstep(-0.16, 0.0, d - (1.0 - mask) * 0.8);
		c = mix(c, c * 0.8 + vec3(0.05, 0.055, 0.045), mist * 0.6);
		float dn = soft(q * 7.0 + 3.0) * 0.5 + soft(q * 31.0) * 0.3 + soft(q * 140.0) * 0.2;
		c = mix(c, vec3(0.17, 0.165, 0.11), dust * smoothstep(0.3, 0.95, dn * 0.7 + r * 0.6) * 0.8);
		c = mix(c, vec3(0.012, 0.013, 0.011) + 0.02 * smoothstep(0.05, 0.02, abs(d - 0.045)), rim);
	}
	c = mix(c, c * vec3(0.88, 1.0, 0.6) + vec3(0.02, 0.035, 0.0), fog_sick * (0.15 + 0.75 * smoothstep(0.2, 0.8, r)));
	c = mix(c, vec3(0.45, 0.02, 0.01), hurt * smoothstep(0.25, 0.9, r) * 0.8);
	if (blood > 0.0) {
		// a few drops with runs under them, thicker towards the edges
		float sp = 0.0;
		for (int i = 0; i < 2; i++) {
			float s = 4.0 + float(i) * 5.0;
			vec2 g = q * s + vec2(float(i) * 7.3, 2.0);
			vec2 cell = floor(g);
			vec2 f = fract(g) - 0.5;
			vec2 o = (vec2(hash(cell + 3.1), hash(cell + 8.7)) - 0.5) * vec2(0.5, 0.3) + vec2(0.0, -0.18);
			float size = 0.04 + pow(hash(cell + 5.5), 2.0) * 0.17;
			float ang = atan(f.y - o.y, f.x - o.x);
			float lump = 0.72 + 0.6 * soft(vec2(cos(ang), sin(ang)) * 1.3 + cell * 5.0 + 20.0);
			float drop = 1.0 - smoothstep(size * lump * 0.75, size * lump, length(f - o));
			float run = step(0.0, f.y - o.y) * (1.0 - smoothstep(size * 0.16, size * 0.3, abs(f.x - o.x + 0.012 * sin(f.y * 23.0)))) * (1.0 - smoothstep(size * 2.0, size * 3.4, f.y - o.y));
			float there = step(1.0 - blood * 0.34 * smoothstep(0.2, 0.7, r + 0.08 * float(i)), hash(cell + 1.7));
			sp = max(sp, max(drop, run * 0.8) * there);
		}
		c = mix(c, vec3(0.16, 0.004, 0.003), sp * 0.9);
	}
	if (crack > 0.0) {                                 // the glass of the mask, cracked
		float line = 0.0;
		for (int i = 0; i < 5; i++) {
			if (float(i) >= crack * 5.0) {
				break;
			}
			vec2 hitp = (vec2(hash(vec2(float(i), 4.0)), hash(vec2(float(i), 9.0))) - 0.5) * vec2(1.3, 0.8);
			vec2 d = q - hitp;
			float ang = atan(d.y, d.x);
			float len = length(d);
			float n2 = 7.0;
			float k = floor(ang / TAU * n2 + 0.5);
			float bend = (hash(vec2(k, float(i))) - 0.5) * 0.5 + 0.1 * sin(len * 23.0 + k * 3.0);
			float off = abs(ang - (k / n2 * TAU + bend * 0.6)) * len;
			float reach = 0.1 + 0.3 * hash(vec2(k, float(i) + 20.0));
			line = max(line, (1.0 - smoothstep(0.0006, 0.0022, off)) * (1.0 - smoothstep(reach * 0.6, reach, len)));
			line = max(line, (1.0 - smoothstep(0.004, 0.011, len)) * 0.8);
		}
		c = mix(c, c * 0.5 + vec3(0.5), line * 0.75);
	}
	if (scope > 0.0) {
		float sc = smoothstep(0.455, 0.462, r);
		float cross = max(step(abs(q.x), 0.0009), step(abs(q.y), 0.0009));
		c = mix(c, vec3(0.0), max(sc, cross * 0.85) * scope);
	}
	if (dead > 0.0) {
		float g = dot(c, vec3(0.3, 0.6, 0.1));
		c = mix(c, vec3(g) * vec3(0.8, 0.78, 0.75) * (1.0 - 0.6 * smoothstep(0.2, 0.9, r)), dead);
	}
	COLOR = vec4(c, 1.0);
}
