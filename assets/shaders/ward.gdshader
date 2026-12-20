// Arcane Shield: clear in the middle, bright at the rim, with a drifting web of light.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.35, 0.75, 1.0, 1.0);

float hex(vec2 p) {
	p.x *= 1.1547;
	p.y += mod(floor(p.x), 2.0) * 0.5;
	p = abs(mod(p, 1.0) - 0.5);
	return abs(max(p.x * 1.5 + p.y, p.y * 2.0) - 1.0);
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	float web = 1.0 - smoothstep(0.0, 0.09, hex(UV * vec2(14.0, 9.0)));
	float sweep = 0.5 + 0.5 * sin(UV.y * 9.0 - TIME * 2.2);
	ALBEDO = color.rgb;
	ALPHA = clamp(rim * 0.85 + web * (0.06 + 0.16 * sweep) + 0.03, 0.0, 1.0);
}
