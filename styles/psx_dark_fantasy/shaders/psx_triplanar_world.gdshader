shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Shader Neo-PSX World-Space Triplanar:
// - Densita' texel uniforme su qualsiasi CSG, Mesh o GridMap senza UV unwrap
// - Filtro nearest_mipmap: pixel nitidi stile PS1 senza sfarfallio (shimmering) in rotazione
// - Macro-noise world-space per spezzare la ripetizione su pavimenti/muri grandi
// - Scurimento/umidita' alla base dei muri per ancoraggio visivo al suolo
// - Micro-bump procedurale dalla luminanza della texture per far reagire fughe e spigoli alle luci

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float albedo_gain : hint_range(0.5, 3.0) = 1.55;
uniform float world_uv_scale : hint_range(0.1, 4.0) = 0.5;
uniform float triplanar_sharpness : hint_range(1.0, 16.0) = 8.0;

uniform float base_roughness : hint_range(0.0, 1.0) = 0.88;
uniform float base_metallic : hint_range(0.0, 1.0) = 0.0;
uniform float bump_strength : hint_range(0.0, 1.5) = 0.45;

// Macro-variazione anti-tiling + macchie umide/muschio
uniform float macro_noise_scale : hint_range(0.02, 1.0) = 0.14;
uniform float macro_darken_strength : hint_range(0.0, 0.6) = 0.24;
uniform vec4 macro_tint : source_color = vec4(0.76, 0.82, 0.74, 1.0);
uniform float wetness_variation : hint_range(0.0, 0.6) = 0.30;

// Ancoraggio sporco/ombra alla base dei muri (vicino y = base_ground_y)
uniform float base_grime_height : hint_range(0.0, 3.0) = 0.75;
uniform float base_grime_strength : hint_range(0.0, 0.7) = 0.34;
uniform float base_ground_y = 0.0;

// Vertex jitter stile PS1 (0.0 consigliato per leggibilita' parry/roll; 160-240 per jitter classico)
uniform float vertex_snap_resolution : hint_range(0.0, 480.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	v += 0.65 * value_noise(p);
	v += 0.35 * value_noise(p * 2.13 + vec2(17.3, 9.2));
	return v;
}

float sample_luma(vec2 uv) {
	vec3 c = texture(albedo_tex, uv).rgb;
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);

	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (vertex_snap_resolution > 1.0) {
		vec2 snapped = floor(clip.xy / clip.w * vertex_snap_resolution + 0.5) / vertex_snap_resolution;
		clip.xy = snapped * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 blend = pow(abs(wn), vec3(triplanar_sharpness));
	blend /= max(blend.x + blend.y + blend.z, 0.0001);

	vec2 uv_x = v_world_pos.zy * world_uv_scale;
	vec2 uv_y = v_world_pos.xz * world_uv_scale;
	vec2 uv_z = v_world_pos.xy * world_uv_scale;

	vec3 col_x = texture(albedo_tex, uv_x).rgb;
	vec3 col_y = texture(albedo_tex, uv_y).rgb;
	vec3 col_z = texture(albedo_tex, uv_z).rgb;

	vec3 col = col_x * blend.x + col_y * blend.y + col_z * blend.z;
	col *= tint_color.rgb * albedo_gain;

	// Macro-variazione world-space per evitare effetto griglia sui pavimenti e muri estesi
	float macro_n = fbm2(v_world_pos.xz * macro_noise_scale + vec2(v_world_pos.y * 0.08));
	float macro_mask = smoothstep(0.32, 0.78, macro_n);
	col = mix(col, col * macro_tint.rgb, macro_mask * macro_darken_strength);
	col *= mix(1.0 + macro_darken_strength * 0.30, 1.0 - macro_darken_strength * 0.85, macro_n);

	// Sporco/umidita' vicino alla base delle pareti e pilastri
	float vertical_wall = 1.0 - abs(wn.y);
	if (base_grime_height > 0.01) {
		float h = clamp((v_world_pos.y - base_ground_y) / base_grime_height, 0.0, 1.0);
		float grime = (1.0 - smoothstep(0.0, 1.0, h)) * vertical_wall;
		col *= 1.0 - grime * base_grime_strength;
	}

	// Micro-bump world-space derivato dalla luminanza pixel (reagisce a Falo' e luna)
	if (bump_strength > 0.001) {
		float eps = 1.0 / 128.0;
		vec3 bump_w = vec3(0.0);
		if (blend.y > 0.35) {
			float l0 = sample_luma(uv_y);
			float lx = sample_luma(uv_y + vec2(eps, 0.0));
			float lz = sample_luma(uv_y + vec2(0.0, eps));
			bump_w += vec3(l0 - lx, 0.0, l0 - lz) * blend.y;
		}
		if (blend.x > 0.35) {
			float l0 = sample_luma(uv_x);
			float lz = sample_luma(uv_x + vec2(eps, 0.0));
			float ly = sample_luma(uv_x + vec2(0.0, eps));
			bump_w += vec3(0.0, l0 - ly, l0 - lz) * blend.x;
		}
		if (blend.z > 0.35) {
			float l0 = sample_luma(uv_z);
			float lx = sample_luma(uv_z + vec2(eps, 0.0));
			float ly = sample_luma(uv_z + vec2(0.0, eps));
			bump_w += vec3(l0 - lx, l0 - ly, 0.0) * blend.z;
		}
		vec3 perturbed_world = normalize(wn + bump_w * bump_strength * 4.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(perturbed_world, 0.0)).xyz);
	}

	float lum = dot(col, vec3(0.299, 0.587, 0.114));

	ALBEDO = col;
	METALLIC = base_metallic;
	float wet_patch = smoothstep(0.56, 0.84, macro_n) * wetness_variation;
	float crevice_rough = (1.0 - smoothstep(0.02, 0.16, lum)) * 0.14;
	ROUGHNESS = clamp(base_roughness - wet_patch + crevice_rough, 0.24, 0.98);
}
