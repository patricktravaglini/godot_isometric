class_name WeaponMeshFactory
extends RefCounted

## Factory statica di mesh scolpite low-poly (stile Neo-PSX Dark Fantasy)
## per spade, scudi e arco. Mantiene i nomi nodo attesi da `PlayerVisuals`
## (`BladeMesh`, `ShieldMesh`, `BowStringTopPivot`, `BowStringBotPivot`, `NockedArrow`).


static func build_melee_sword(
	pivot: Node3D,
	w_id: String,
	blade_size: Vector3,
	blade_mat: StandardMaterial3D,
	guard_mat: StandardMaterial3D
) -> void:
	_clear_children(pivot)

	var is_gs: bool = (w_id == "greatsword")
	var is_hollow: bool = (w_id == "hollow")
	var is_ss: bool = (w_id == "short_sword")
	var grip_len: float = 0.42 if is_gs else (0.30 if (w_id == "longsword") else (0.28 if is_hollow else 0.22))

	# 1) Impugnatura cilindrica affusolata (8 lati)
	var grip: MeshInstance3D = _make_cyl("GripMesh", 0.029 if is_gs else 0.024, 0.024 if is_gs else 0.020, grip_len, 8, Vector3(0.0, 0.08 - grip_len * 0.5, 0.0), Vector3.ZERO, guard_mat)
	pivot.add_child(grip)

	# Collarino metallico alla base dell'elsa
	var collar: MeshInstance3D = _make_cyl("GripCollar", 0.036 if is_gs else 0.030, 0.032 if is_gs else 0.026, 0.032, 8, Vector3(0.0, 0.085, 0.0), Vector3.ZERO, blade_mat)
	pivot.add_child(collar)

	# 2) Pomolo sfaccettato
	var pom_y: float = 0.08 - grip_len - 0.025
	var pommel_r: float = 0.052 if (is_gs or is_hollow) else 0.040
	var pommel: MeshInstance3D = _make_sphere("PommelMesh", pommel_r, Vector3(1.0, 0.92, 0.85), Vector3(0.0, pom_y, 0.0), blade_mat, 8, 4)
	pivot.add_child(pommel)
	var pom_ring: MeshInstance3D = _make_cyl("PommelRing", pommel_r * 0.68, pommel_r * 0.60, 0.028, 8, Vector3(0.0, pom_y + pommel_r * 0.68, 0.0), Vector3.ZERO, guard_mat)
	pivot.add_child(pom_ring)

	# 3) Guardia a croce scolpita con bracci (quillon) incurvati verso la lama
	var guard_root: Node3D = Node3D.new()
	guard_root.name = "CrossguardMesh"
	guard_root.position = Vector3(0.0, 0.105, 0.0)
	pivot.add_child(guard_root)

	var gw: float = 0.52 if is_gs else (0.44 if is_hollow else (0.34 if not is_ss else 0.25))
	var gt: float = 0.068 if is_gs else (0.060 if is_hollow else 0.046)
	var center_g: MeshInstance3D = _make_box("GuardCenter", Vector3(gw * 0.28, gt, gt * 1.15), Vector3.ZERO, Vector3.ZERO, guard_mat)
	guard_root.add_child(center_g)

	var wing_len: float = gw * 0.42
	var wing_tilt: float = 0.28 if (is_gs or is_hollow) else 0.18
	for side: float in [-1.0, 1.0]:
		var wing: MeshInstance3D = _make_cyl(
			"Quillon_" + ("R" if side > 0.0 else "L"),
			gt * 0.24,
			gt * 0.42,
			wing_len,
			6,
			Vector3(side * (gw * 0.12 + wing_len * 0.45), wing_len * sin(wing_tilt) * 0.45, 0.0),
			Vector3(0.0, 0.0, side * (-PI * 0.5 + wing_tilt)),
			guard_mat
		)
		guard_root.add_child(wing)
		var tip_cap: MeshInstance3D = _make_sphere(
			"QuillonCap_" + ("R" if side > 0.0 else "L"),
			gt * 0.36,
			Vector3.ONE,
			Vector3(side * (gw * 0.12 + wing_len * 0.90), wing_len * sin(wing_tilt) * 0.92, 0.0),
			blade_mat,
			6,
			3
		)
		guard_root.add_child(tip_cap)

	# 4) Lama affilata rastremata in 3 sezioni (sezione a diamante + sguscio + punta a lancia)
	var bl_len: float = blade_size.y
	var bl_w: float = maxf(blade_size.z, blade_size.x)
	var bl_thick: float = minf(blade_size.x, blade_size.z) * 0.72
	if is_gs:
		bl_w = maxf(bl_w, 0.22)
		bl_thick = 0.075
	elif is_hollow:
		bl_w = maxf(bl_w, 0.175)
		bl_thick = 0.062
	elif is_ss:
		bl_w = maxf(bl_w, 0.115)
		bl_thick = 0.044
	else:
		bl_w = maxf(bl_w, 0.135)
		bl_thick = 0.052

	var main_h: float = bl_len * 0.56
	var taper_h: float = bl_len * 0.26
	var tip_h: float = bl_len * 0.18

	# Ricasso/base leggermente piu' spesso vicino alla guardia
	var ricasso: MeshInstance3D = _make_cyl(
		"Ricasso",
		bl_w * 0.52,
		bl_w * 0.58,
		0.11,
		4,
		Vector3(0.0, 0.12 + 0.055, 0.0),
		Vector3(0.0, PI * 0.25, 0.0),
		guard_mat if is_hollow else blade_mat,
		Vector3(bl_thick / bl_w, 1.0, 1.0)
	)
	pivot.add_child(ricasso)

	# Corpo lama principale a sezione romboidale (4 lati ruotati di 45° e schiacciati sullo spessore!)
	var blade_root: MeshInstance3D = _make_cyl(
		"BladeMesh",
		bl_w * 0.44,
		bl_w * 0.52,
		main_h,
		4,
		Vector3(0.0, 0.12 + main_h * 0.5, 0.0),
		Vector3(0.0, PI * 0.25, 0.0),
		blade_mat,
		Vector3(bl_thick / bl_w, 1.0, 1.0)
	)
	pivot.add_child(blade_root)

	# Sguscio centrale scuro/d'acciaio per leggibilita' della costolatura
	var fuller: MeshInstance3D = _make_box(
		"BladeFuller",
		Vector3(bl_thick * 0.85, main_h * 0.78, bl_w * 0.18),
		Vector3(0.0, 0.12 + main_h * 0.45, 0.0),
		Vector3.ZERO,
		guard_mat if (is_gs or is_hollow) else blade_mat
	)
	if not (is_gs or is_hollow):
		fuller.visible = false
	pivot.add_child(fuller)

	# Sezione rastremata verso la punta
	var blade_mid: MeshInstance3D = _make_cyl(
		"BladeTaper",
		bl_w * 0.28,
		bl_w * 0.44,
		taper_h,
		4,
		Vector3(0.0, 0.12 + main_h + taper_h * 0.5, 0.0),
		Vector3(0.0, PI * 0.25, 0.0),
		blade_mat,
		Vector3(bl_thick / bl_w, 1.0, 1.0)
	)
	pivot.add_child(blade_mid)

	# Punta affilata a diamante
	var blade_tip: MeshInstance3D = _make_cyl(
		"BladeTip",
		0.004,
		bl_w * 0.28,
		tip_h,
		4,
		Vector3(0.0, 0.12 + main_h + taper_h + tip_h * 0.5, 0.0),
		Vector3(0.0, PI * 0.25, 0.0),
		blade_mat,
		Vector3(bl_thick / bl_w, 1.0, 1.0)
	)
	pivot.add_child(blade_tip)


