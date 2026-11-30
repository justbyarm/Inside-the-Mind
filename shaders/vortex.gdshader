shader_type canvas_item;
// Переход в сознание пациента: изображение закручивается в красную воронку.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.878, 0.141, 0.184, 1.0);

void fragment() {
	vec2 uv = SCREEN_UV - 0.5;
	float r = length(uv);
	float ang = progress * 10.0 * (1.0 - smoothstep(0.0, 0.8, r));
	float s = sin(ang);
	float c = cos(ang);
	vec2 suv = vec2(c * uv.x - s * uv.y, s * uv.x + c * uv.y) * (1.0 - progress * 0.6) + 0.5;
	vec3 col = textureLod(screen_texture, suv, progress * 3.0).rgb;
	vec3 red = tint.rgb * (1.3 - r * 1.8);
	col = mix(col, red, smoothstep(0.15, 0.75, progress));
	col = mix(col, vec3(0.0), smoothstep(0.7, 1.0, progress));
	COLOR = vec4(col, 1.0);
}
