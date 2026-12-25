extends Node

## Autoload `VisualStyle`: gestisce lo stile visivo attivo in modo totalmente
## disaccoppiato da scene, livelli e logica di gameplay.
## - Le scene usano solo slot semantici neutri (`res://resources/materials/slots/*.tres`).
## - Le entita' registrano i propri StandardMaterial3D con un tipo semantico ("armor", "metal", ...).
## - Ogni stile vive isolato in `res://styles/<nome_stile>/` come VisualStyleProfile (.tres).
## - Premendo F4 (`cycle_visual_style`) si puo' cambiare stile a caldo in qualsiasi momento.

const VisualStyleProfileScript = preload("res://scripts/visuals/visual_style_profile.gd")
const SLOT_DIR_PREFIX: String = "res://resources/materials/slots/"
const STYLE_RESOURCE_PATHS: PackedStringArray = [
	"res://styles/psx_dark_fantasy/psx_dark_fantasy_style.tres",
	"res://styles/greybox/greybox_style.tres",
]

signal style_changed(style_id: String, display_name: String)

var _profiles: Array[Resource] = []
var _active_index: int = 0
var _last_styled_scene: Node = null

# Traccia WeakRef dei materiali entita' registrati: Array[{ref: WeakRef, kind: String}]
var _entity_materials: Array[Dictionary] = []

# Post-process CanvasLayer (layer 1 = sopra il 3D, rigorosamente sotto la HUD layer >= 10).
var _post_layer: CanvasLayer
var _post_rect: ColorRect


func _ready() -> void:
	_build_post_process_layer()
	_load_registered_styles()
	call_deferred("_apply_to_current_scene")


func _process(_delta: float) -> void:
	var cur: Node = get_tree().current_scene
	if cur != null and cur != _last_styled_scene:
		_last_styled_scene = cur
		apply_to_scene(cur)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cycle_visual_style"):
		cycle_style()


func register_style(profile: Resource) -> void:
	if profile == null or not (profile is VisualStyleProfileScript):
		return
	var new_id: String = str(profile.get("style_id"))
	for existing: Resource in _profiles:
		if str(existing.get("style_id")) == new_id:
			return
	_profiles.append(profile)


func get_active_profile() -> Resource:
	if _profiles.is_empty():
		return null
	return _profiles[clampi(_active_index, 0, _profiles.size() - 1)]


func get_active_style_id() -> String:
	var p: Resource = get_active_profile()
	return str(p.get("style_id")) if p != null else "greybox"


func get_active_style_name() -> String:
	var p: Resource = get_active_profile()
	return str(p.get("display_name")) if p != null else "Prototipo Greybox"


func set_style(style_id: String) -> bool:
	for i: int in range(_profiles.size()):
		if str(_profiles[i].get("style_id")) == style_id:
			_active_index = i
			_apply_active_style_everywhere()
			return true
	return false


func cycle_style() -> void:
	if _profiles.size() <= 1:
		return
	_active_index = (_active_index + 1) % _profiles.size()
	_apply_active_style_everywhere()


## Chiamato da PlayerVisuals, EnemyAI, NPCController, Bonfire, TrainingDummy, ecc.
## Decora un StandardMaterial3D secondo lo stile attivo senza interferire con albedo_color o emission.
func register_entity_material(mat: StandardMaterial3D, surface_kind: String = "default") -> void:
	if mat == null:
		return
	var target_id: int = mat.get_instance_id()
	for entry: Dictionary in _entity_materials:
		var wr: WeakRef = entry["ref"] as WeakRef
		var existing: Variant = wr.get_ref()
		if existing != null and existing.get_instance_id() == target_id:
			entry["kind"] = surface_kind
			_decorate_entity_material(mat, surface_kind, get_active_profile())
			return

	_entity_materials.append({
		"ref": weakref(mat),
		"kind": surface_kind,
	})
	_decorate_entity_material(mat, surface_kind, get_active_profile())


func apply_to_scene(scene_root: Node) -> void:
	if scene_root == null:
		return
	var profile: Resource = get_active_profile()
	if profile == null:
		return

	_apply_geometry_recursive(scene_root, profile)
	_apply_environment_and_lights(scene_root, profile)
	_apply_post_process(profile)
	_refresh_all_entity_materials(profile)


func _apply_to_current_scene() -> void:
	var cur: Node = get_tree().current_scene
	if cur != null:
		_last_styled_scene = cur
		apply_to_scene(cur)


func _apply_active_style_everywhere() -> void:
	var profile: Resource = get_active_profile()
	if profile == null:
		return
	var cur: Node = get_tree().current_scene
	if cur != null:
		_last_styled_scene = cur
		apply_to_scene(cur)
	else:
		_apply_post_process(profile)
		_refresh_all_entity_materials(profile)
	style_changed.emit(str(profile.get("style_id")), str(profile.get("display_name")))


