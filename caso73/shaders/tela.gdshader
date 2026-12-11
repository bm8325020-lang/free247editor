// Filtro de tela: reduz cores com pontilhado (dither) como no PS1,
// vinheta escura e um pouco de granulado.
shader_type canvas_item;

uniform sampler2D tela : hint_screen_texture, filter_nearest;
uniform float niveis = 24.0;
uniform float vinheta = 0.55;
uniform float grao = 0.035;
uniform float vermelho = 0.0;   // flash vermelho do susto
uniform float tempo = 0.0;

const mat4 bayer = mat4(
	vec4(0.0, 8.0, 2.0, 10.0),
	vec4(12.0, 4.0, 14.0, 6.0),
	vec4(3.0, 11.0, 1.0, 9.0),
	vec4(15.0, 7.0, 13.0, 5.0));

float rand(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233)) + tempo) * 43758.5453);
}

void fragment() {
	vec3 c = texture(tela, SCREEN_UV).rgb;
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	float d = (bayer[p.x][p.y] / 16.0 - 0.5) / niveis;
	c = floor((c + d) * niveis + 0.5) / niveis;
	vec2 q = SCREEN_UV - 0.5;
	float v = 1.0 - dot(q, q) * vinheta * 2.2;
	c *= clamp(v, 0.0, 1.0);
	c += (rand(FRAGCOORD.xy) - 0.5) * grao;
	c = mix(c, vec3(c.r * 0.6 + 0.5, 0.0, 0.0), vermelho);
	COLOR = vec4(c, 1.0);
}
