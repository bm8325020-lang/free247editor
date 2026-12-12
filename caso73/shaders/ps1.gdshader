// Visual de PS1: vertices tremendo na grade da tela, textura sem filtro,
// e cor reduzida (no filtro de tela).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform vec4 cor : source_color = vec4(1.0);
uniform vec2 escala_uv = vec2(1.0);
uniform bool uv_mundo = false;      // textura por metro (paredes e chao feitos em codigo)
uniform float tile_m = 1.0;          // quantos metros por repeticao da textura
uniform float grade = 240.0;         // resolucao do "tremido" dos vertices
uniform float emissao = 0.0;
uniform bool cor_vertice = false;    // modelos da IA 3D: cor pintada nos vertices (sRGB)
uniform float ganho = 1.0;           // clareia os modelos da IA 3D (saem escuros demais)

varying vec2 uv_v;
varying vec4 cor_v;

void vertex() {
	vec2 uv = UV * escala_uv;
	if (uv_mundo) {
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 n = abs(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
		if (n.y > 0.5) {
			uv = w.xz;
		} else if (n.x > n.z) {
			uv = vec2(w.z, -w.y);
		} else {
			uv = vec2(w.x, -w.y);
		}
		uv /= tile_m;
	}
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (clip.w > 0.05) {
		vec2 g = vec2(grade, grade * 0.5625);
		vec3 ndc = clip.xyz / clip.w;
		ndc.xy = round(ndc.xy * g) / g;
		clip.xyz = ndc * clip.w;
	}
	POSITION = clip;
	uv_v = uv;
	cor_v = COLOR;
}

void fragment() {
	vec4 c = texture(tex, uv_v) * cor;
	if (cor_vertice) {
		c.rgb *= pow(cor_v.rgb, vec3(2.2));
	}
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = min(c.rgb * ganho, vec3(1.0));
	EMISSION = c.rgb * emissao;
}
