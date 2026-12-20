// Woven cloth for capes, robes and tabards: team colour, a stitched trim along the edges, an
// optional crown emblem, and a gentle sway that grows towards the hem.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec4 color : source_color = vec4(0.25, 0.45, 0.95, 1.0);
uniform vec4 trim_color : source_color = vec4(0.85, 0.65, 0.25, 1.0);
uniform float trim = 0.05;        // width of the border, in UV
uniform float sides = 1.0;        // 0 = closed shape (skirt, sleeve): trim only top and hem
uniform float emblem = 0.0;       // 1 = draw the crown
uniform float sway = 0.03;
uniform sampler2D weave : hint_normal;

void vertex() {
	float k = UV.y * UV.y * sway;
	VERTEX.z += sin(TIME * 1.7 + UV.x * 5.0 + UV.y * 3.0) * k;
	VERTEX.x += sin(TIME * 1.1 + UV.y * 4.0) * k * 0.5;
}

float crown(vec2 p) {  // p centred, about -1..1
	float band = step(abs(p.x), 0.62) * step(abs(p.y - 0.42), 0.12);
	float points = 0.0;
	for (int i = -1; i <= 1; i++) {
		float x = abs(p.x - float(i) * 0.5);
		float tip = i == 0 ? -0.62 : -0.42;
		points = max(points, step(x, 0.26 * (p.y - tip) / (0.3 - tip)) * step(tip, p.y) * step(p.y, 0.3));
		points = max(points, step(length(p - vec2(float(i) * 0.5, tip - 0.08)), 0.09));
	}
	return max(band, points);
}

void fragment() {
	vec2 e = min(UV, 1.0 - UV);
	e.x = mix(1.0, e.x, sides);
	float edge = trim > 0.0 ? 1.0 - smoothstep(trim * 0.85, trim, min(e.x, e.y)) : 0.0;
	float line = trim > 0.0 ? smoothstep(trim * 1.25, trim * 1.3, min(e.x, e.y)) * (1.0 - smoothstep(trim * 1.45, trim * 1.5, min(e.x, e.y))) : 0.0;
	float mark = max(max(edge, line), emblem * crown((UV - vec2(0.5, 0.3)) * vec2(2.6, 4.2)));
	float shade = 0.86 + 0.14 * sin(UV.x * 60.0) * 0.3;
	ALBEDO = mix(mix(vec3(dot(color.rgb, vec3(0.3, 0.5, 0.2))), color.rgb, 0.88) * shade * 0.5, trim_color.rgb, mark);
	ROUGHNESS = mix(0.92, 0.4, mark);
	METALLIC = mark * 0.6;
	SPECULAR = 0.3;
	NORMAL_MAP = texture(weave, UV * vec2(9.0, 14.0)).rgb;
	NORMAL_MAP_DEPTH = 0.5;
	BACKLIGHT = color.rgb * 0.12;
}
