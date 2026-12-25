class_name WeaponData
extends Resource

const AttackDataScript = preload("res://resources/weapons/attack_data.gd")

@export var weapon_id: String = ""
@export var weapon_name: String = ""
@export var weapon_type: String = ""
@export var is_bow: bool = false
@export var scaling_stat: String = "quality" # str | dex | quality
@export var weight: float = 4.0
@export var blade_size: Vector3 = Vector3(0.08, 1.25, 0.14)
@export var blade_color: Color = Color(0.76, 0.80, 0.86, 1.0)
@export var guard_color: Color = Color(0.62, 0.18, 0.16, 1.0)

@export var light_combo: Array[AttackDataScript] = []
@export var heavy_attack: AttackDataScript
@export var running_light_attack: AttackDataScript
@export var running_heavy_attack: AttackDataScript
@export var rolling_light_attack: AttackDataScript
@export var rolling_heavy_attack: AttackDataScript
@export var jump_light_attack: AttackDataScript
@export var jump_heavy_attack: AttackDataScript


static func create_default_longsword():
	var weapon = (load("res://resources/weapons/weapon_data.gd") as GDScript).new()
	weapon.weapon_id = "longsword"
	weapon.weapon_name = "Spada Lunga"
	weapon.weapon_type = "Spada Dritta"
	weapon.is_bow = false
	weapon.scaling_stat = "quality"
	weapon.weight = 4.0
	weapon.blade_size = Vector3(0.08, 1.25, 0.14)
	weapon.blade_color = Color(0.76, 0.80, 0.86, 1.0)
	weapon.guard_color = Color(0.62, 0.18, 0.16, 1.0)

	var l1: AttackDataScript = _make_melee("Fendente Leggero 1", "Combo Leggera", 20.0, 15.0, 0.12, 0.12, 0.20, 3.4, Vector3(1.8, 1.0, 1.7), Vector3(0.0, 0.9, -1.25), 80.0, -75.0, false)
	var l2: AttackDataScript = _make_melee("Fendente Leggero 2", "Combo Leggera", 22.0, 15.0, 0.11, 0.12, 0.20, 3.6, Vector3(1.85, 1.0, 1.75), Vector3(0.0, 0.9, -1.3), -80.0, 80.0, false)
	var l3: AttackDataScript = _make_melee("Affondo Combo 3", "Combo Leggera (Finisher)", 30.0, 19.0, 0.16, 0.14, 0.28, 5.4, Vector3(0.95, 0.95, 2.55), Vector3(0.0, 0.9, -1.65), 0.0, 0.0, true)
	weapon.light_combo.append(l1)
	weapon.light_combo.append(l2)
	weapon.light_combo.append(l3)

	weapon.heavy_attack = _make_melee("Fendente Pesante", "Attacco Pesante", 44.0, 30.0, 0.34, 0.16, 0.38, 4.6, Vector3(2.2, 1.2, 2.2), Vector3(0.0, 0.95, -1.45), 110.0, -95.0, false)
	weapon.running_light_attack = _make_melee("Affondo sullo Scatto", "Scatto Leggero", 28.0, 20.0, 0.14, 0.18, 0.26, 8.4, Vector3(1.1, 1.0, 2.65), Vector3(0.0, 0.9, -1.7), 0.0, 0.0, true)
	weapon.running_heavy_attack = _make_melee("Fendente Pesante in Corsa", "Scatto Pesante", 40.0, 32.0, 0.22, 0.18, 0.34, 9.0, Vector3(2.4, 1.2, 2.3), Vector3(0.0, 0.95, -1.5), 115.0, -95.0, false)
	weapon.rolling_light_attack = _make_melee("Affondo Post-Roll", "Roll Leggero", 25.0, 18.0, 0.08, 0.15, 0.22, 6.2, Vector3(1.25, 1.0, 2.45), Vector3(0.0, 0.9, -1.55), -20.0, 15.0, true)
	weapon.rolling_heavy_attack = _make_melee("Fendente Pesante Post-Roll", "Roll Pesante", 38.0, 28.0, 0.15, 0.17, 0.32, 6.8, Vector3(2.1, 1.1, 2.3), Vector3(0.0, 0.95, -1.5), 105.0, -85.0, false)
	weapon.jump_light_attack = _make_melee("Fendente Rapido in Salto", "Salto Leggero", 26.0, 18.0, 0.10, 0.16, 0.22, 3.8, Vector3(1.9, 1.3, 1.9), Vector3(0.0, 0.85, -1.25), 85.0, -70.0, false)
	weapon.jump_heavy_attack = _make_melee("Schianto Pesante in Salto", "Salto Pesante", 48.0, 32.0, 0.20, 0.24, 0.34, 5.2, Vector3(2.6, 1.6, 2.6), Vector3(0.0, 0.75, -1.45), 120.0, -100.0, false)
	return weapon