func _load_registered_styles() -> void:
	_profiles.clear()
	for path: String in STYLE_RESOURCE_PATHS:
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res != null and res is VisualStyleProfileScript:
				_profiles.append(res)
	_active_index = 0


func _build_post_process_layer() -> void:
	_post_layer = CanvasLayer.new()
	_post_layer.name = "VisualStylePostLayer"
	_post_layer.layer = 1
	add_child(_post_layer)

	_post_rect = ColorRect.new()
	_post_rect.name = "PostProcessRect"
	_post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	_post_rect.visible = false
	_post_layer.add_child(_post_rect)


func _apply_post_process(profile: Resource) -> void:
	if _post_rect != null:
		var ppm: Material = profile.get("post_process_material") as Material
		if ppm != null:
			_post_rect.material = ppm
			_post_rect.visible = true
		else:
			_post_rect.material = null
			_post_rect.visible = false

	var vp: Viewport = get_viewport()
	if vp != null:
		vp.scaling_3d_scale = clampf(float(profile.get("viewport_3d_scale")), 0.35, 1.0)


func _apply_geometry_recursive(node: Node, profile: Resource) -> void:
	if node is CSGShape3D:
		_apply_to_csg(node as CSGShape3D, profile)
	elif node is MeshInstance3D:
		_apply_to_mesh_instance(node as MeshInstance3D, profile)
	elif node is GridMap:
		_apply_to_gridmap(node as GridMap, profile)

	for child: Node in node.get_children():
		_apply_geometry_recursive(child, profile)


func _apply_to_csg(csg: CSGShape3D, profile: Resource) -> void:
	var slot_id: String = _resolve_node_slot_id(csg, csg.get("material") as Material)
	if slot_id.is_empty():
		return
	if not csg.has_meta("_style_orig_material"):
		csg.set_meta("_style_orig_material", csg.get("material"))

	var styled: Material = profile.call("get_surface_material", slot_id) as Material
	if styled != null:
		csg.set("material", styled)
	else:
		csg.set("material", csg.get_meta("_style_orig_material"))


func _apply_to_mesh_instance(mi: MeshInstance3D, profile: Resource) -> void:
	var base_mat: Material = mi.material_override
	if base_mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		base_mat = mi.mesh.surface_get_material(0)

	var slot_id: String = _resolve_node_slot_id(mi, base_mat)
	if slot_id.is_empty():
		return
	if not mi.has_meta("_style_orig_override"):
		mi.set_meta("_style_orig_override", mi.material_override)

	var styled: Material = profile.call("get_surface_material", slot_id) as Material
	if styled != null:
		mi.material_override = styled
	else:
		mi.material_override = mi.get_meta("_style_orig_override") as Material


func _apply_to_gridmap(gm: GridMap, profile: Resource) -> void:
	var lib: MeshLibrary = gm.mesh_library
	if lib == null:
		return

	var orig_map: Dictionary = {}
	if lib.has_meta("_style_orig_items"):
		orig_map = lib.get_meta("_style_orig_items") as Dictionary
	else:
		lib.set_meta("_style_orig_items", orig_map)

	for item_id: int in lib.get_item_list():
		var mesh: Mesh = lib.get_item_mesh(item_id)
		if mesh == null:
			continue

		var slot_id: String = ""
		var orig_mat: Material = null
		if orig_map.has(item_id):
			var cached: Dictionary = orig_map[item_id] as Dictionary
			slot_id = str(cached.get("slot_id", ""))
			orig_mat = cached.get("orig_mat") as Material
		else:
			orig_mat = _get_mesh_primary_material(mesh)
			slot_id = _extract_slot_id_from_material(orig_mat)
			if slot_id.is_empty():
				continue
			orig_map[item_id] = {
				"slot_id": slot_id,
				"orig_mat": orig_mat,
			}

		if slot_id.is_empty():
			continue

		var styled: Material = profile.call("get_surface_material", slot_id) as Material
		_set_mesh_primary_material(mesh, styled if styled != null else orig_mat)


func _get_mesh_primary_material(mesh: Mesh) -> Material:
	if mesh is PrimitiveMesh:
		return (mesh as PrimitiveMesh).material
	if mesh.get_surface_count() > 0:
		return mesh.surface_get_material(0)
	return null


func _set_mesh_primary_material(mesh: Mesh, mat: Material) -> void:
	if mesh is PrimitiveMesh:
		(mesh as PrimitiveMesh).material = mat
	elif mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat)


func _resolve_node_slot_id(node: Node, current_mat: Material) -> String:
	if node.has_meta("style_slot"):
		return str(node.get_meta("style_slot"))
	if node.has_meta("_style_slot_cached"):
		return str(node.get_meta("_style_slot_cached"))
	var extracted: String = _extract_slot_id_from_material(current_mat)
	if not extracted.is_empty():
		node.set_meta("_style_slot_cached", extracted)
	return extracted


