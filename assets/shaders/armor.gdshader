// Gear built and baked in Blender (tools/blender): one texture atlas per character. Where the mask
// is white the baked shade is tinted with the team colour. Vertex colour says how much cloth sways.
shader_type spatial;
render_mode cull_disabled;

// 1 = hidden: every other pixel is dropped, so the figure turns to shadow but its layers still
// cover each other properly (real transparency would show the inside of the gear).
instance uniform float ghost = 0.0;
uniform vec4 team : source_color = vec4(0.25, 0.45, 0.95, 1.0);
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D mask_map : hint_default_black, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;

uniform float snow = 0.0;         // settles on anything facing up
varying float up;

void vertex() {
	up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y;
	float k = COLOR.r * 0.06;
	VERTEX.z += sin(TIME * 1.7 + VERTEX.x * 7.0 + VERTEX.y * 3.0) * k;
	VERTEX.x += sin(TIME * 1.1 + VERTEX.y * 4.0) * k * 0.4;
}

void fragment() {
	if (ghost > 0.5 && mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 2.0) > 0.5) {
		discard;
	}
	vec3 base = texture(color_map, UV).rgb;
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 tint = mix(vec3(dot(team.rgb, vec3(0.3, 0.5, 0.2))), team.rgb, 0.92);
	ALBEDO = mix(base, base * tint * 1.9, texture(mask_map, UV).r);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ALBEDO *= mix(1.0, 0.55, ghost);
	float drift = snow * smoothstep(0.55, 0.85, up + (base.r - 0.4) * 0.5);
	ALBEDO = mix(ALBEDO, vec3(0.86, 0.9, 0.96), drift);
	EMISSION = team.rgb * ghost * 0.7 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
}