static func create_default_shortsword():
	var weapon = (load("res://resources/weapons/weapon_data.gd") as GDScript).new()
	weapon.weapon_id = "short_sword"
	weapon.weapon_name = "Spada Corta"
	weapon.weapon_type = "Spada Corta"
	weapon.is_bow = false
	weapon.scaling_stat = "dex"
	weapon.weight = 2.8
	weapon.blade_size = Vector3(0.07, 0.96, 0.12)
	weapon.blade_color = Color(0.82, 0.85, 0.90, 1.0)
	weapon.guard_color = Color(0.28, 0.50, 0.68, 1.0)

	var l1: AttackDataScript = _make_melee("Taglio Rapido 1", "Combo Leggera", 17.0, 12.0, 0.09, 0.11, 0.17, 3.2, Vector3(1.55, 0.95, 1.45), Vector3(0.0, 0.9, -1.1), 75.0, -70.0, false)
	var l2: AttackDataScript = _make_melee("Taglio Rapido 2", "Combo Leggera", 19.0, 12.0, 0.09, 0.11, 0.17, 3.4, Vector3(1.6, 0.95, 1.5), Vector3(0.0, 0.9, -1.15), -75.0, 75.0, false)
	var l3: AttackDataScript = _make_melee("Stoccata Rapida 3", "Combo Leggera (Finisher)", 25.0, 15.0, 0.13, 0.12, 0.22, 4.8, Vector3(0.85, 0.9, 2.2), Vector3(0.0, 0.9, -1.45), 0.0, 0.0, true)
	weapon.light_combo.append(l1)
	weapon.light_combo.append(l2)
	weapon.light_combo.append(l3)

	weapon.heavy_attack = _make_melee("Affondo Preciso", "Attacco Pesante", 34.0, 22.0, 0.24, 0.14, 0.28, 5.2, Vector3(1.1, 1.0, 2.35), Vector3(0.0, 0.95, -1.5), 0.0, 0.0, true)
	weapon.running_light_attack = _make_melee("Taglio in Scatto", "Scatto Leggero", 22.0, 15.0, 0.10, 0.14, 0.22, 8.0, Vector3(1.7, 1.0, 1.75), Vector3(0.0, 0.9, -1.25), 80.0, -75.0, false)
	weapon.running_heavy_attack = _make_melee("Affondo in Scatto", "Scatto Pesante", 32.0, 24.0, 0.18, 0.16, 0.28, 8.6, Vector3(1.2, 1.0, 2.55), Vector3(0.0, 0.95, -1.65), 0.0, 0.0, true)
	weapon.rolling_light_attack = _make_melee("Stoccata Post-Roll", "Roll Leggero", 21.0, 14.0, 0.07, 0.13, 0.19, 5.8, Vector3(1.05, 0.95, 2.15), Vector3(0.0, 0.9, -1.4), -15.0, 10.0, true)
	weapon.rolling_heavy_attack = _make_melee("Taglio Doppio Post-Roll", "Roll Pesante", 30.0, 22.0, 0.12, 0.15, 0.26, 6.2, Vector3(1.85, 1.05, 1.95), Vector3(0.0, 0.95, -1.35), 95.0, -80.0, false)
	weapon.jump_light_attack = _make_melee("Taglio Aereo Rapido", "Salto Leggero", 21.0, 14.0, 0.08, 0.14, 0.19, 3.6, Vector3(1.65, 1.2, 1.65), Vector3(0.0, 0.85, -1.15), 80.0, -65.0, false)
	weapon.jump_heavy_attack = _make_melee("Affondo in Caduta", "Salto Pesante", 38.0, 24.0, 0.16, 0.20, 0.28, 4.8, Vector3(2.1, 1.4, 2.1), Vector3(0.0, 0.75, -1.3), 100.0, -85.0, false)
	return weapon


