class_name ModularArmorBuilder
extends RefCounted

## Gestisce tutti i pezzi di armatura modulari agganciati via BoneAttachment3D
## allo Skeleton3D del player (Quaternius UAL).
## Supporta tutti i 9 pezzi del catalogo ArmorPieceData con silhouette scolpite
## (cilindri rastremati, sfere/cupole, prismi, mantello animato a 3 segmenti)
## e materiali PBR + texture PSX (armor / cloth / leather).

const ArmorPieceDataScript = preload("res://resources/armor/armor_piece_data.gd")

var _skeleton: Skeleton3D
var _mounts: Dictionary = {} # key -> BoneAttachment3D

var _accent_mats: Dictionary = {} # slot -> StandardMaterial3D
var _leather_mat: StandardMaterial3D
var _metal_trim_mat: StandardMaterial3D
var _dark_slit_mat: StandardMaterial3D
var _ember_visor_mat: StandardMaterial3D
var _hair_mat: StandardMaterial3D
var _linen_mat: StandardMaterial3D
var _chainmail_mat: StandardMaterial3D
var _skin_detail_mat: StandardMaterial3D
var _eye_white_mat: StandardMaterial3D

var _cape_segs: Array[Node3D] = []
var _cape_pitch: float = 0.18
var _cape_time: float = 0.0
var _last_equipped: Dictionary = {}


