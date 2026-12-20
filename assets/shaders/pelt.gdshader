// The wolf's coat: thousands of small strips from tools/blender/wolf.py, coloured by vertex and cut
// into tapering hairs by a strand mask. UV.y runs from root to tip.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D strands : source_color, filter_linear_mipmap, repeat_disable;

void vertex() {
	// A breath of wind along the tips.
	VERTEX += NORMAL * sin(TIME * 1.6 + VERTEX.x * 2.5 + VERTEX.z * 2.0) * 0.012 * UV.y * UV.y;
}

void fragment() {
	// Far away the mask blurs; lower the cut-off there so the coat doesn't thin out.
	float far = clamp(length(fwidth(UV)) * 2.0, 0.0, 1.0);
	vec4 s = texture(strands, UV);
	if (s.a < mix(0.42, 0.12, far)) {
		discard;
	}
	ALBEDO = COLOR.rgb * s.rgb;
	ROUGHNESS = 0.95;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;  // light both sides from the body's own normal, not the strip's
	}
	BACKLIGHT = COLOR.rgb * 0.25;
}
