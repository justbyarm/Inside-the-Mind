shader_type spatial;
render_mode unshaded;
// Ночное окно с каплями дождя.

uniform vec3 sky_top : source_color = vec3(0.04, 0.06, 0.12);
uniform vec3 sky_bottom : source_color = vec3(0.10, 0.12, 0.20);
uniform vec3 city : source_color = vec3(1.0, 0.75, 0.45);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	vec3 col = mix(sky_top, sky_bottom, uv.y);
	// Огни города внизу.
	vec2 g = floor(uv * vec2(40.0, 24.0));
	float lit = step(0.93, hash(g)) * step(0.62, uv.y);
	col += city * lit * (0.5 + 0.5 * sin(TIME * 0.5 + hash(g) * 6.0)) * 0.6;
	// Струйки дождя.
	float streak = 0.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		vec2 p = uv * vec2(60.0 + fi * 20.0, 4.0);
		p.y += -TIME * (1.5 + fi * 0.7) + hash(vec2(floor(p.x), fi)) * 10.0;
		float h = hash(vec2(floor(p.x), floor(p.y) + fi));
		// Капля падает вниз: яркая «голова» снизу, хвост тянется вверх.
		float drop = smoothstep(1.0, 0.9, fract(p.y)) * fract(p.y);
		streak += step(0.86, h) * drop * 0.5;
	}
	col += vec3(0.5, 0.6, 0.8) * streak * 0.35;
	ALBEDO = col;
	EMISSION = col * 0.6;
}
