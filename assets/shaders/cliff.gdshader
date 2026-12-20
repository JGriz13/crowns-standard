// Vertical faces between height levels: rock mapped by world position, with the ground above
// spilling over the lip. UV.y runs from 0 at the top edge down in world units.
shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D tex_cliff : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_cliff : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_base : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D warp : repeat_enable, filter_linear_mipmap;
uniform vec4 tint_cliff : source_color = vec4(1.0);
uniform vec4 tint_base : source_color = vec4(1.0);
uniform float spill = 0.16;
uniform vec4 haze : source_color = vec4(0.1, 0.12, 0.16, 1.0);
uniform vec2 board = vec2(24.0, 18.0);
uniform float border = 8.0;

varying vec3 at;

vec3 wobble(vec3 p) {  // identical to ground.gdshader, so edges meet exactly
	vec3 n = textureLod(warp, p.xz * 0.21 + p.y * vec2(0.37, 0.19), 0.0).rgb - 0.5;
	vec3 m = textureLod(warp, p.zx * 0.17 + p.y * vec2(0.13, 0.41) + 0.37, 0.0).rgb - 0.5;
	return vec3(n.r * 0.12, m.g * 0.07, m.r * 0.12);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += wobble(at);
}

void fragment() {
	vec2 uv = vec2(at.x + at.z, -at.y) * 0.42;
	vec3 c = texture(tex_cliff, uv).rgb * tint_cliff.rgb;
	float n = texture(warp, vec2((at.x + at.z) * 1.3, at.y * 0.4)).r;
	float lip = 1.0 - smoothstep(spill * 0.5, spill * 0.75, UV.y + (n - 0.5) * 0.28);
	c = mix(c, texture(tex_base, vec2(at.x + at.z, at.y) * 0.33).rgb * tint_base.rgb * 0.9, lip);
	c *= mix(1.0, 0.55, smoothstep(0.1, 0.6, UV.y));
	vec2 past = max(max(-0.5 - at.xz, at.xz - board + 0.5), 0.0);
	float far = smoothstep(0.3, border * 0.85, length(past));
	ALBEDO = mix(c, vec3(0.0), far);
	EMISSION = haze.rgb * far;
	NORMAL_MAP = texture(nrm_cliff, uv).rgb;
	NORMAL_MAP_DEPTH = 1.6 * (1.0 - lip);
	ROUGHNESS = 0.95;
	SPECULAR = 0.25;
}
