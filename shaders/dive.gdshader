shader_type canvas_item;
// Нырок в сознание: изображение втягивается в центр, края темнеют,
// по краям туннеля пульсируют красные «сосуды».

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 c = SCREEN_UV - 0.5;
	float z = progress;
	vec3 acc = vec3(0.0);
	for (int i = 0; i < 10; i++) {
		float s = 1.0 - z * 0.6 * float(i) / 10.0;
		acc += textureLod(screen_texture, 0.5 + c * s, z * 2.5).rgb;
	}
	acc /= 10.0;
	float r = length(c * vec2(1.0, 0.85));
	float hole = 0.8 * (1.0 - smoothstep(0.0, 0.95, z));
	float edge = smoothstep(hole - 0.05, hole + 0.1, r);
	float veins = 0.55 + 0.45 * sin(r * 55.0 - TIME * 9.0 + sin(atan(c.y, c.x) * 7.0) * 2.0);
	vec3 red = vec3(0.88, 0.14, 0.18) * veins;
	vec3 col = mix(acc, red, edge * smoothstep(0.05, 0.45, z));
	col = mix(col, vec3(0.0), smoothstep(hole + 0.08, hole + 0.35, r) * smoothstep(0.1, 0.5, z));
	col *= 1.0 - smoothstep(0.82, 1.0, z);
	COLOR = vec4(col, 1.0);
}