static func build_shield(
	pivot: Node3D,
	shield_mat: StandardMaterial3D,
	trim_mat: StandardMaterial3D,
	shield_id: String = "knight_shield"
) -> void:
	_clear_children(pivot)

	var use_trim: StandardMaterial3D = trim_mat if trim_mat != null else shield_mat

	if shield_id == "buckler_shield":
		# Boccoliere tondo bombato in ferro con bordo e umbone centrale
		var disc: MeshInstance3D = _make_cyl("ShieldMesh", 0.225, 0.225, 0.048, 12, Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0), shield_mat)
		pivot.add_child(disc)
		var outer_rim: MeshInstance3D = _make_cyl("ShieldRim", 0.242, 0.242, 0.032, 12, Vector3(0.0, 0.0, 0.006), Vector3(PI * 0.5, 0.0, 0.0), use_trim)
		pivot.add_child(outer_rim)
		var face_inset: MeshInstance3D = _make_cyl("ShieldFace", 0.205, 0.205, 0.056, 12, Vector3(0.0, 0.0, 0.0), Vector3(PI * 0.5, 0.0, 0.0), shield_mat)
		pivot.add_child(face_inset)
		var boss: MeshInstance3D = _make_sphere("ShieldBoss", 0.075, Vector3(1.0, 1.0, 0.72), Vector3(0.0, 0.0, 0.030), use_trim, 10, 5)
		pivot.add_child(boss)
		var boss_b: MeshInstance3D = _make_sphere("ShieldBossBack", 0.068, Vector3(1.0, 1.0, 0.52), Vector3(0.0, 0.0, -0.025), use_trim, 8, 4)
		pivot.add_child(boss_b)
		return

	# Scudo medievale a goccia/heater con punta inferiore e croce araldica
	var top_body: MeshInstance3D = _make_box("ShieldMesh", Vector3(0.46, 0.36, 0.056), Vector3(0.0, 0.14, 0.0), Vector3.ZERO, shield_mat)
	pivot.add_child(top_body)

	# Punta triangolare inferiore (PrismMesh invertito lungo Y)
	var pm: PrismMesh = PrismMesh.new()
	pm.left_to_right = 0.5
	pm.size = Vector3(0.46, 0.36, 0.056)
	var lower_tip: MeshInstance3D = MeshInstance3D.new()
	lower_tip.name = "ShieldTip"
	lower_tip.mesh = pm
	lower_tip.position = Vector3(0.0, -0.22, 0.0)
	lower_tip.rotation = Vector3(0.0, 0.0, PI)
	lower_tip.material_override = shield_mat
	pivot.add_child(lower_tip)

	# Cornici metalliche esterne (superiore, laterali, punta)
	pivot.add_child(_make_box("RimTop", Vector3(0.49, 0.042, 0.070), Vector3(0.0, 0.31, 0.0), Vector3.ZERO, use_trim))
	pivot.add_child(_make_box("RimL", Vector3(0.038, 0.36, 0.068), Vector3(-0.225, 0.14, 0.0), Vector3.ZERO, use_trim))
	pivot.add_child(_make_box("RimR", Vector3(0.038, 0.36, 0.068), Vector3(0.225, 0.14, 0.0), Vector3.ZERO, use_trim))
	pivot.add_child(_make_box("RimDiagL", Vector3(0.036, 0.425, 0.068), Vector3(-0.116, -0.215, 0.0), Vector3(0.0, 0.0, 0.568), use_trim))
	pivot.add_child(_make_box("RimDiagR", Vector3(0.036, 0.425, 0.068), Vector3(0.116, -0.215, 0.0), Vector3(0.0, 0.0, -0.568), use_trim))

	# Croce araldica + umbone emisferico centrale visibile su entrambi i lati
	pivot.add_child(_make_box("CrossV", Vector3(0.056, 0.62, 0.072), Vector3(0.0, 0.00, 0.0), Vector3.ZERO, use_trim))
	pivot.add_child(_make_box("CrossH", Vector3(0.39, 0.056, 0.072), Vector3(0.0, 0.13, 0.0), Vector3.ZERO, use_trim))
	pivot.add_child(_make_sphere("ShieldBossF", 0.078, Vector3(1.0, 1.0, 0.62), Vector3(0.0, 0.13, 0.030), use_trim, 10, 5))
	pivot.add_child(_make_sphere("ShieldBossB", 0.072, Vector3(1.0, 1.0, 0.52), Vector3(0.0, 0.13, -0.028), use_trim, 8, 4))


