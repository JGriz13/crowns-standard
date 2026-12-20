// Molten rock: slow-drifting dark crust, split by glowing seams.
shader_type spatial;

uniform sampler2D warp : repeat_enable, filter_linear_mipmap;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz * 0.11;
	vec2 q = vec2(texture(warp, p + TIME * 0.006).r, texture(warp, p.yx - TIME * 0.005).r);
	float a = texture(warp, p * 1.7 + q * 0.5 + TIME * vec2(0.01, 0.004)).r;
	float seam = 1.0 - smoothstep(0.0, 0.075, abs(a - 0.5));
	float heat = clamp(seam + smoothstep(0.55, 0.8, q.x) * 0.35, 0.0, 1.0) * (0.85 + 0.15 * sin(TIME * 1.3 + at.x * 2.0 + at.z));
	ALBEDO = mix(vec3(0.05, 0.035, 0.03), vec3(0.5, 0.1, 0.02), heat);
	EMISSION = mix(vec3(0.5, 0.02, 0.0), vec3(1.0, 0.2, 0.01), heat * heat) * (0.1 + 1.9 * heat);
	ROUGHNESS = mix(0.85, 0.35, heat);
}
