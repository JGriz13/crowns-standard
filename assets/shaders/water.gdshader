// Shallow or deep water over a real bed: colour thickens with depth, foam gathers at the banks.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 shallow : source_color = vec4(0.25, 0.5, 0.55, 0.45);
uniform vec4 deep : source_color = vec4(0.04, 0.16, 0.24, 0.97);
uniform vec4 foam_color : source_color = vec4(0.85, 0.92, 0.95, 1.0);
uniform float clarity = 0.35;     // world units until the water turns opaque
uniform float foam = 0.6;
uniform sampler2D normal_a : hint_normal, repeat_enable;
uniform sampler2D normal_b : hint_normal, repeat_enable;
uniform sampler2D warp : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float through = max(0.0, VERTEX.z - p.z / p.w);
	float k = clamp(through / clarity, 0.0, 1.0);
	vec3 n1 = texture(normal_a, at.xz * 0.2 + TIME * vec2(0.025, 0.015)).rgb;
	vec3 n2 = texture(normal_b, at.xz * 0.37 - TIME * vec2(0.02, -0.03)).rgb;
	float lace = texture(warp, at.xz * 1.5 + n1.xy * 0.15 + TIME * 0.02).r;
	float edge = (1.0 - smoothstep(0.02, 0.16, through)) * smoothstep(0.38, 0.6, lace + (0.06 - through) * 2.0) * foam;
	vec4 c = mix(shallow, deep, k);
	ALBEDO = mix(c.rgb, foam_color.rgb, edge);
	ALPHA = max(c.a, edge);
	NORMAL_MAP = mix(n1, n2, 0.5);
	NORMAL_MAP_DEPTH = 0.35;
	ROUGHNESS = mix(0.22, 0.8, edge);
	SPECULAR = 0.25;
}
