shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D artwork : source_color, filter_linear_mipmap;
uniform vec4 pigment : source_color = vec4(1.0);
uniform int material_kind = 0;
uniform bool textured = false;
uniform vec3 light_direction = vec3(0.4, 0.7, 0.6);
uniform float light_energy = 0.8;
uniform int shadow_steps = 0;
uniform float freckles = 0.0;
uniform float scar = 0.0;
uniform float beard = 0.0;
varying vec3 rest_point;

void vertex() {
	rest_point = COLOR.rgb;
}

void fragment() {
	vec4 pattern = textured ? texture(artwork, UV) : vec4(1.0);
	if (pattern.a < 0.53) {
		discard;
	}
	vec3 base = pigment.rgb * pattern.rgb;
	if (material_kind == 1) {
		float brown = smoothstep(0.035, 0.14, pattern.r - pattern.b);
		float brightness = max(pattern.r, max(pattern.g, pattern.b));
		base = mix(pattern.rgb, pigment.rgb * (0.45 + brightness), brown);
	}
	if (material_kind == 2) {
		base = mix(base, pigment.rgb * (0.5 + dot(pattern.rgb, vec3(0.22, 0.7, 0.08))), 0.85);
	}
	if (material_kind == 3) {
		vec2 face = vec2((rest_point.x - 0.5) * 9.0, (rest_point.y - 0.87) * 14.0);
		float front = smoothstep(0.53, 0.63, rest_point.z);
		float cheeks = (1.0 - smoothstep(0.20, 0.85, length(face * vec2(1.0, 2.9)))) * front;
		vec2 cell = (face + vec2(0.2, 0.3)) * 44.0;
		float seed = fract(sin(dot(floor(cell), vec2(45.13, 78.29))) * 43758.54);
		float fleck = step(length(fract(cell) - vec2(0.5)), 0.18 + seed * 0.17);
		base *= 1.0 - 0.37 * fleck * cheeks * step(seed, freckles) * step(0.01, freckles);
		float mark = 1.0 - smoothstep(0.006, 0.018, abs(face.y - face.x * 0.7 - 0.04));
		mark *= (1.0 - smoothstep(0.5, 0.6, face.x)) * smoothstep(0.23, 0.31, face.x) * front;
		base = mix(base, base * vec3(1.12, 0.61, 0.59), mark * scar);
		float stubble = (1.0 - smoothstep(0.27, 0.85, length((face - vec2(0.0, -0.8)) * vec2(1.25, 1.9)))) * front;
		base = mix(base, base * vec3(0.37, 0.27, 0.24), stubble * beard);
	}
	vec3 normal_world = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	if (!FRONT_FACING) {
		normal_world = -normal_world;
	}
	float light = max(0.0, dot(normal_world, normalize(light_direction)));
	if (shadow_steps > 1) {
		float steps = float(shadow_steps);
		light = floor(light * steps + 0.45) / steps;
	}
	float bounce = 0.12 * (1.0 - max(0.0, normal_world.y));
	ALBEDO = base * (0.57 + bounce + light * light_energy * 0.52);
}