static func build_bow(
	pivot: Node3D,
	wood_mat: StandardMaterial3D,
	string_mat: StandardMaterial3D
) -> void:
	_clear_children(pivot)

	# Impugnatura centrale rivestita
	pivot.add_child(_make_cyl("BowGrip", 0.030, 0.030, 0.22, 8, Vector3(0.0, 0.0, -0.06), Vector3.ZERO, string_mat))
	pivot.add_child(_make_cyl("BowGripRimT", 0.035, 0.035, 0.025, 8, Vector3(0.0, 0.11, -0.06), Vector3.ZERO, wood_mat))
	pivot.add_child(_make_cyl("BowGripRimB", 0.035, 0.035, 0.025, 8, Vector3(0.0, -0.11, -0.06), Vector3.ZERO, wood_mat))

	# Flettenti ricurvi scolpiti (superiore e inferiore speculari)
	for s: float in [1.0, -1.0]:
		var seg_mid: MeshInstance3D = _make_cyl(
			"BowLimbMid_" + ("T" if s > 0.0 else "B"),
			0.022 if s > 0.0 else 0.028,
			0.028 if s > 0.0 else 0.022,
			0.34,
			6,
			Vector3(0.0, s * 0.26, -0.025),
			Vector3(s * 0.24, 0.0, 0.0),
			wood_mat
		)
		pivot.add_child(seg_mid)

		var seg_tip: MeshInstance3D = _make_cyl(
			"BowLimbTip_" + ("T" if s > 0.0 else "B"),
			0.013 if s > 0.0 else 0.022,
			0.022 if s > 0.0 else 0.013,
			0.28,
			6,
			Vector3(0.0, s * 0.525, 0.088),
			Vector3(s * 0.62, 0.0, 0.0),
			wood_mat
		)
		pivot.add_child(seg_tip)

		# Puntale ricurvo in corno/osso dove si aggancia la corda (0, ±0.64, +0.16)
		pivot.add_child(_make_sphere(
			"BowHorn_" + ("T" if s > 0.0 else "B"),
			0.020,
			Vector3(0.85, 1.35, 0.85),
			Vector3(0.0, s * 0.64, 0.16),
			string_mat,
			6,
			3
		))

	# Corda superiore e inferiore (stessi nomi e pivot usati da PlayerVisuals._update_bow_draw!)
	var str_top_piv: Node3D = Node3D.new()
	str_top_piv.name = "BowStringTopPivot"
	str_top_piv.position = Vector3(0.0, 0.64, 0.16)
	pivot.add_child(str_top_piv)
	str_top_piv.add_child(_make_cyl("Mesh", 0.008, 0.008, 0.64, 6, Vector3(0.0, -0.32, 0.0), Vector3.ZERO, string_mat))

	var str_bot_piv: Node3D = Node3D.new()
	str_bot_piv.name = "BowStringBotPivot"
	str_bot_piv.position = Vector3(0.0, -0.64, 0.16)
	pivot.add_child(str_bot_piv)
	str_bot_piv.add_child(_make_cyl("Mesh", 0.008, 0.008, 0.64, 6, Vector3(0.0, 0.32, 0.0), Vector3.ZERO, string_mat))

	# Freccia incoccata scolpita (asta cilindrica + impennatura + punta conica)
	var arrow_piv: Node3D = Node3D.new()
	arrow_piv.name = "NockedArrow"
	arrow_piv.position = Vector3(0.04, 0.0, -0.18)
	pivot.add_child(arrow_piv)
	arrow_piv.add_child(_make_cyl("ArrowShaft", 0.011, 0.011, 0.84, 6, Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0), wood_mat))
	arrow_piv.add_child(_make_cyl("ArrowTip", 0.003, 0.028, 0.13, 4, Vector3(0.0, 0.0, -0.47), Vector3(-PI * 0.5, 0.0, 0.0), string_mat, Vector3(1.0, 1.0, 0.55)))
	arrow_piv.add_child(_make_box("FletchV", Vector3(0.008, 0.072, 0.11), Vector3(0.0, 0.0, 0.36), Vector3.ZERO, string_mat))
	arrow_piv.add_child(_make_box("FletchH", Vector3(0.072, 0.008, 0.11), Vector3(0.0, 0.0, 0.36), Vector3.ZERO, string_mat))


static func _clear_children(node: Node) -> void:
	for ch: Node in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


static func _make_cyl(
	n: String,
	r_top: float,
	r_bot: float,
	h: float,
	segs: int,
	pos: Vector3,
	rot: Vector3,
	mat: Material,
	sc: Vector3 = Vector3.ONE
) -> MeshInstance3D:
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


static func _make_sphere(
	n: String,
	radius: float,
	sc: Vector3,
	pos: Vector3,
	mat: Material,
	r_segs: int = 8,
	rings: int = 4
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = n
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = r_segs
	sm.rings = rings
	mi.mesh = sm
	mi.position = pos
	mi.scale = sc
	mi.material_override = mat
	return mi


static func _make_box(
	n: String,
	sz: Vector3,
	pos: Vector3,
	rot: Vector3,
	mat: Material
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = n
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	return mi
