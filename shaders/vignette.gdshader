shader_type canvas_item;
// Виньетка и лёгкое зерно плёнки поверх всей игры.

uniform float strength = 0.55;
uniform float grain = 0.035;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float pulse = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV - 0.5;
	float v = smoothstep(0.35, 0.85, length(uv * vec2(1.0, 0.8)));
	float n = (hash(SCREEN_UV * 1000.0 + fract(TIME) * 37.0) - 0.5) * grain;
	float a = clamp(v * (strength + pulse) + abs(n), 0.0, 1.0);
	COLOR = vec4(mix(vec3(0.0), tint.rgb, pulse * 2.0), a);
}