static func create_default_greatsword():
	var weapon = (load("res://resources/weapons/weapon_data.gd") as GDScript).new()
	weapon.weapon_id = "greatsword"
	weapon.weapon_name = "Spadone d'Acciaio"
	weapon.weapon_type = "Spadone"
	weapon.is_bow = false
	weapon.scaling_stat = "str"
	weapon.weight = 9.5
	weapon.blade_size = Vector3(0.14, 1.85, 0.24)
	weapon.blade_color = Color(0.54, 0.56, 0.62, 1.0)
	weapon.guard_color = Color(0.76, 0.58, 0.22, 1.0)

	var l1: AttackDataScript = _make_melee("Spazzata Pesante 1", "Combo Spadone", 38.0, 24.0, 0.24, 0.16, 0.30, 3.2, Vector3(2.8, 1.2, 2.4), Vector3(0.0, 0.95, -1.65), 115.0, -105.0, false)
	var l2: AttackDataScript = _make_melee("Spazzata Pesante 2", "Combo Spadone", 42.0, 26.0, 0.22, 0.16, 0.32, 3.6, Vector3(2.9, 1.2, 2.5), Vector3(0.0, 0.95, -1.7), -110.0, 110.0, false)
	weapon.light_combo.append(l1)
	weapon.light_combo.append(l2)

	weapon.heavy_attack = _make_melee("Rovescio Colossale", "Pesante Spadone", 68.0, 42.0, 0.46, 0.20, 0.48, 5.0, Vector3(3.1, 1.4, 2.9), Vector3(0.0, 1.0, -1.9), 130.0, -115.0, false)
	weapon.running_light_attack = _make_melee("Fendente in Carica", "Scatto Leggero", 40.0, 26.0, 0.20, 0.20, 0.32, 8.2, Vector3(2.8, 1.2, 2.5), Vector3(0.0, 0.95, -1.7), 100.0, -90.0, false)
	weapon.running_heavy_attack = _make_melee("Schianto in Carica", "Scatto Pesante", 60.0, 40.0, 0.30, 0.22, 0.42, 9.2, Vector3(3.2, 1.4, 2.9), Vector3(0.0, 0.95, -1.85), 125.0, -100.0, false)
	weapon.rolling_light_attack = _make_melee("Affondo Colossale Post-Roll", "Roll Leggero", 42.0, 24.0, 0.14, 0.18, 0.28, 7.0, Vector3(1.5, 1.1, 3.15), Vector3(0.0, 0.95, -2.0), 0.0, 0.0, true)
	weapon.rolling_heavy_attack = _make_melee("Arco Spazzante Post-Roll", "Roll Pesante", 56.0, 36.0, 0.22, 0.20, 0.38, 6.8, Vector3(3.0, 1.3, 2.7), Vector3(0.0, 0.95, -1.75), 120.0, -105.0, false)
	weapon.jump_light_attack = _make_melee("Taglio Aereo Spadone", "Salto Leggero", 44.0, 24.0, 0.16, 0.18, 0.30, 3.8, Vector3(2.7, 1.5, 2.5), Vector3(0.0, 0.85, -1.6), 105.0, -85.0, false)
	weapon.jump_heavy_attack = _make_melee("Mannaia dal Cielo", "Salto Pesante", 74.0, 44.0, 0.26, 0.26, 0.44, 5.4, Vector3(3.4, 1.8, 3.2), Vector3(0.0, 0.75, -1.85), 135.0, -110.0, false)
	return weapon


