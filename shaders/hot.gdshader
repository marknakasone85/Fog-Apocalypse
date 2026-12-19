shader_type spatial;
// Warm bodies seen through the thermal scope: bright whatever the fog and the light are doing.
render_mode unshaded, fog_disabled, shadows_disabled;
uniform float heat = 1.0;
void fragment() {
	float f = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.8);
	ALBEDO = vec3(mix(0.82, 1.3, f) * heat);
}
