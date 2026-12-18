// Shallow water: two scrolling noise normal maps, fresnel tint and gentle transparency.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 shallow_color : source_color = vec4(0.22, 0.5, 0.72, 0.82);
uniform vec4 deep_color : source_color = vec4(0.08, 0.22, 0.42, 0.9);
uniform sampler2D normal_a : hint_normal;
uniform sampler2D normal_b : hint_normal;
uniform float scale = 0.35;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_pos.xz * scale;
	vec3 n1 = texture(normal_a, uv + TIME * vec2(0.03, 0.02)).rgb;
	vec3 n2 = texture(normal_b, uv * 1.7 - TIME * vec2(0.025, -0.035)).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = 0.6;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec4 c = mix(shallow_color, deep_color, fresnel);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.7;
}
