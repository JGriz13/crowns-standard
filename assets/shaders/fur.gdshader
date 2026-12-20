// Shell fur for the wolves. MeshKit.smoothed() stores each vertex's rest position in UV and UV2,
// so markings and strands stay put while the body moves.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float shell = 0.0;          // 0 = skin, 1 = fur tips
uniform float fur_length = 0.0016;
uniform vec4 collar : source_color = vec4(0.25, 0.45, 0.95, 1.0);
uniform sampler2D strands : repeat_enable, filter_linear_mipmap;

varying vec3 rest;   // 0..1 across the wolf's bounds: x width, y height, z length (0 = tail)
varying vec3 rest_n;

void vertex() {
	rest = vec3(UV.x, 1.0 - UV.y, UV2.x);  // the source file has Y pointing down
	float snout = smoothstep(0.86, 0.95, rest.z);
	float paws = 1.0 - smoothstep(0.1, 0.4, rest.y);
	float len = fur_length * (1.0 - 0.8 * snout) * (1.0 - 0.75 * paws) * mix(1.0, 1.9, smoothstep(0.5, 0.75, rest.z) * (1.0 - snout));
	VERTEX += NORMAL * len * shell;
}

void fragment() {
	float n = max(texture(strands, rest.zy * vec2(3.2, 1.7)).r, texture(strands, rest.xz * vec2(1.1, 3.2)).r * 0.97);
	if (shell > 0.0 && n < 0.42 + shell * 0.45) {
		discard;
	}
	float patchy = texture(strands, rest.zy * 0.12).r;
	vec3 back = vec3(0.13, 0.12, 0.12);
	vec3 flank = vec3(0.36, 0.33, 0.30);
	vec3 belly = vec3(0.68, 0.64, 0.57);
	float h = rest.y + (patchy - 0.5) * 0.18;
	vec3 c = mix(belly, flank, smoothstep(0.3, 0.52, h));
	c = mix(c, back, smoothstep(0.6, 0.78, h) * (1.0 - smoothstep(0.82, 0.9, rest.z) * 0.6));
	c = mix(c, vec3(0.05), smoothstep(0.965, 0.985, rest.z));          // nose
	float band = smoothstep(0.675, 0.685, rest.z) * (1.0 - smoothstep(0.725, 0.735, rest.z)) * step(0.42, rest.y);
	c = mix(c, collar.rgb, band);
	ALBEDO = c * (0.45 + 0.75 * shell) * (0.8 + 0.4 * n);
	ROUGHNESS = 0.95;
}
