shader_type spatial;
// Кожа персонажа + «одежда», нарисованная по зонам тела.
// В цвете вершин: r — верх (рубашка/куртка), g — низ (брюки), b — обувь.

uniform sampler2D skin_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_rough : hint_default_white, filter_linear_mipmap;
uniform vec4 skin_tint : source_color = vec4(1.0);
uniform vec4 top_color : source_color = vec4(0.85, 0.85, 0.82, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.23, 0.24, 0.27, 1.0);
uniform vec4 shoe_color : source_color = vec4(0.8, 0.8, 0.78, 1.0);
uniform float top_rough = 0.82;
uniform float bottom_rough = 0.78;
uniform float shoe_rough = 0.45;
uniform float inflate = 0.012;
uniform sampler2D cloth_noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloth_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float cloth_scale = 24.0;

varying vec3 zones;

void vertex() {
	zones = COLOR.rgb;
	float c = clamp(COLOR.r + COLOR.g + COLOR.b, 0.0, 1.0);
	// Ткань чуть отстоит от тела — меньше видно «голых» мышц.
	VERTEX += NORMAL * inflate * smoothstep(0.3, 0.7, c);
}

void fragment() {
	vec3 z = smoothstep(vec3(0.42), vec3(0.58), zones);
	float cloth = clamp(z.x + z.y + z.z, 0.0, 1.0);
	vec3 skin = texture(skin_albedo, UV).rgb * skin_tint.rgb;
	float n = texture(cloth_noise, UV * cloth_scale).r;
	vec3 cc = (top_color.rgb * z.x + bottom_color.rgb * z.y + shoe_color.rgb * z.z) / max(cloth, 0.001);
	cc *= mix(0.93, 1.03, n);
	ALBEDO = mix(skin, cc, cloth);
	float cr = (top_rough * z.x + bottom_rough * z.y + shoe_rough * z.z) / max(cloth, 0.001);
	ROUGHNESS = mix(texture(skin_rough, UV).r, cr, cloth);
	vec3 sn = texture(skin_normal, UV).rgb;
	vec3 cn = texture(cloth_normal, UV * cloth_scale).rgb;
	// На одежде мышечный рельеф почти пропадает — только складки ткани.
	NORMAL_MAP = mix(sn, mix(vec3(0.5, 0.5, 1.0), sn, 0.25) + (cn - vec3(0.5, 0.5, 1.0)) * 0.35, cloth);
	SPECULAR = mix(0.5, 0.35, cloth);
	RIM = cloth * 0.12;
	RIM_TINT = 0.5;
}
