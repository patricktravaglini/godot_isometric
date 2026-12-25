shader_type canvas_item;

// Post-process Neo-PSX eseguito su CanvasLayer 1 (sotto tutta la HUD 1080p):
// - Pixelazione opzionale esatta del solo mondo 3D (es. pixel_size = 2 => 960x540)
// - Ordered 4x4 Bayer Dithering + riduzione profondita' colore stile PS1 (15-bit morbido)
// - Vignetta gotica delicata per incorniciare la visuale isometrica

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform float pixel_size : hint_range(1.0, 4.0) = 2.0;
uniform float color_depth : hint_range(8.0, 64.0) = 28.0;
uniform float dither_strength : hint_range(0.0, 1.5) = 0.65;
uniform float vignette_strength : hint_range(0.0, 0.6) = 0.22;

float bayer4x4(ivec2 pos) {
	int x = pos.x & 3;
	int y = pos.y & 3;
	int idx = y * 4 + x;
	const float m[16] = float[16](
		 0.0,  8.0,  2.0, 10.0,
		12.0,  4.0, 14.0,  6.0,
		 3.0, 11.0,  1.0,  9.0,
		15.0,  7.0, 13.0,  5.0
	);
	return (m[idx] / 16.0) - 0.5;
}

void fragment() {
	vec2 tex_size = vec2(textureSize(screen_tex, 0));
	float ps = max(1.0, floor(pixel_size + 0.5));
	vec2 virtual_coord = floor(SCREEN_UV * tex_size / ps);
	vec2 snapped_uv = (virtual_coord + 0.5) * ps / tex_size;

	vec3 col = texture(screen_tex, snapped_uv).rgb;

	// Vignetta delicata ai bordi
	vec2 centered = SCREEN_UV * 2.0 - 1.0;
	float vig = 1.0 - dot(centered, centered) * vignette_strength * 0.45;
	col *= clamp(vig, 0.65, 1.0);

	// Ordered Bayer 4x4 dithering + quantizzazione colore
	float d = bayer4x4(ivec2(virtual_coord)) * (dither_strength / color_depth);
	col = clamp(col + vec3(d), 0.0, 1.0);
	col = floor(col * color_depth + 0.5) / color_depth;

	COLOR = vec4(col, 1.0);
}
