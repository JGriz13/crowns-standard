// Gear built and baked in Blender (tools/blender): one texture atlas per character. Where the mask
// is white the baked shade is tinted with the team colour. Vertex colour says how much cloth sways.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 team : source_color = vec4(0.25, 0.45, 0.95, 1.0);
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D mask_map : hint_default_black, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;

void vertex() {
	float k = COLOR.r * 0.06;
	VERTEX.z += sin(TIME * 1.7 + VERTEX.x * 7.0 + VERTEX.y * 3.0) * k;
	VERTEX.x += sin(TIME * 1.1 + VERTEX.y * 4.0) * k * 0.4;
}

void fragment() {
	vec3 base = texture(color_map, UV).rgb;
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 tint = mix(vec3(dot(team.rgb, vec3(0.3, 0.5, 0.2))), team.rgb, 0.92);
	ALBEDO = mix(base, base * tint * 1.9, texture(mask_map, UV).r);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_map, UV).rgb;
}
