// Lake ice: frosted blue with white cracks and a polished sheen.
shader_type spatial;
// No sun glint: with this camera a flat sheet would catch it everywhere at once and turn white.
render_mode specular_disabled;

uniform sampler2D warp : repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_a : hint_normal, repeat_enable;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float cracks(vec2 p) {
	float a = texture(warp, p).r;
	float b = texture(warp, p.yx * 1.6 + 0.3).r;
	return max(1.0 - smoothstep(0.0, 0.012, abs(a - 0.5)), (1.0 - smoothstep(0.0, 0.009, abs(b - 0.52))) * 0.7);
}

void fragment() {
	float frost = texture(warp, at.xz * 0.6).r;
	float c = cracks(at.xz * 0.42);
	float c2 = cracks(at.xz * 0.42 + VIEW.xy * 0.03);  // a second layer, deeper in the ice
	vec3 col = mix(vec3(0.16, 0.36, 0.48), vec3(0.55, 0.75, 0.85), smoothstep(0.3, 0.75, frost));
	col = mix(col, vec3(0.9, 0.96, 1.0), max(c, c2 * 0.4));
	vec2 f = abs(fract(at.xz) - 0.5);
	col *= 1.0 - 0.22 * (1.0 - smoothstep(0.006, 0.026, min(f.x, f.y)));
	ALBEDO = col;
	NORMAL_MAP = texture(normal_a, at.xz * 0.5).rgb;
	NORMAL_MAP_DEPTH = 0.12 + c * 0.5;
	ROUGHNESS = mix(0.08, 0.5, smoothstep(0.45, 0.8, frost) + c * 0.4);
	SPECULAR = 0.7;
}