func setup(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	_mounts.clear()
	_cape_segs.clear()

	_leather_mat = _make_styled_mat(Color(0.24, 0.17, 0.13), 0.08, 0.80, "leather")
	_metal_trim_mat = _make_styled_mat(Color(0.58, 0.60, 0.66), 0.72, 0.36, "armor")
	_hair_mat = _make_styled_mat(Color(0.16, 0.12, 0.10), 0.04, 0.88, "cloth")
	_linen_mat = _make_styled_mat(Color(0.24, 0.21, 0.18), 0.02, 0.90, "cloth")
	_chainmail_mat = _make_styled_mat(Color(0.42, 0.41, 0.40), 0.36, 0.60, "chainmail")
	_skin_detail_mat = _make_styled_mat(Color(0.72, 0.55, 0.44), 0.0, 0.80, "skin")
	_eye_white_mat = StandardMaterial3D.new()
	_eye_white_mat.albedo_color = Color(0.88, 0.86, 0.82)
	_eye_white_mat.roughness = 0.40
	_dark_slit_mat = StandardMaterial3D.new()
	_dark_slit_mat.albedo_color = Color(0.03, 0.03, 0.04)
	_dark_slit_mat.roughness = 0.96
	_dark_slit_mat.metallic = 0.0

	for slot: String in ["head", "chest", "shoulders", "legs"]:
		_accent_mats[slot] = _make_styled_mat(Color(0.62, 0.18, 0.16), 0.18, 0.72, "cloth")

	if _skeleton == null:
		return

	_create_mount("head", "Head", "ArmorHead")
	_create_mount("chest", "spine_03", "ArmorChest")
	_create_mount("waist", "pelvis", "ArmorWaist")
	_create_mount("breeches", "pelvis", "ArmorBreeches")
	_create_mount("shoulder_l", "upperarm_l", "ArmorShoulderL")
	_create_mount("shoulder_r", "upperarm_r", "ArmorShoulderR")
	_create_mount("upper_sleeve_l", "upperarm_l", "ArmorUpperSleeveL")
	_create_mount("upper_sleeve_r", "upperarm_r", "ArmorUpperSleeveR")
	_create_mount("forearm_l", "lowerarm_l", "ArmorForearmL")
	_create_mount("forearm_r", "lowerarm_r", "ArmorForearmR")
	_create_mount("cape", "spine_03", "ArmorCapeRoot")
	_create_mount("thigh_l", "thigh_l", "ArmorThighL")
	_create_mount("thigh_r", "thigh_r", "ArmorThighR")
	_create_mount("calf_l", "calf_l", "ArmorCalfL")
	_create_mount("calf_r", "calf_r", "ArmorCalfR")
	_create_mount("foot_l", "foot_l", "ArmorFootL")
	_create_mount("foot_r", "foot_r", "ArmorFootR")


func get_all_materials() -> Array[StandardMaterial3D]:
	var out: Array[StandardMaterial3D] = []
	for base_m: StandardMaterial3D in [_leather_mat, _metal_trim_mat, _hair_mat, _linen_mat, _chainmail_mat, _skin_detail_mat]:
		if base_m != null:
			out.append(base_m)
	for slot: String in _accent_mats.keys():
		var m: StandardMaterial3D = _accent_mats[slot] as StandardMaterial3D
		if m != null:
			out.append(m)
	return out


func has_back_bulk() -> bool:
	var cid: String = str(_last_equipped.get("chest", ""))
	var sid: String = str(_last_equipped.get("shoulders", ""))
	return (not cid.is_empty()) or (sid == "ashen_shoulders")


func rebuild_all(equipped_armor: Dictionary, materials: Dictionary) -> void:
	if _skeleton == null:
		return
	_last_equipped = equipped_armor.duplicate()
	var catalog: Dictionary = ArmorPieceDataScript.get_catalog()

	_rebuild_head(str(equipped_armor.get("head", "")), catalog, materials.get("head") as StandardMaterial3D)
	_rebuild_chest(str(equipped_armor.get("chest", "")), catalog, materials.get("chest") as StandardMaterial3D)
	_rebuild_shoulders(str(equipped_armor.get("shoulders", "")), catalog, materials.get("shoulders") as StandardMaterial3D)
	_rebuild_legs(str(equipped_armor.get("legs", "")), catalog, materials.get("legs") as StandardMaterial3D)


## Costruisce un set completo scolpito per nemici ("hollow") o NPC ("robed").
func build_archetype_preset(archetype: String, config: Dictionary) -> void:
	if _skeleton == null:
		return
	for k: String in _mounts.keys():
		_clear_mount(k)
	_cape_segs.clear()

	var body_mat: StandardMaterial3D = config.get("torso_mat") as StandardMaterial3D
	var acc_mat: StandardMaterial3D = config.get("accent_mat") as StandardMaterial3D
	var is_merchant: bool = bool(config.get("is_merchant", false))

	if body_mat == null:
		body_mat = _make_styled_mat(Color(0.24, 0.22, 0.25), 0.55, 0.58, "armor" if archetype == "hollow" else "cloth")
	if acc_mat == null:
		acc_mat = _make_styled_mat(Color(0.64, 0.16, 0.14), 0.15, 0.78, "cloth")

	match archetype:
		"hollow":
			_last_equipped = {"chest": "hollow_chest", "shoulders": "hollow_shoulders"}
			_build_hollow_preset(body_mat, acc_mat)
		"robed":
			_last_equipped = {"chest": "robed_chest", "shoulders": "robed_shoulders" if not is_merchant else ""}
			_build_robed_preset(body_mat, acc_mat, is_merchant)


func _build_hollow_preset(armor_mat: StandardMaterial3D, accent_mat: StandardMaterial3D) -> void:
	_ember_visor_mat = StandardMaterial3D.new()
	_ember_visor_mat.albedo_color = Color(1.0, 0.36, 0.10)
	_ember_visor_mat.emission_enabled = true
	_ember_visor_mat.emission = Color(1.0, 0.32, 0.08)
	_ember_visor_mat.emission_energy_multiplier = 3.2
	_ember_visor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ember_visor_mat.set_meta("keep_emission", true)

	# 1) Grande elmo oscuro con fessura di brace infuocata, cresta e corna curve
	var h: Node3D = _mounts.get("head") as Node3D
	if h != null:
		h.add_child(_make_cyl("HollowHelm", 0.132, 0.150, 0.23, 10, Vector3(0.0, 0.115, 0.0), Vector3.ZERO, armor_mat))
		h.add_child(_make_sphere("HollowDome", 0.138, Vector3(0.98, 0.92, 1.08), Vector3(0.0, 0.215, -0.005), armor_mat))
		h.add_child(_make_cyl("HollowNeck", 0.140, 0.180, 0.095, 10, Vector3(0.0, 0.015, -0.025), Vector3(-0.20, 0.0, 0.0), armor_mat))
		h.add_child(_make_box("HollowFacePlate", Vector3(0.165, 0.135, 0.06), Vector3(0.0, 0.105, 0.118), Vector3(0.10, 0.0, 0.0), _metal_trim_mat))
		h.add_child(_make_box("HollowEyeSlit", Vector3(0.178, 0.032, 0.045), Vector3(0.0, 0.145, 0.130), Vector3.ZERO, _ember_visor_mat))
		h.add_child(_make_box("HollowCrest", Vector3(0.038, 0.095, 0.25), Vector3(0.0, 0.305, -0.02), Vector3(-0.14, 0.0, 0.0), accent_mat))
		for side: float in [-1.0, 1.0]:
			h.add_child(_make_cyl("HollowHorn_" + ("L" if side > 0.0 else "R"), 0.008, 0.030, 0.18, 6, Vector3(side * 0.145, 0.255, 0.015), Vector3(-0.28, 0.0, side * -0.78), _metal_trim_mat))

	# 2) Corazza pesante scura + gorgiera + fascia addominale + tabarro lacero cremisi
	var c: Node3D = _mounts.get("chest") as Node3D
	var w: Node3D = _mounts.get("waist") as Node3D
	if c != null:
		c.add_child(_make_cyl("HollowCuirass", 0.212, 0.172, 0.44, 12, Vector3(0.0, -0.02, 0.0), Vector3.ZERO, armor_mat, Vector3(1.18, 1.0, 0.84)))
		c.add_child(_make_sphere("HollowBreast", 0.176, Vector3(1.10, 0.94, 0.58), Vector3(0.0, 0.07, 0.092), armor_mat))
		c.add_child(_make_sphere("HollowBack", 0.165, Vector3(1.06, 0.92, 0.46), Vector3(0.0, 0.065, -0.100), armor_mat))
		c.add_child(_make_cyl("HollowGorget", 0.135, 0.180, 0.095, 10, Vector3(0.0, 0.195, 0.0), Vector3.ZERO, _metal_trim_mat, Vector3(1.12, 1.0, 0.94)))
		c.add_child(_make_box("HollowSurcoat", Vector3(0.115, 0.30, 0.034), Vector3(0.0, 0.01, 0.174), Vector3.ZERO, accent_mat))
	if w != null:
		w.add_child(_make_cyl("HollowAb", 0.175, 0.184, 0.145, 12, Vector3(0.0, 0.145, -0.004), Vector3.ZERO, armor_mat, Vector3(1.14, 1.0, 0.82)))
		w.add_child(_make_cyl("HollowBelt", 0.192, 0.194, 0.078, 12, Vector3(0.0, 0.08, -0.005), Vector3.ZERO, _leather_mat, Vector3(1.16, 1.0, 0.84)))
		w.add_child(_make_box("HollowBuckle", Vector3(0.08, 0.074, 0.038), Vector3(0.0, 0.08, 0.158), Vector3.ZERO, accent_mat))
		w.add_child(_make_box("HollowFauldL", Vector3(0.105, 0.20, 0.23), Vector3(0.195, -0.03, 0.0), Vector3(0.0, 0.0, 0.16), armor_mat))
		w.add_child(_make_box("HollowFauldR", Vector3(0.105, 0.20, 0.23), Vector3(-0.195, -0.03, 0.0), Vector3(0.0, 0.0, -0.16), armor_mat))
		w.add_child(_make_box("HollowTabardF", Vector3(0.18, 0.38, 0.028), Vector3(0.0, -0.12, 0.155), Vector3(-0.08, 0.0, 0.0), accent_mat))
		w.add_child(_make_box("HollowTabardB", Vector3(0.20, 0.40, 0.028), Vector3(0.0, -0.13, -0.160), Vector3(0.10, 0.0, 0.0), accent_mat))

	# 3) Spallacci pesanti con creste metalliche + mantello cremisi lacero a 3 segmenti
	var sh_l: Node3D = _mounts.get("shoulder_l") as Node3D
	var sh_r: Node3D = _mounts.get("shoulder_r") as Node3D
	if sh_l != null:
		_build_pauldron(sh_l, -1.0, armor_mat, accent_mat)
		sh_l.add_child(_make_cyl("HollowSpikeL", 0.010, 0.036, 0.15, 6, Vector3(-0.15, 0.01, 0.0), Vector3(0.0, 0.0, 1.38), _metal_trim_mat))
	if sh_r != null:
		_build_pauldron(sh_r, 1.0, armor_mat, accent_mat)
		sh_r.add_child(_make_cyl("HollowSpikeR", 0.010, 0.036, 0.15, 6, Vector3(0.15, 0.01, 0.0), Vector3(0.0, 0.0, -1.38), _metal_trim_mat))

	var cape_root: Node3D = _mounts.get("cape") as Node3D
	if cape_root != null:
		_build_flowing_cape(cape_root, accent_mat, armor_mat, 0.38, 0.90)

	# 4) Gambe pesanti corazzate
	for th_key: String in ["thigh_l", "thigh_r"]:
		var th: Node3D = _mounts.get(th_key) as Node3D
		if th != null:
			th.add_child(_make_cyl("HollowCuisse", 0.100, 0.082, 0.28, 8, Vector3(0.0, 0.19, 0.0), Vector3.ZERO, armor_mat, Vector3(1.02, 1.0, 1.08)))
	for ca_key: String in ["calf_l", "calf_r"]:
		var ca: Node3D = _mounts.get(ca_key) as Node3D
		if ca != null:
			ca.add_child(_make_sphere("HollowPoleyn", 0.084, Vector3(0.98, 1.15, 0.88), Vector3(0.0, 0.01, -0.056), _metal_trim_mat))
			ca.add_child(_make_cyl("HollowGreave", 0.082, 0.062, 0.32, 8, Vector3(0.0, 0.21, 0.004), Vector3.ZERO, armor_mat, Vector3(0.98, 1.0, 1.12)))
	for ft_key: String in ["foot_l", "foot_r"]:
		var ft: Node3D = _mounts.get(ft_key) as Node3D
		if ft != null:
			ft.add_child(_make_sphere("HollowSabaton", 0.070, Vector3(0.95, 1.50, 0.74), Vector3(0.0, 0.095, -0.018), armor_mat))


func _build_robed_preset(robe_mat: StandardMaterial3D, accent_mat: StandardMaterial3D, is_merchant: bool) -> void:
	# 1) Cappuccio da pellegrino / mercante con coda drappeggiata e volto in ombra
	var h: Node3D = _mounts.get("head") as Node3D
	if h != null:
		h.add_child(_make_sphere("RobeHoodDome", 0.162, Vector3(1.05, 1.06, 1.12), Vector3(0.0, 0.145, -0.015), robe_mat))
		h.add_child(_make_cyl("RobeHoodCollar", 0.155, 0.220, 0.125, 10, Vector3(0.0, 0.015, -0.010), Vector3.ZERO, robe_mat))
		h.add_child(_make_cyl("RobeHoodTail", 0.122, 0.026, 0.27, 8, Vector3(0.0, 0.092, -0.175), Vector3(0.96, 0.0, 0.0), robe_mat))
		h.add_child(_make_sphere("RobeShadowFace", 0.118, Vector3(0.95, 1.05, 0.65), Vector3(0.0, 0.125, 0.095), _dark_slit_mat))
		h.add_child(_make_box("RobeHoodTrimT", Vector3(0.24, 0.026, 0.062), Vector3(0.0, 0.23, 0.105), Vector3(0.18, 0.0, 0.0), accent_mat))
		h.add_child(_make_box("RobeHoodTrimL", Vector3(0.028, 0.20, 0.055), Vector3(0.115, 0.13, 0.105), Vector3(0.0, 0.0, -0.10), accent_mat))
		h.add_child(_make_box("RobeHoodTrimR", Vector3(0.028, 0.20, 0.055), Vector3(-0.115, 0.13, 0.105), Vector3(0.0, 0.0, 0.10), accent_mat))

	# 2) Tunica lunga, stola frontale e gonna divisa fronte/retro per camminare pulito
	var c: Node3D = _mounts.get("chest") as Node3D
	var w: Node3D = _mounts.get("waist") as Node3D
	if c != null:
		c.add_child(_make_cyl("RobeCoat", 0.204, 0.180, 0.44, 12, Vector3(0.0, -0.025, 0.0), Vector3.ZERO, robe_mat, Vector3(1.16, 1.0, 0.88)))
		c.add_child(_make_box("RobeStoleV", Vector3(0.060, 0.40, 0.030), Vector3(0.0, -0.01, 0.162), Vector3.ZERO, accent_mat))
		c.add_child(_make_cyl("RobeMantle", 0.165, 0.265, 0.145, 12, Vector3(0.0, 0.135, -0.006), Vector3.ZERO, accent_mat if is_merchant else robe_mat, Vector3(1.18, 1.0, 0.90)))
	if w != null:
		w.add_child(_make_cyl("RobeWaistWrap", 0.178, 0.194, 0.15, 12, Vector3(0.0, 0.14, -0.004), Vector3.ZERO, robe_mat, Vector3(1.14, 1.0, 0.86)))
		w.add_child(_make_cyl("RobeBelt", 0.192, 0.198, 0.082, 12, Vector3(0.0, 0.075, -0.005), Vector3.ZERO, _leather_mat, Vector3(1.16, 1.0, 0.88)))
		w.add_child(_make_box("RobeBuckle", Vector3(0.072, 0.068, 0.032), Vector3(0.0, 0.075, 0.165), Vector3.ZERO, accent_mat))
		w.add_child(_make_cyl("RobeSkirt", 0.200, 0.295, 0.62, 12, Vector3(0.0, -0.24, -0.006), Vector3.ZERO, robe_mat, Vector3(1.12, 1.0, 0.92)))
		w.add_child(_make_cyl("RobeSkirtTrim", 0.292, 0.302, 0.055, 12, Vector3(0.0, -0.535, -0.006), Vector3.ZERO, accent_mat, Vector3(1.12, 1.0, 0.92)))

	# 3) Drappi sulle spalle + mantello fluido per Elena (Aldric porta lo zaino!)
	var sh_l: Node3D = _mounts.get("shoulder_l") as Node3D
	var sh_r: Node3D = _mounts.get("shoulder_r") as Node3D
	if sh_l != null:
		sh_l.add_child(_make_sphere("RobeDrapeL", 0.118, Vector3(0.76, 1.24, 1.08), Vector3(-0.048, 0.035, 0.0), accent_mat if is_merchant else robe_mat))
	if sh_r != null:
		sh_r.add_child(_make_sphere("RobeDrapeR", 0.118, Vector3(0.76, 1.24, 1.08), Vector3(0.048, 0.035, 0.0), accent_mat if is_merchant else robe_mat))

	var cape_root: Node3D = _mounts.get("cape") as Node3D
	if cape_root != null and not is_merchant:
		_build_flowing_cape(cape_root, robe_mat, accent_mat, 0.40, 0.92)

	# 4) Stivali da viaggio
	for ft_key: String in ["foot_l", "foot_r"]:
		var ft: Node3D = _mounts.get(ft_key) as Node3D
		if ft != null:
			ft.add_child(_make_sphere("RobeBoot", 0.068, Vector3(0.96, 1.48, 0.78), Vector3(0.0, 0.092, -0.016), _leather_mat))


func _build_flowing_cape(cape_root: Node3D, primary_mat: StandardMaterial3D, trim_mat: StandardMaterial3D, base_w: float, total_len: float) -> void:
	var anchor: Node3D = Node3D.new()
	anchor.name = "CapeAnchor"
	anchor.position = Vector3(0.0, 0.155, -0.158)
	cape_root.add_child(anchor)

	var h0: float = total_len * 0.31
	var h1: float = total_len * 0.35
	var h2: float = total_len * 0.38

	var seg0: Node3D = Node3D.new()
	seg0.name = "CapeSeg0"
	anchor.add_child(seg0)
	seg0.add_child(_make_box("CapePanel0", Vector3(base_w, h0, 0.026), Vector3(0.0, -h0 * 0.47, 0.0), Vector3.ZERO, primary_mat))
	seg0.add_child(_make_box("CapeStripe0", Vector3(0.06, h0, 0.030), Vector3(0.0, -h0 * 0.47, -0.004), Vector3.ZERO, trim_mat))

	var seg1: Node3D = Node3D.new()
	seg1.name = "CapeSeg1"
	seg1.position = Vector3(0.0, -h0 * 0.88, 0.0)
	seg0.add_child(seg1)
	seg1.add_child(_make_box("CapePanel1", Vector3(base_w + 0.03, h1, 0.024), Vector3(0.0, -h1 * 0.47, 0.0), Vector3.ZERO, primary_mat))
	seg1.add_child(_make_box("CapeStripe1", Vector3(0.065, h1, 0.028), Vector3(0.0, -h1 * 0.47, -0.004), Vector3.ZERO, trim_mat))

	var seg2: Node3D = Node3D.new()
	seg2.name = "CapeSeg2"
	seg2.position = Vector3(0.0, -h1 * 0.88, 0.0)
	seg1.add_child(seg2)
	seg2.add_child(_make_box("CapePanel2", Vector3(base_w + 0.06, h2, 0.022), Vector3(0.0, -h2 * 0.48, 0.0), Vector3.ZERO, primary_mat))
	seg2.add_child(_make_box("CapeStripe2", Vector3(0.068, h2 * 0.90, 0.026), Vector3(0.0, -h2 * 0.45, -0.004), Vector3.ZERO, trim_mat))
	seg2.add_child(_make_box("CapeHem2", Vector3(base_w + 0.065, 0.055, 0.028), Vector3(0.0, -h2 * 0.93, -0.002), Vector3.ZERO, trim_mat))

	_cape_segs = [seg0, seg1, seg2]


func update_secondary_motion(delta: float, motion: Dictionary) -> void:
	if _cape_segs.is_empty():
		return
	_cape_time += delta
	var speed_ratio: float = clampf(float(motion.get("speed_ratio", 0.0)), 0.0, 1.45)
	var vel_y: float = float(motion.get("vel_y", 0.0))
	var state: String = str(motion.get("state", "locomotion"))
	var is_sprinting: bool = bool(motion.get("is_sprinting", false))

	var target_pitch: float = 0.16 + speed_ratio * 0.28
	if is_sprinting:
		target_pitch += 0.22
	if state == "airborne":
		target_pitch += clampf(-vel_y * 0.06, -0.10, 0.55)
	elif state == "roll":
		target_pitch += 0.50
	elif state == "attack":
		target_pitch += 0.22

	_cape_pitch = lerpf(_cape_pitch, clampf(target_pitch, 0.12, 1.05), clampf(8.0 * delta, 0.0, 1.0))

	var wind_a: float = sin(_cape_time * (3.2 + speed_ratio * 4.5)) * (0.035 + speed_ratio * 0.055)
	var wind_b: float = sin(_cape_time * (4.1 + speed_ratio * 5.2) - 0.8) * (0.045 + speed_ratio * 0.075)
	var sway_z: float = cos(_cape_time * (2.2 + speed_ratio * 3.0)) * (0.025 + speed_ratio * 0.035)

	if _cape_segs.size() >= 1 and is_instance_valid(_cape_segs[0]):
		_cape_segs[0].rotation = Vector3(_cape_pitch * 0.55 + wind_a * 0.5, 0.0, sway_z * 0.4)
	if _cape_segs.size() >= 2 and is_instance_valid(_cape_segs[1]):
		_cape_segs[1].rotation = Vector3(_cape_pitch * 0.45 + wind_a, 0.0, sway_z * 0.7)
	if _cape_segs.size() >= 3 and is_instance_valid(_cape_segs[2]):
		_cape_segs[2].rotation = Vector3(_cape_pitch * 0.30 + wind_b, 0.0, sway_z)


# ------------------------------------------------------------------------------
# HEAD (bone Head: +Y = UP, +Z = FORWARD, +X = LEFT)
# ------------------------------------------------------------------------------
func _rebuild_head(armor_id: String, catalog: Dictionary, primary_mat: StandardMaterial3D) -> void:
	var root: Node3D = _clear_mount("head")
	if root == null:
		return
	if armor_id.is_empty() or not catalog.has(armor_id):
		_build_bare_head_face_and_hair(root)
		return

	var info: Dictionary = catalog[armor_id]
	var accent_mat: StandardMaterial3D = _accent_mats["head"] as StandardMaterial3D
	var acc_col: Color = info["accent_color"] as Color
	accent_mat.albedo_color = acc_col

	match armor_id:
		"starter_helm":
			_configure_slot_mat(primary_mat, info["primary_color"] as Color, 0.68, 0.38, "armor")
			_configure_slot_mat(accent_mat, acc_col, 0.52, 0.45, "armor")
			# Calotta tondeggiante + cilindro barbuta + para-nuca svasato + visiera
			root.add_child(_make_cyl("HelmBody", 0.128, 0.140, 0.195, 10, Vector3(0.0, 0.105, -0.002), Vector3.ZERO, primary_mat))
			root.add_child(_make_sphere("HelmDome", 0.132, Vector3(1.0, 0.88, 1.05), Vector3(0.0, 0.188, -0.005), primary_mat))
			# Para-nuca posteriore (-Z)
			root.add_child(_make_cyl("HelmNeckGuard", 0.136, 0.170, 0.088, 10, Vector3(0.0, 0.020, -0.032), Vector3(-0.22, 0.0, 0.0), primary_mat))
			# Visiera / sopracciglio frontale (+Z)
			root.add_child(_make_box("BrowRidge", Vector3(0.185, 0.030, 0.056), Vector3(0.0, 0.155, 0.118), Vector3(0.14, 0.0, 0.0), _metal_trim_mat))
			# Fessura occhi scura
			root.add_child(_make_box("EyeSlit", Vector3(0.172, 0.034, 0.038), Vector3(0.0, 0.120, 0.118), Vector3.ZERO, _dark_slit_mat))
			# Barra nasale + cresta cremisi
			root.add_child(_make_box("NasalBar", Vector3(0.026, 0.115, 0.032), Vector3(0.0, 0.108, 0.132), Vector3.ZERO, accent_mat))
			root.add_child(_make_box("CrownStripe", Vector3(0.034, 0.044, 0.25), Vector3(0.0, 0.292, -0.01), Vector3(-0.08, 0.0, 0.0), accent_mat))

		"ashen_helm":
			_configure_slot_mat(primary_mat, info["primary_color"] as Color, 0.05, 0.88, "cloth")
			_configure_slot_mat(accent_mat, acc_col, 0.35, 0.58, "cloth")
			# Cappuccio avvolgente con coda posteriore e bordino dorato
			root.add_child(_make_sphere("HoodDome", 0.160, Vector3(1.04, 1.06, 1.12), Vector3(0.0, 0.145, -0.015), primary_mat))
			root.add_child(_make_cyl("HoodCollar", 0.155, 0.215, 0.12, 10, Vector3(0.0, 0.015, -0.010), Vector3.ZERO, primary_mat))
			# Piegatura punta posteriore del cappuccio (punta stretta drappeggiata in basso-dietro: -Y -> -Z,-Y)
			root.add_child(_make_cyl("HoodCowlTip", 0.125, 0.024, 0.28, 8, Vector3(0.0, 0.095, -0.175), Vector3(0.96, 0.0, 0.0), primary_mat))
			# Maschera d'ombra interna frontale (+Z)
			root.add_child(_make_sphere("HoodShadowFace", 0.118, Vector3(0.95, 1.05, 0.65), Vector3(0.0, 0.125, 0.095), _dark_slit_mat))
			# Bordo dorato attorno al volto
			root.add_child(_make_box("HoodTrimTop", Vector3(0.24, 0.026, 0.065), Vector3(0.0, 0.23, 0.105), Vector3(0.18, 0.0, 0.0), accent_mat))
			root.add_child(_make_box("HoodTrimL", Vector3(0.030, 0.20, 0.055), Vector3(0.115, 0.13, 0.105), Vector3(0.0, 0.0, -0.10), accent_mat))
			root.add_child(_make_box("HoodTrimR", Vector3(0.030, 0.20, 0.055), Vector3(-0.115, 0.13, 0.105), Vector3(0.0, 0.0, 0.10), accent_mat))

		"knight_helm":
			_configure_slot_mat(primary_mat, info["primary_color"] as Color, 0.78, 0.30, "armor")
			_configure_slot_mat(accent_mat, acc_col, 0.18, 0.72, "cloth")
			# Elmo chiuso armet con visiera a becco e pennacchio
			root.add_child(_make_sphere("ArmetCranium", 0.146, Vector3(0.98, 1.06, 1.12), Vector3(0.0, 0.155, -0.008), primary_mat))
			root.add_child(_make_cyl("ArmetBevor", 0.138, 0.165, 0.12, 10, Vector3(0.0, 0.04, 0.005), Vector3.ZERO, primary_mat))
			# Visiera appuntita proiettata in avanti (+Z)
			var visor_l: MeshInstance3D = _make_box("VisorBeak", Vector3(0.185, 0.088, 0.115), Vector3(0.0, 0.122, 0.135), Vector3(0.16, 0.0, 0.0), primary_mat)
			root.add_child(visor_l)
			root.add_child(_make_box("VisorRidge", Vector3(0.026, 0.12, 0.135), Vector3(0.0, 0.125, 0.150), Vector3(0.16, 0.0, 0.0), _metal_trim_mat))
			root.add_child(_make_box("ArmetEyeSlit", Vector3(0.175, 0.024, 0.03), Vector3(0.0, 0.142, 0.180), Vector3.ZERO, _dark_slit_mat))
			# Pennacchio alto ricurvo all'indietro
			root.add_child(_make_box("CrestBase", Vector3(0.042, 0.06, 0.16), Vector3(0.0, 0.30, -0.02), Vector3(-0.18, 0.0, 0.0), _metal_trim_mat))
			root.add_child(_make_sphere("PlumeTop", 0.085, Vector3(0.38, 0.95, 1.85), Vector3(0.0, 0.365, -0.10), accent_mat))
			root.add_child(_make_sphere("PlumeTail", 0.068, Vector3(0.34, 1.35, 1.05), Vector3(0.0, 0.28, -0.24), accent_mat))


func _build_bare_head_face_and_hair(root: Node3D) -> void:
	# Viso umano (bone Head: +Y = SU, +Z = AVANTI, +X = SX)
	for side: float in [-1.0, 1.0]:
		var sx: String = "L" if side > 0.0 else "R"
		root.add_child(_make_sphere("EyeWhite_" + sx, 0.011, Vector3(1.15, 0.72, 0.55), Vector3(side * 0.036, 0.138, 0.099), _eye_white_mat))
		root.add_child(_make_sphere("Pupil_" + sx, 0.006, Vector3(1.0, 1.0, 0.7), Vector3(side * 0.036, 0.138, 0.105), _dark_slit_mat))
		root.add_child(_make_box("Brow_" + sx, Vector3(0.034, 0.010, 0.014), Vector3(side * 0.036, 0.155, 0.100), Vector3(0.0, 0.0, side * -0.10), _hair_mat))

	# Naso + bocca + barba corta aderente al mento
	root.add_child(_make_box("Nose", Vector3(0.020, 0.040, 0.024), Vector3(0.0, 0.114, 0.108), Vector3(-0.18, 0.0, 0.0), _skin_detail_mat))
	root.add_child(_make_box("Mouth", Vector3(0.034, 0.008, 0.012), Vector3(0.0, 0.080, 0.101), Vector3.ZERO, _hair_mat))
	root.add_child(_make_sphere("BeardChin", 0.066, Vector3(0.98, 0.58, 0.85), Vector3(0.0, 0.045, 0.055), _hair_mat))

	# Capelli scolpiti scuri aderenti al cranio (sopra la linea delle sopracciglia)
	root.add_child(_make_sphere("HairCrown", 0.100, Vector3(0.99, 0.74, 1.22), Vector3(0.0, 0.206, -0.016), _hair_mat))
	root.add_child(_make_sphere("HairBack", 0.096, Vector3(1.02, 1.02, 0.72), Vector3(0.0, 0.135, -0.074), _hair_mat))
	for side: float in [-1.0, 1.0]:
		root.add_child(_make_box("HairSide_" + ("L" if side > 0.0 else "R"), Vector3(0.024, 0.105, 0.095), Vector3(side * 0.086, 0.152, -0.025), Vector3(0.0, 0.0, side * 0.04), _hair_mat))


# ------------------------------------------------------------------------------
# CHEST (spine_03: +Y = UP, +Z = FRONT, -Z = BACK) + WAIST (pelvis)
# ------------------------------------------------------------------------------
func _rebuild_chest(armor_id: String, catalog: Dictionary, primary_mat: StandardMaterial3D) -> void:
	var chest_root: Node3D = _clear_mount("chest")
	var waist_root: Node3D = _clear_mount("waist")
	var sl_l: Node3D = _clear_mount("upper_sleeve_l")
	var sl_r: Node3D = _clear_mount("upper_sleeve_r")
	var fa_l: Node3D = _clear_mount("forearm_l")
	var fa_r: Node3D = _clear_mount("forearm_r")
	if chest_root == null or waist_root == null:
		return

	if armor_id.is_empty() or not catalog.has(armor_id):
		# Corpo nudo in pelle: solo cintura essenziale in cuoio sopra le braghe
		waist_root.add_child(_make_cyl("BaseBelt", 0.152, 0.152, 0.050, 10, Vector3(0.0, 0.095, 0.030), Vector3.ZERO, _leather_mat, Vector3(1.06, 1.0, 0.90)))
		waist_root.add_child(_make_box("BaseBuckle", Vector3(0.056, 0.052, 0.026), Vector3(0.0, 0.095, 0.168), Vector3.ZERO, _metal_trim_mat))
		return

	var info: Dictionary = catalog[armor_id]
	var accent_mat: StandardMaterial3D = _accent_mats["chest"] as StandardMaterial3D
	var acc_col: Color = info["accent_color"] as Color

	match armor_id:
		"starter_chest":
			_configure_slot_mat(primary_mat, info["primary_color"] as Color, 0.68, 0.38, "armor")
			_configure_slot_mat(accent_mat, acc_col, 0.08, 0.85, "cloth")
			# Corazza pettorale sagomata rastremata verso la vita (copre bene anche schiena e fascia addominale)
			var cuirass: MeshInstance3D = _make_cyl("Cuirass", 0.204, 0.168, 0.44, 12, Vector3(0.0, -0.025, 0.0), Vector3.ZERO, primary_mat, Vector3(1.18, 1.0, 0.92))
			chest_root.add_child(cuirass)
			# Piastra frontale bombata sullo sterno (+Z)
			chest_root.add_child(_make_sphere("BreastDome", 0.172, Vector3(1.10, 0.96, 0.60), Vector3(0.0, 0.065, 0.088), primary_mat))
			# Piastra dorsale (-Z) leggermente piu' ampia sulle scapole
			chest_root.add_child(_make_sphere("BackPlate", 0.168, Vector3(1.14, 1.04, 0.58), Vector3(0.0, 0.062, -0.106), primary_mat))
			# Gorgiera metallica al collo
			chest_root.add_child(_make_cyl("Gorget", 0.125, 0.165, 0.085, 10, Vector3(0.0, 0.185, 0.002), Vector3.ZERO, _metal_trim_mat, Vector3(1.10, 1.0, 0.92)))
			# Fascia addominale / lame bassa di raccordo tra corazza e cintura
			waist_root.add_child(_make_cyl("AbGuard", 0.168, 0.178, 0.14, 12, Vector3(0.0, 0.145, -0.004), Vector3.ZERO, _metal_trim_mat, Vector3(1.12, 1.0, 0.80)))
			# Cintura di cuoio e fibbia sulla pelvis
			waist_root.add_child(_make_cyl("WaistBelt", 0.184, 0.186, 0.072, 12, Vector3(0.0, 0.08, -0.005), Vector3.ZERO, _leather_mat, Vector3(1.14, 1.0, 0.82)))
			waist_root.add_child(_make_box("WaistBuckle", Vector3(0.075, 0.070, 0.036), Vector3(0.0, 0.08, 0.152), Vector3.ZERO, _metal_trim_mat))
			# Fauld/faldoni laterali in acciaio
			waist_root.add_child(_make_box("FauldL", Vector3(0.095, 0.18, 0.21), Vector3(0.185, -0.02, 0.0), Vector3(0.0, 0.0, 0.16), primary_mat))
			waist_root.add_child(_make_box("FauldR", Vector3(0.095, 0.18, 0.21), Vector3(-0.185, -0.02, 0.0), Vector3(0.0, 0.0, -0.16), primary_mat))
			# Tabarro cremisi fronte/retro
			waist_root.add_child(_make_box("TabardFront", Vector3(0.165, 0.34, 0.028), Vector3(0.0, -0.10, 0.148), Vector3(-0.08, 0.0, 0.0), accent_mat))
			waist_root.add_child(_make_box("TabardBack", Vector3(0.185, 0.36, 0.028), Vector3(0.0, -0.11, -0.152), Vector3(0.10, 0.0, 0.0), accent_mat))
			# Striscia cremisi centrale sul petto
			chest_root.add_child(_make_box("ChestSurcoat", Vector3(0.11, 0.28, 0.032), Vector3(0.0, 0.01, 0.166), Vector3.ZERO, accent_mat))
			# Maniche in cotta di maglia + bracciali/vambrace in acciaio (avvolgono bene senza pelle esposta)
			for sl: Node3D in [sl_l, sl_r]:
				if sl != null:
					sl.add_child(_make_cyl("ChainSleeve", 0.074, 0.064, 0.29, 8, Vector3(0.0, 0.14, 0.0), Vector3.ZERO, _chainmail_mat))
			for fa: Node3D in [fa_l, fa_r]:
				if fa != null:
					fa.add_child(_make_sphere("ElbowMail", 0.070, Vector3(1.0, 1.0, 1.0), Vector3(0.0, 0.01, 0.0), _chainmail_mat))
					fa.add_child(_make_cyl("Vambrace", 0.074, 0.058, 0.27, 8, Vector3(0.0, 0.125, 0.0), Vector3.ZERO, primary_mat))
					fa.add_child(_make_cyl("WristCuff", 0.060, 0.056, 0.045, 8, Vector3(0.0, 0.240, 0.0), Vector3.ZERO, _leather_mat))

		"ashen_chest":
			_configure_slot_mat(primary_mat, info["primary_color"] as Color, 0.06, 0.88, "cloth")
			_configure_slot_mat(accent_mat, acc_col, 0.48, 0.48, "cloth")
			# Veste/giubba del pellegrino in tessuto scuro (raccordata alla fusciacca)
			chest_root.add_child(_make_cyl("PilgrimCoat", 0.200, 0.175, 0.42, 10, Vector3(0.0, -0.02, 0.0), Vector3.ZERO, primary_mat, Vector3(1.16, 1.0, 0.84)))
			# Stola / banda dorata incrociata
			chest_root.add_child(_make_box("GoldStoleV", Vector3(0.055, 0.38, 0.032), Vector3(0.0, 0.00, 0.156), Vector3.ZERO, accent_mat))
			chest_root.add_child(_make_box("GoldStoleH", Vector3(0.28, 0.042, 0.030), Vector3(0.0, 0.10, 0.150), Vector3.ZERO, accent_mat))
			# Collare fasciato
			chest_root.add_child(_make_cyl("PilgrimCollar", 0.135, 0.175, 0.08, 10, Vector3(0.0, 0.18, 0.0), Vector3.ZERO, accent_mat, Vector3(1.12, 1.0, 0.90)))
			# Fascia addominale in tessuto + fusciacca in pelle + fibbia dorata + falde aperte per gambe libere
			waist_root.add_child(_make_cyl("PilgrimWaistWrap", 0.172, 0.184, 0.14, 10, Vector3(0.0, 0.145, -0.004), Vector3.ZERO, primary_mat, Vector3(1.13, 1.0, 0.83)))
			waist_root.add_child(_make_cyl("PilgrimSash", 0.186, 0.194, 0.085, 10, Vector3(0.0, 0.075, -0.005), Vector3.ZERO, _leather_mat, Vector3(1.14, 1.0, 0.84)))
			waist_root.add_child(_make_box("PilgrimBuckle", Vector3(0.072, 0.068, 0.032), Vector3(0.0, 0.075, 0.156), Vector3.ZERO, accent_mat))
			waist_root.add_child(_make_box("SkirtFront", Vector3(0.23, 0.42, 0.028), Vector3(0.0, -0.14, 0.145), Vector3(-0.08, 0.0, 0.0), primary_mat))
			waist_root.add_child(_make_box("SkirtFrontTrim", Vector3(0.234, 0.038, 0.032), Vector3(0.0, -0.33, 0.160), Vector3(-0.08, 0.0, 0.0), accent_mat))
			waist_root.add_child(_make_box("SkirtBack", Vector3(0.28, 0.44, 0.030), Vector3(0.0, -0.15, -0.150), Vector3(0.10, 0.0, 0.0), primary_mat))
			waist_root.add_child(_make_box("SkirtBackTrim", Vector3(0.284, 0.038, 0.034), Vector3(0.0, -0.35, -0.172), Vector3(0.10, 0.0, 0.0), accent_mat))
			# Maniche in tessuto da pellegrino + fasce polso dorate
			for sl: Node3D in [sl_l, sl_r]:
				if sl != null:
					sl.add_child(_make_cyl("ClothSleeve", 0.068, 0.058, 0.25, 8, Vector3(0.0, 0.13, 0.0), Vector3.ZERO, primary_mat))
			for fa: Node3D in [fa_l, fa_r]:
				if fa != null:
					fa.add_child(_make_sphere("ElbowCloth", 0.068, Vector3(1.0, 1.0, 1.0), Vector3(0.0, 0.01, 0.0), primary_mat))
					fa.add_child(_make_cyl("ClothForearm", 0.072, 0.056, 0.27, 8, Vector3(0.0, 0.125, 0.0), Vector3.ZERO, _leather_mat))
					fa.add_child(_make_cyl("GoldCuff", 0.058, 0.056, 0.040, 8, Vector3(0.0, 0.240, 0.0), Vector3.ZERO, accent_mat))


# ------------------------------------------------------------------------------
# SHOULDERS: upperarm_l (-X = TOP!), upperarm_r (+X = TOP!), y = OUTWARD, z = FWD
# + CAPE (spine_03: -Z = BACK)
# ------------------------------------------------------------------------------
func _rebuild_shoulders(armor_id: String, catalog: Dictionary, primary_mat: StandardMaterial3D) -> void:
	var sh_l: Node3D = _clear_mount("shoulder_l")
	var sh_r: Node3D = _clear_mount("shoulder_r")
	var cape_root: Node3D = _clear_mount("cape")
	_cape_segs.clear()

	if sh_l == null or sh_r == null or cape_root == null:
		return
	if armor_id.is_empty() or not catalog.has(armor_id):
		return

	var info: Dictionary = catalog[armor_id]
	var accent_mat: StandardMaterial3D = _accent_mats["shoulders"] as StandardMaterial3D
	var acc_col: Color = info["accent_color"] as Color

	match armor_id:
		"starter_shoulders":
			_configure_slot_mat(primary_mat, info["primary_color"] as Color, 0.62, 0.40, "armor")
			_configure_slot_mat(accent_mat, acc_col, 0.72, 0.34, "armor")
			_build_pauldron(sh_l, -1.0, primary_mat, _metal_trim_mat)
			_build_pauldron(sh_r, 1.0, primary_mat, _metal_trim_mat)

		"ashen_shoulders":
			_configure_slot_mat(primary_mat, info["primary_color"] as Color, 0.14, 0.78, "cloth")
			_configure_slot_mat(accent_mat, acc_col, 0.08, 0.88, "cloth")
			# Mantellina dorata attorno alle spalle su spine_03
			cape_root.add_child(_make_cyl("MantleCollar", 0.165, 0.258, 0.14, 12, Vector3(0.0, 0.135, -0.008), Vector3.ZERO, primary_mat, Vector3(1.18, 1.0, 0.88)))
			# Drappi spalle sopra upperarm_l (-X) e upperarm_r (+X)
			sh_l.add_child(_make_sphere("ClothDrapeL", 0.118, Vector3(0.75, 1.25, 1.08), Vector3(-0.048, 0.035, 0.0), primary_mat))
			sh_r.add_child(_make_sphere("ClothDrapeR", 0.118, Vector3(0.75, 1.25, 1.08), Vector3(0.048, 0.035, 0.0), primary_mat))

			# Mantello lungo a 3 segmenti sul retro (-Z di spine_03) animato via spring lag!
			var anchor: Node3D = Node3D.new()
			anchor.name = "CapeAnchor"
			anchor.position = Vector3(0.0, 0.155, -0.152)
			cape_root.add_child(anchor)

			var seg0: Node3D = Node3D.new()
			seg0.name = "CapeSeg0"
			anchor.add_child(seg0)
			seg0.add_child(_make_box("CapePanel0", Vector3(0.41, 0.30, 0.026), Vector3(0.0, -0.14, 0.0), Vector3.ZERO, primary_mat))
			seg0.add_child(_make_box("CapeStripe0", Vector3(0.06, 0.30, 0.030), Vector3(0.0, -0.14, -0.004), Vector3.ZERO, accent_mat))

			var seg1: Node3D = Node3D.new()
			seg1.name = "CapeSeg1"
			seg1.position = Vector3(0.0, -0.26, 0.0)
			seg0.add_child(seg1)
			seg1.add_child(_make_box("CapePanel1", Vector3(0.44, 0.35, 0.024), Vector3(0.0, -0.165, 0.0), Vector3.ZERO, primary_mat))
			seg1.add_child(_make_box("CapeStripe1", Vector3(0.065, 0.35, 0.028), Vector3(0.0, -0.165, -0.004), Vector3.ZERO, accent_mat))

			var seg2: Node3D = Node3D.new()
			seg2.name = "CapeSeg2"
			seg2.position = Vector3(0.0, -0.31, 0.0)
			seg1.add_child(seg2)
			seg2.add_child(_make_box("CapePanel2", Vector3(0.47, 0.36, 0.022), Vector3(0.0, -0.175, 0.0), Vector3.ZERO, primary_mat))
			seg2.add_child(_make_box("CapeStripe2", Vector3(0.068, 0.33, 0.026), Vector3(0.0, -0.165, -0.004), Vector3.ZERO, accent_mat))
			seg2.add_child(_make_box("CapeHem2", Vector3(0.475, 0.055, 0.028), Vector3(0.0, -0.335, -0.002), Vector3.ZERO, accent_mat))

			_cape_segs = [seg0, seg1, seg2]


func _build_pauldron(mount: Node3D, up_sign_x: float, primary_mat: StandardMaterial3D, trim_mat: StandardMaterial3D) -> void:
	# Nota assi upperarm UAL: up_sign_x = -1.0 per SX (-X = SU), +1.0 per DX (+X = SU).
	var dome: MeshInstance3D = _make_sphere("PauldronDome", 0.118, Vector3(0.84, 1.24, 1.12), Vector3(up_sign_x * 0.058, 0.042, 0.0), primary_mat)
	mount.add_child(dome)
	# Bordino rialzato in acciaio vicino al collo
	var rim: MeshInstance3D = _make_box("PauldronRim", Vector3(0.06, 0.032, 0.21), Vector3(up_sign_x * 0.125, -0.03, 0.0), Vector3(0.0, 0.0, up_sign_x * 0.28), trim_mat)
	mount.add_child(rim)
	# 2 lame sovrapposte lungo il bicipite (+Y = verso il gomito)
	mount.add_child(_make_cyl("PauldronLame1", 0.088, 0.082, 0.085, 8, Vector3(up_sign_x * 0.022, 0.125, 0.0), Vector3.ZERO, primary_mat, Vector3(1.02, 1.0, 1.06)))
	mount.add_child(_make_cyl("PauldronLame2", 0.082, 0.074, 0.075, 8, Vector3(up_sign_x * 0.012, 0.195, 0.0), Vector3.ZERO, trim_mat, Vector3(1.02, 1.0, 1.06)))


# ------------------------------------------------------------------------------
# LEGS: thigh & calf (+Y = DOWN, -Z = FRONT!), foot (+Y = TOWARD TOES, -Z = TOP!)
# ------------------------------------------------------------------------------
func _rebuild_legs(armor_id: String, catalog: Dictionary, primary_mat: StandardMaterial3D) -> void:
	var br_root: Node3D = _clear_mount("breeches")
	var th_l: Node3D = _clear_mount("thigh_l")
	var th_r: Node3D = _clear_mount("thigh_r")
	var ca_l: Node3D = _clear_mount("calf_l")
	var ca_r: Node3D = _clear_mount("calf_r")
	var ft_l: Node3D = _clear_mount("foot_l")
	var ft_r: Node3D = _clear_mount("foot_r")
	if th_l == null or th_r == null or ca_l == null or ca_r == null or ft_l == null or ft_r == null:
		return
	if armor_id.is_empty() or not catalog.has(armor_id):
		# Braghe/mutanda medievali in lino scuro quando non ci sono gambali equipaggiati
		if br_root != null:
			br_root.add_child(_make_cyl("LinenBreeches", 0.146, 0.154, 0.19, 10, Vector3(0.0, 0.015, 0.030), Vector3.ZERO, _linen_mat, Vector3(1.04, 1.0, 0.88)))
		for th: Node3D in [th_l, th_r]:
			th.add_child(_make_cyl("LinenShortLeg", 0.106, 0.095, 0.17, 8, Vector3(0.0, 0.078, 0.0), Vector3.ZERO, _linen_mat, Vector3(1.04, 1.0, 1.10)))
		return

	var info: Dictionary = catalog[armor_id]
	var accent_mat: StandardMaterial3D = _accent_mats["legs"] as StandardMaterial3D
	var acc_col: Color = info["accent_color"] as Color

	match armor_id:
		"starter_legs":
			_configure_slot_mat(primary_mat, info["primary_color"] as Color, 0.70, 0.36, "armor")
			_configure_slot_mat(accent_mat, acc_col, 0.25, 0.65, "leather")
			if br_root != null:
				br_root.add_child(_make_cyl("ChainBriefs", 0.158, 0.166, 0.24, 10, Vector3(0.0, 0.010, 0.030), Vector3.ZERO, _chainmail_mat, Vector3(1.08, 1.0, 0.92)))
			for th: Node3D in [th_l, th_r]:
				# Cosciali rastremati in acciaio + sottocoscia in cotta di maglia
				th.add_child(_make_cyl("ChainThigh", 0.102, 0.082, 0.45, 8, Vector3(0.0, 0.19, -0.014), Vector3.ZERO, _chainmail_mat, Vector3(1.0, 1.0, 1.12)))
				th.add_child(_make_cyl("Cuisse", 0.106, 0.086, 0.30, 8, Vector3(0.0, 0.18, -0.014), Vector3.ZERO, primary_mat, Vector3(1.04, 1.0, 1.16)))
				th.add_child(_make_cyl("CuisseStrap", 0.092, 0.092, 0.038, 8, Vector3(0.0, 0.31, -0.014), Vector3.ZERO, _leather_mat, Vector3(1.04, 1.0, 1.16)))
			for ca: Node3D in [ca_l, ca_r]:
				# Ginocchiera a cupola frontale (-Z e' il davanti della gamba!)
				ca.add_child(_make_sphere("Poleyn", 0.080, Vector3(0.98, 1.15, 0.88), Vector3(0.0, 0.01, -0.058), _metal_trim_mat))
				ca.add_child(_make_box("PoleynTrim", Vector3(0.098, 0.025, 0.055), Vector3(0.0, 0.055, -0.074), Vector3.ZERO, accent_mat))
				# Schinieri rastremati in acciaio + polpaccio coperto in cotta di maglia
				ca.add_child(_make_cyl("ChainCalf", 0.082, 0.064, 0.46, 8, Vector3(0.0, 0.22, 0.016), Vector3.ZERO, _chainmail_mat, Vector3(1.0, 1.0, 1.16)))
				ca.add_child(_make_cyl("Greave", 0.088, 0.068, 0.36, 8, Vector3(0.0, 0.23, 0.014), Vector3.ZERO, primary_mat, Vector3(1.04, 1.0, 1.22)))
			for ft: Node3D in [ft_l, ft_r]:
				# Sabaton metallico sopra il piede (+Y verso punta, -Z sopra)
				ft.add_child(_make_sphere("Sabaton", 0.080, Vector3(0.95, 1.85, 1.00), Vector3(0.0, 0.100, 0.004), primary_mat))
				ft.add_child(_make_sphere("SabatonToe", 0.068, Vector3(1.12, 1.35, 0.88), Vector3(0.0, 0.205, -0.028), primary_mat))
				ft.add_child(_make_box("SabatonCuff", Vector3(0.132, 0.080, 0.120), Vector3(0.0, 0.012, 0.008), Vector3.ZERO, _metal_trim_mat))

		"ashen_legs":
			_configure_slot_mat(primary_mat, info["primary_color"] as Color, 0.08, 0.85, "cloth")
			_configure_slot_mat(accent_mat, acc_col, 0.45, 0.50, "cloth")
			if br_root != null:
				br_root.add_child(_make_cyl("ClothTrousersTop", 0.158, 0.166, 0.24, 10, Vector3(0.0, 0.010, 0.030), Vector3.ZERO, primary_mat, Vector3(1.08, 1.0, 0.92)))
			for th: Node3D in [th_l, th_r]:
				th.add_child(_make_cyl("ClothThigh", 0.104, 0.084, 0.45, 8, Vector3(0.0, 0.19, -0.014), Vector3.ZERO, primary_mat, Vector3(1.02, 1.0, 1.14)))
			for ca: Node3D in [ca_l, ca_r]:
				# Ginocchiere in cuoio + fasce pellegrino + orlo dorato
				ca.add_child(_make_sphere("LeatherKnee", 0.074, Vector3(0.98, 1.12, 0.82), Vector3(0.0, 0.01, -0.054), _leather_mat))
				ca.add_child(_make_cyl("ClothCalf", 0.082, 0.064, 0.46, 8, Vector3(0.0, 0.22, 0.016), Vector3.ZERO, primary_mat, Vector3(1.0, 1.0, 1.16)))
				ca.add_child(_make_cyl("Gaiter", 0.086, 0.066, 0.34, 8, Vector3(0.0, 0.23, 0.016), Vector3.ZERO, _leather_mat, Vector3(1.02, 1.0, 1.20)))
				ca.add_child(_make_cyl("AnkleGoldBand", 0.072, 0.070, 0.045, 8, Vector3(0.0, 0.37, 0.016), Vector3.ZERO, accent_mat, Vector3(1.02, 1.0, 1.20)))
			for ft: Node3D in [ft_l, ft_r]:
				ft.add_child(_make_sphere("PilgrimBoot", 0.080, Vector3(0.96, 1.85, 1.00), Vector3(0.0, 0.100, 0.004), _leather_mat))
				ft.add_child(_make_sphere("PilgrimToe", 0.068, Vector3(1.12, 1.35, 0.88), Vector3(0.0, 0.205, -0.028), _leather_mat))
				ft.add_child(_make_cyl("PilgrimBootCuff", 0.072, 0.074, 0.09, 8, Vector3(0.0, 0.01, 0.012), Vector3.ZERO, _leather_mat))


# ------------------------------------------------------------------------------
# Helpers
# ------------------------------------------------------------------------------
func _create_mount(key: String, bone_name: String, node_name: String) -> void:
	if _skeleton.find_bone(bone_name) < 0:
		return
	var ba: BoneAttachment3D = BoneAttachment3D.new()
	ba.name = node_name
	ba.bone_name = bone_name
	_skeleton.add_child(ba)
	_mounts[key] = ba


func _clear_mount(key: String) -> Node3D:
	if not _mounts.has(key):
		return null
	var m: Node3D = _mounts[key] as Node3D
	if m == null:
		return null
	for ch: Node in m.get_children():
		m.remove_child(ch)
		ch.queue_free()
	return m


func _configure_slot_mat(mat: StandardMaterial3D, col: Color, metallic_v: float, rough_v: float, style_kind: String) -> void:
	if mat == null:
		return
	mat.albedo_color = col
	mat.metallic = metallic_v
	mat.roughness = rough_v
	VisualStyle.register_entity_material(mat, style_kind)


func _make_styled_mat(col: Color, metallic_v: float, rough_v: float, style_kind: String) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic_v
	m.roughness = rough_v
	VisualStyle.register_entity_material(m, style_kind)
	return m


func _make_cyl(n: String, r_top: float, r_bot: float, h: float, segs: int, pos: Vector3, rot: Vector3, mat: Material, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = n
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	mi.scale = sc
	mi.material_override = mat
	return mi


func _make_sphere(n: String, radius: float, sc: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = n
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	mi.mesh = sm
	mi.position = pos
	mi.scale = sc
	mi.material_override = mat
	return mi


func _make_box(n: String, sz: Vector3, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = n
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	return mi
