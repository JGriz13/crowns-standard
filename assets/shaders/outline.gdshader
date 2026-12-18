// Inverted-hull outline: draws the mesh's back faces pushed out along the normals in a flat
// colour. Applied as a next_pass on character materials, it gives every unit a team-coloured
// silhouette that stays readable at any zoom.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.1, 0.1, 0.1, 1.0);
uniform float width = 0.025;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