static func create_default_bow():
	var weapon = (load("res://resources/weapons/weapon_data.gd") as GDScript).new()
	weapon.weapon_id = "bow"
	weapon.weapon_name = "Arco del Cacciatore"
	weapon.weapon_type = "Arco"
	weapon.is_bow = true
	weapon.scaling_stat = "dex"
	weapon.weight = 3.0
	weapon.blade_size = Vector3(0.10, 1.35, 0.18)
	weapon.blade_color = Color(0.52, 0.36, 0.20, 1.0)
	weapon.guard_color = Color(0.84, 0.76, 0.56, 1.0)

	var quick: AttackDataScript = _make_ranged("Freccia Rapida", "Tiro Leggero", 24.0, 14.0, 0.14, 0.08, 0.20, 32.0, 0.0)
	weapon.light_combo.append(quick)
	weapon.heavy_attack = _make_ranged("Freccia Perforante", "Tiro Pesante", 46.0, 26.0, 0.36, 0.10, 0.30, 40.0, 0.0)
	weapon.running_light_attack = _make_ranged("Tiro in Corsa", "Arco Scatto", 26.0, 16.0, 0.12, 0.08, 0.22, 33.0, 4.2)
	weapon.running_heavy_attack = _make_ranged("Freccia Tesa in Corsa", "Arco Scatto Pes.", 42.0, 26.0, 0.28, 0.10, 0.28, 38.0, 3.0)
	weapon.rolling_light_attack = _make_ranged("Tiro Post-Roll", "Arco Roll", 24.0, 16.0, 0.10, 0.08, 0.20, 34.0, 2.5)
	weapon.rolling_heavy_attack = _make_ranged("Freccia Potente Post-Roll", "Arco Roll Pes.", 40.0, 26.0, 0.22, 0.10, 0.26, 39.0, 2.2)
	weapon.jump_light_attack = _make_ranged("Freccia in Salto", "Arco Salto", 28.0, 16.0, 0.10, 0.10, 0.22, 34.0, 1.5)
	weapon.jump_heavy_attack = _make_ranged("Tiro Pesante in Salto", "Arco Salto Pes.", 44.0, 28.0, 0.22, 0.12, 0.28, 40.0, 1.0)
	return weapon


static func _make_melee(
	m_name: String, m_cat: String, dmg: float, stam: float,
	windup: float, active: float, recov: float, lunge: float,
	hb_size: Vector3, hb_off: Vector3, s_start: float, s_end: float, thrust: bool
) -> AttackDataScript:
	var a: AttackDataScript = AttackDataScript.new()
	a.move_name = m_name
	a.move_category = m_cat
	a.damage = dmg
	a.stamina_cost = stam
	a.windup_time = windup
	a.active_time = active
	a.recovery_time = recov
	a.lunge_speed = lunge
	a.hitbox_size = hb_size
	a.hitbox_offset = hb_off
	a.swing_start_deg = s_start
	a.swing_end_deg = s_end
	a.is_thrust = thrust
	a.is_ranged = false
	return a


static func _make_ranged(
	m_name: String, m_cat: String, dmg: float, stam: float,
	windup: float, active: float, recov: float, proj_speed: float, lunge: float
) -> AttackDataScript:
	var a: AttackDataScript = AttackDataScript.new()
	a.move_name = m_name
	a.move_category = m_cat
	a.damage = dmg
	a.stamina_cost = stam
	a.windup_time = windup
	a.active_time = active
	a.recovery_time = recov
	a.lunge_speed = lunge
	a.is_ranged = true
	a.projectile_speed = proj_speed
	return a
