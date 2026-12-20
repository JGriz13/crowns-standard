// Leaves, needles, grass and flowers: cut-out texture, biome tint, light shining through, and
// wind that moves the tips more than the base. snow whitens whatever faces the sky.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, alpha_to_coverage;

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float gray = 0.0;        // strip the original hue before tinting
uniform float wind = 0.05;
uniform float stiff = 1.0;       // height (model units) at which sway reaches full strength
uniform float snow = 0.0;
varying float up;
varying float depth_in;   // 0 deep inside the crown, 1 at its sunlit edge

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = clamp(VERTEX.y / stiff, 0.0, 1.5);
	float gust = 0.6 + 0.4 * sin(TIME * 0.5 + w.x * 0.2);
	vec3 push = vec3(sin(TIME * 1.6 + w.x * 1.3 + w.z), 0.0, cos(TIME * 1.3 + w.z * 1.1)) * wind * k * k * gust;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
	// Light the plant as one soft volume instead of hundreds of separate cards.
	vec3 puff = normalize(vec3(VERTEX.x, VERTEX.y * 0.6 + stiff * 0.25, VERTEX.z) / stiff + vec3(0.0, 0.25, 0.0));
	NORMAL = normalize(mix(NORMAL, puff, 0.55));
	float h = clamp(VERTEX.y / stiff, 0.0, 1.0);
	depth_in = clamp(length(VERTEX.xz) / (stiff * 0.3), 0.0, 1.0) * 0.45 + h * 0.55;
	depth_in *= 0.8 + 0.4 * fract(sin(dot(floor(VERTEX * 9.0 / stiff), vec3(12.99, 78.23, 37.7))) * 4375.5);
}

void fragment() {
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec4 t = texture(tex, UV);
	vec3 c = mix(t.rgb, vec3(dot(t.rgb, vec3(0.4, 0.5, 0.1)) * 1.5), gray) * tint.rgb;
	c = mix(c, vec3(0.6, 0.66, 0.75), snow * smoothstep(-0.1, 0.65, up));
	c *= mix(0.4, 1.2, depth_in);
	ALBEDO = c * COLOR.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.3;
	ALPHA_ANTIALIASING_EDGE = 0.2;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(tex, 0));
	BACKLIGHT = c * 0.25 * (1.0 - snow);
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
}
