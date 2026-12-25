shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

// Passaggio secondario (next_pass) per entita' (giocatore, nemici, NPC):
// aggiunge un leggero rim-light Fresnel stile luna/cenere per staccare le silhouette
// dai pavimenti scuri senza interferire con colori armatura o flash di parry/danno.

uniform vec4 rim_color : source_color = vec4(0.52, 0.64, 0.82, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.4;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.42;

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, rim_power);
	// Leggera quantizzazione a gradini per coerenza Neo-PSX
	fresnel = floor(fresnel * 6.0 + 0.5) / 6.0;
	ALBEDO = rim_color.rgb * fresnel * rim_strength;
}
