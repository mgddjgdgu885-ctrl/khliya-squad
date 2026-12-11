shader_type spatial;
render_mode cull_disabled;

uniform vec3 base_color : source_color = vec3(0.10, 0.25, 0.06);
uniform vec3 tip_color : source_color = vec3(0.42, 0.60, 0.20);
uniform float strength = 0.22;
uniform float speed = 1.6;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * speed + wp.x * 0.35 + wp.z * 0.22);
	float g = sin(TIME * speed * 2.3 + wp.x * 0.9) * 0.35;
	float bend = UV.y * UV.y;
	VERTEX.x += (s + g) * strength * bend;
	VERTEX.z += s * 0.5 * strength * bend;
}

void fragment() {
	ALBEDO = mix(base_color, tip_color, UV.y);
	ROUGHNESS = 1.0;
}
