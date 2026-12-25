class_name VisualStyleProfile
extends Resource

## Contratto dati per uno stile visivo completamente disaccoppiato dallo scheletro di gioco.
## Ogni stile vive nella propria cartella (es. res://styles/<nome_stile>/) e fornisce
## materiali per slot semantici, texture (come Texture2D o path PNG sicuri), luci/ambiente e post-process.

@export var style_id: String = "greybox"
@export var display_name: String = "Prototipo Greybox"
@export_multiline var description: String = ""

## Mappa semantic slot_id (es. "floor_stone", "wall_stone", "pillar_stone") -> Material.
@export var surface_materials: Dictionary = {}
## Mappa opzionale slot_id -> path PNG (es. "res://styles/.../stone_floor_128.png") iniettato come `albedo_tex`
## se lo ShaderMaterial dello slot non ha gia' una texture assegnata. Funziona sia con .import che con PNG nuovi!
@export var surface_texture_paths: Dictionary = {}

## Mappa categoria superficie entita' ("armor", "metal", "cloth", "wood", "ash") -> Texture2D.
@export var entity_textures: Dictionary = {}
## Fallback path PNG per entita' (stesso meccanismo .import-safe).
@export var entity_texture_paths: Dictionary = {}
@export var entity_texture_nearest: bool = false
@export var entity_texture_triplanar: bool = true
@export var entity_texture_scale: float = 2.2
## Materiale next_pass opzionale applicato ai materiali delle entita' (es. rim-light / bordo stile).
@export var entity_next_pass: Material

@export_group("Environment Overrides")
@export var use_environment_overrides: bool = false
@export var background_color: Color = Color(0.045, 0.055, 0.085, 1.0)
@export var ambient_light_color: Color = Color(0.24, 0.27, 0.36, 1.0)
@export var ambient_light_energy: float = 0.72
@export var fog_enabled: bool = true
@export var fog_light_color: Color = Color(0.08, 0.095, 0.14, 1.0)
@export var fog_density: float = 0.015
@export var glow_enabled: bool = true
@export var glow_intensity: float = 0.4
@export var ssao_enabled: bool = false
@export var ssao_radius: float = 1.1
@export var ssao_intensity: float = 1.5
@export var directional_light_color: Color = Color(0.76, 0.86, 0.95, 1.0)
@export var directional_light_energy: float = 1.15

@export_group("Post-Process 3D (Sotto la HUD)")
## ShaderMaterial fullscreen applicato sul CanvasLayer 1 (sotto tutte le UI 1080p).
@export var post_process_material: ShaderMaterial
## Scala opzionale del rendering 3D (1.0 = nativo 1080p, 0.5-0.75 = 3D retro con HUD nitida).
@export_range(0.35, 1.0, 0.05) var viewport_3d_scale: float = 1.0

var _tex_cache: Dictionary = {}


func get_surface_material(slot_id: String) -> Material:
	if not surface_materials.has(slot_id):
		return null
	var m: Variant = surface_materials[slot_id]
	if not (m is Material):
		return null
	var mat: Material = m as Material
	if mat is ShaderMaterial and surface_texture_paths.has(slot_id):
		var sm: ShaderMaterial = mat as ShaderMaterial
		if sm.get_shader_parameter("albedo_tex") == null:
			var tex: Texture2D = resolve_texture_path(str(surface_texture_paths[slot_id]))
			if tex != null:
				sm.set_shader_parameter("albedo_tex", tex)
	return mat


func get_entity_texture(surface_kind: String) -> Texture2D:
	if entity_textures.has(surface_kind):
		var t: Variant = entity_textures[surface_kind]
		if t is Texture2D:
			return t as Texture2D
	if entity_texture_paths.has(surface_kind):
		var resolved: Texture2D = resolve_texture_path(str(entity_texture_paths[surface_kind]))
		if resolved != null:
			return resolved
	if entity_textures.has("default"):
		var d: Variant = entity_textures["default"]
		if d is Texture2D:
			return d as Texture2D
	if entity_texture_paths.has("default"):
		return resolve_texture_path(str(entity_texture_paths["default"]))
	return null


func resolve_texture_path(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D

	var tex: Texture2D = null
	# 1. Usa la risorsa importata da Godot Editor (o presente nel PCK esportato) se disponibile.
	if FileAccess.file_exists(res_path + ".import") or res_path.ends_with(".tres") or res_path.ends_with(".res"):
		var loaded: Resource = load(res_path)
		if loaded is Texture2D:
			tex = loaded as Texture2D

	# 2. Fallback PNG diretto: permette di sostituire/aggiungere PNG senza dover prima riaprire l'Editor.
	if tex == null and FileAccess.file_exists(res_path):
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)

	if tex != null:
		_tex_cache[res_path] = tex
	return tex