func _extract_slot_id_from_material(mat: Material) -> String:
	if mat == null:
		return ""
	if mat.resource_name.begins_with("slot:"):
		return mat.resource_name.substr(5)
	if mat.resource_path.begins_with(SLOT_DIR_PREFIX):
		return mat.resource_path.get_file().get_basename()
	return ""


func _apply_environment_and_lights(scene_root: Node, profile: Resource) -> void:
	var use_env: bool = bool(profile.get("use_environment_overrides"))
	var env_nodes: Array[Node] = scene_root.find_children("*", "WorldEnvironment", true, false)
	for node: Node in env_nodes:
		var we: WorldEnvironment = node as WorldEnvironment
		if we == null or we.environment == null:
			continue
		var env: Environment = we.environment
		if not we.has_meta("_style_orig_env"):
			we.set_meta("_style_orig_env", {
				"background_color": env.background_color,
				"ambient_light_color": env.ambient_light_color,
				"ambient_light_energy": env.ambient_light_energy,
				"fog_enabled": env.fog_enabled,
				"fog_light_color": env.fog_light_color,
				"fog_density": env.fog_density,
				"glow_enabled": env.glow_enabled,
				"glow_intensity": env.glow_intensity,
				"ssao_enabled": env.ssao_enabled,
				"ssao_radius": env.ssao_radius,
				"ssao_intensity": env.ssao_intensity,
			})
		if use_env:
			env.background_color = profile.get("background_color") as Color
			env.ambient_light_color = profile.get("ambient_light_color") as Color
			env.ambient_light_energy = float(profile.get("ambient_light_energy"))
			env.fog_enabled = bool(profile.get("fog_enabled"))
			env.fog_light_color = profile.get("fog_light_color") as Color
			env.fog_density = float(profile.get("fog_density"))
			env.glow_enabled = bool(profile.get("glow_enabled"))
			env.glow_intensity = float(profile.get("glow_intensity"))
			env.ssao_enabled = bool(profile.get("ssao_enabled"))
			env.ssao_radius = float(profile.get("ssao_radius"))
			env.ssao_intensity = float(profile.get("ssao_intensity"))
		else:
			var orig: Dictionary = we.get_meta("_style_orig_env") as Dictionary
			env.background_color = orig["background_color"] as Color
			env.ambient_light_color = orig["ambient_light_color"] as Color
			env.ambient_light_energy = float(orig["ambient_light_energy"])
			env.fog_enabled = bool(orig["fog_enabled"])
			env.fog_light_color = orig["fog_light_color"] as Color
			env.fog_density = float(orig["fog_density"])
			env.glow_enabled = bool(orig["glow_enabled"])
			env.glow_intensity = float(orig["glow_intensity"])
			env.ssao_enabled = bool(orig["ssao_enabled"])
			env.ssao_radius = float(orig["ssao_radius"])
			env.ssao_intensity = float(orig["ssao_intensity"])

	var light_nodes: Array[Node] = scene_root.find_children("*", "DirectionalLight3D", true, false)
	for lnode: Node in light_nodes:
		var dl: DirectionalLight3D = lnode as DirectionalLight3D
		if dl == null:
			continue
		if not dl.has_meta("_style_orig_light"):
			dl.set_meta("_style_orig_light", {
				"light_color": dl.light_color,
				"light_energy": dl.light_energy,
			})
		if use_env:
			dl.light_color = profile.get("directional_light_color") as Color
			dl.light_energy = float(profile.get("directional_light_energy"))
		else:
			var orig_l: Dictionary = dl.get_meta("_style_orig_light") as Dictionary
			dl.light_color = orig_l["light_color"] as Color
			dl.light_energy = float(orig_l["light_energy"])


func _refresh_all_entity_materials(profile: Resource) -> void:
	var alive: Array[Dictionary] = []
	for entry: Dictionary in _entity_materials:
		var wr: WeakRef = entry["ref"] as WeakRef
		var ref_obj: Variant = wr.get_ref()
		if ref_obj is StandardMaterial3D:
			var mat: StandardMaterial3D = ref_obj as StandardMaterial3D
			_decorate_entity_material(mat, str(entry["kind"]), profile)
			alive.append(entry)
	_entity_materials = alive


func _decorate_entity_material(mat: StandardMaterial3D, surface_kind: String, profile: Resource) -> void:
	if mat == null:
		return
	if profile == null:
		mat.albedo_texture = null
		mat.next_pass = null
		return

	var tex: Texture2D = profile.call("get_entity_texture", surface_kind) as Texture2D
	mat.albedo_texture = tex
	if tex != null:
		var use_nearest: bool = bool(profile.get("entity_texture_nearest"))
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS if use_nearest else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mat.uv1_triplanar = bool(profile.get("entity_texture_triplanar"))
		var sc: float = maxf(0.1, float(profile.get("entity_texture_scale")))
		mat.uv1_scale = Vector3(sc, sc, sc)
	else:
		mat.uv1_triplanar = false
		mat.uv1_scale = Vector3.ONE
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	mat.next_pass = profile.get("entity_next_pass") as Material
