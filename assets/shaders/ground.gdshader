// The battlefield's top surface. Five photoscanned grounds are blended by a small "splat" map
// (one pixel per cell, written by TerrainView), so terrain types melt into each other instead of
// stopping at tile edges. Faint grid lines keep cells countable; land beyond the board fades out.
shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D tex_base : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_base : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_rough : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_rough : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_forest : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_forest : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_rock : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_char : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_char : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D splat : filter_linear, repeat_disable;   // r rough, g forest, b rock, a burnt
uniform sampler2D road : filter_linear, repeat_disable;    // 1 where a road runs
uniform sampler2D tex_road : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_road : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 tint_road : source_color = vec4(1.0);
uniform sampler2D warp : repeat_enable, filter_linear_mipmap;
uniform vec4 tint_base : source_color = vec4(1.0);
uniform vec4 tint_rough : source_color = vec4(1.0);
uniform vec4 tint_forest : source_color = vec4(1.0);
uniform vec4 tint_rock : source_color = vec4(1.0);
uniform vec4 haze : source_color = vec4(0.1, 0.12, 0.16, 1.0);
uniform vec2 board = vec2(24.0, 18.0);
uniform float border = 8.0;
uniform float grid = 0.5;
uniform float roughness = 0.95;
uniform float wash = 0.0;        // how far open and rough ground fade to grey, so figures stand out
uniform float glint = 0.0;       // snow sparkle

varying vec3 at;

vec3 wobble(vec3 p) {
	vec3 n = textureLod(warp, p.xz * 0.21 + p.y * vec2(0.37, 0.19), 0.0).rgb - 0.5;
	vec3 m = textureLod(warp, p.zx * 0.17 + p.y * vec2(0.13, 0.41) + 0.37, 0.0).rgb - 0.5;
	return vec3(n.r * 0.12, m.g * 0.07, m.r * 0.12);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += wobble(at);
}

float blend(float w, vec3 c) {
	return smoothstep(0.32, 0.62, w + (dot(c, vec3(0.333)) - 0.35) * 0.45 * step(0.02, w));
}

void fragment() {
	vec2 uv = at.xz * 0.33;
	vec3 n = texture(warp, at.xz * 0.09).rgb;
	vec2 bend = (texture(warp, at.xz * 0.45).rg - 0.5) * 0.9;
	vec4 w = texture(splat, (at.xz + 0.5 + bend + border) / (board + 2.0 * border));

	vec3 c = texture(tex_base, uv).rgb * tint_base.rgb;
	c = mix(c, texture(tex_base, uv.yx * 0.31 + 0.4).rgb * tint_base.rgb, 0.35);
	vec3 nm = texture(nrm_base, uv).rgb;
	vec3 t = texture(tex_rough, uv * 1.1).rgb;
	float k = blend(w.r, t);
	c = mix(c, t * tint_rough.rgb, k);
	nm = mix(nm, texture(nrm_rough, uv * 1.1).rgb, k);
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), wash);
	t = texture(tex_road, uv * 1.15).rgb;
	float path = texture(road, (at.xz + 0.5 + bend * 0.45 + border) / (board + 2.0 * border)).r;
	k = smoothstep(0.42, 0.66, path + (n.r - 0.5) * 0.35);
	c = mix(c, t * tint_road.rgb * mix(0.86, 1.06, smoothstep(0.6, 1.0, path)), k * 0.9);
	nm = mix(nm, texture(nrm_road, uv * 1.15).rgb, k);
	t = texture(tex_forest, uv * 1.2).rgb;
	k = blend(w.g, t);
	c = mix(c, t * tint_forest.rgb, k);
	nm = mix(nm, texture(nrm_forest, uv * 1.2).rgb, k);
	t = texture(tex_rock, uv * 1.1).rgb;
	k = blend(w.b, t);
	c = mix(c, t * tint_rock.rgb, k);
	nm = mix(nm, texture(nrm_rock, uv * 1.1).rgb, k);
	t = texture(tex_char, uv * 1.2).rgb;
	k = blend(w.a, t);
	c = mix(c, t * vec3(0.5, 0.45, 0.42), k);
	nm = mix(nm, texture(nrm_char, uv * 1.2).rgb, k);

	c *= 0.8 + 0.45 * n.r;
	c *= 1.0 + 0.11 * clamp((at.y - 1.0) / 0.5, -1.0, 2.0);               // higher land catches more light
	float rim = smoothstep(0.55, 1.0, COLOR.r + (n.b - 0.5) * 0.35);       // worn, pale lip above a drop
	c = mix(c, (c + 0.07) * 1.55, rim * 0.6);

	vec2 f = abs(fract(at.xz) - 0.5);
	float line = 1.0 - smoothstep(0.004, 0.032, min(f.x, f.y));
	vec2 past = max(max(-0.5 - at.xz, at.xz - board + 0.5), 0.0);
	float out_by = length(past);
	float inside = 1.0 - step(0.001, out_by);
	c *= 1.0 - line * grid * inside;

	float far = smoothstep(0.3, border * 0.85, out_by + (n.g - 0.5) * 2.0 * step(0.001, out_by));
	ALBEDO = mix(c, vec3(0.0), far) * mix(1.0, 0.72, step(0.001, out_by));
	EMISSION = haze.rgb * far;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 1.2 * (1.0 - far);
	ROUGHNESS = roughness - glint * 0.4 * step(0.82, texture(warp, at.xz * 5.1).r);
	SPECULAR = mix(0.35, 0.0, far);
}
