shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float nivel_cores : hint_range(4.0, 64.0) = 16.0;
uniform float intensidade_dither : hint_range(0.0, 0.1) = 0.02;

void fragment() {
	vec3 cor = texture(screen_texture, SCREEN_UV).rgb;
	
	// Padrão clássico de dithering (pontilhado de jogos antigos)
	vec2 pos = floor(FRAGCOORD.xy);
	float dither = mod(pos.x + pos.y, 2.0) * 2.0 - 1.0;
	cor += dither * intensidade_dither;
	
	// Reduz a profundidade de cor (efeito PS1 / 16-bit)
	cor = floor(cor * nivel_cores + 0.5) / nivel_cores;
	
	COLOR = vec4(cor, 1.0);
}