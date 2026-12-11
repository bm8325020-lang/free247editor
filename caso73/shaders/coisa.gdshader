// A Coisa: quase uma sombra. Corpo escuro, so a borda pega um pouco de luz,
// e a malha treme de leve (respira) para nao parecer um boneco parado.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform vec4 cor : source_color = vec4(1.0);
uniform float grade = 240.0;
uniform float emissao = 0.0;
uniform float escuro = 0.26;   // quanto da textura aparece
uniform float tremor = 0.012;  // metros (antes da escala do modelo)
uniform vec3 borda_cor = vec3(0.16, 0.17, 0.19);  // luz de contorno (mais forte no susto)

uniform bool cor_vertice = false;
uniform float contraste = 1.0;   // >1 escurece dobras, boca e olhos (textura das criaturas)
varying vec2 uv_v;
varying vec4 cor_v;

void vertex() {
	float f = sin(TIME * 9.0 + VERTEX.y * 31.0 + VERTEX.x * 17.0)
			+ 0.5 * sin(TIME * 23.0 + VERTEX.z * 41.0);
	VERTEX += NORMAL * f * tremor;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (clip.w > 0.05) {
		vec2 g = vec2(grade, grade * 0.5625);
		vec3 ndc = clip.xyz / clip.w;
		ndc.xy = round(ndc.xy * g) / g;
		clip.xyz = ndc * clip.w;
	}
	POSITION = clip;
	uv_v = UV;
	cor_v = COLOR;
}

void fragment() {
	vec4 c = texture(tex, uv_v);
	if (c.a < 0.5) {
		discard;
	}
	float borda = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	if (cor_vertice) {
		c.rgb *= pow(cor_v.rgb, vec3(2.2));
	}
	c.rgb = pow(c.rgb, vec3(contraste));
	vec3 base = c.rgb * cor.rgb * escuro;
	ALBEDO = base + borda_cor * borda;
	EMISSION = c.rgb * cor.rgb * emissao;
}
