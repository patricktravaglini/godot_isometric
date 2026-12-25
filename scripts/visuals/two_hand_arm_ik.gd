class_name TwoHandArmIK
extends SkeletonModifier3D

## Risolve IK analitica a 2 ossa (upperarm_l -> lowerarm_l -> hand_l) con leggero
## supporto della clavicola sinistra affinche' la mano sinistra impugni davvero
## la parte inferiore dell'elsa della spada destra durante presa a 2 mani (idle,
## camminata/corsa, parata statica e attacchi).

var ik_weight: float = 0.0
var weapon_local_xform: Transform3D = Transform3D.IDENTITY
var grip_y_offset: float = -0.135
var lh_palm_offset: Vector3 = Vector3(0.030, 0.095, -0.035)

var _clavicle_l: int = -1
var _upperarm_l: int = -1
var _lowerarm_l: int = -1
var _hand_l: int = -1
var _hand_r: int = -1
var _spine_03: int = -1
var _initialized: bool = false


func setup(skel: Skeleton3D) -> void:
	if skel == null:
		return
	_clavicle_l = skel.find_bone("clavicle_l")
	_upperarm_l = skel.find_bone("upperarm_l")
	_lowerarm_l = skel.find_bone("lowerarm_l")
	_hand_l = skel.find_bone("hand_l")
	_hand_r = skel.find_bone("hand_r")
	_spine_03 = skel.find_bone("spine_03")
	_initialized = true


func _process_modification() -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null:
		return
	if not _initialized:
		setup(skel)
	if ik_weight <= 0.001:
		return
	if _upperarm_l < 0 or _lowerarm_l < 0 or _hand_l < 0 or _hand_r < 0 or _spine_03 < 0:
		return

	var hr_pose: Transform3D = skel.get_bone_global_pose(_hand_r)
	var wp_pose: Transform3D = hr_pose * weapon_local_xform
	var hilt_pt: Vector3 = wp_pose * Vector3(0.0, grip_y_offset, 0.0)
	var blade_up: Vector3 = wp_pose.basis.y.normalized()

	var p_sh: Vector3 = skel.get_bone_global_pose(_upperarm_l).origin
	var p_el: Vector3 = skel.get_bone_global_pose(_lowerarm_l).origin
	var p_ha: Vector3 = skel.get_bone_global_pose(_hand_l).origin
	var len1: float = maxf(p_sh.distance_to(p_el), 0.05)
	var len2: float = maxf(p_el.distance_to(p_ha), 0.05)

	# Stima orientamento polso sinistro coerente con la presa dentro il palmo
	var approx_forearm: Vector3 = hilt_pt - p_el
	if approx_forearm.length_squared() < 0.0004:
		approx_forearm = hilt_pt - p_sh
	approx_forearm = approx_forearm.normalized() if approx_forearm.length_squared() > 0.0001 else wp_pose.basis.x.normalized()

	var hand_y: Vector3 = approx_forearm - blade_up * approx_forearm.dot(blade_up)
	if hand_y.length_squared() < 0.0004:
		hand_y = wp_pose.basis.x - blade_up * wp_pose.basis.x.dot(blade_up)
	if hand_y.length_squared() < 0.0004:
		hand_y = Vector3.RIGHT
	hand_y = hand_y.normalized()

	var hand_z: Vector3 = blade_up
	var hand_x: Vector3 = hand_y.cross(hand_z).normalized()
	hand_y = hand_z.cross(hand_x).normalized()
	var target_hand_basis: Basis = Basis(hand_x, hand_y, hand_z).orthonormalized()
	var target_wrist: Vector3 = hilt_pt - target_hand_basis * lh_palm_offset

	# Leggero supporto della clavicola sinistra quando la spada e' molto distante
	var reach_thresh: float = (len1 + len2) * 0.85
	if _clavicle_l >= 0 and p_sh.distance_to(target_wrist) > reach_thresh:
		var clav_pose: Transform3D = skel.get_bone_global_pose(_clavicle_l)
		var cur_c_dir: Vector3 = (p_sh - clav_pose.origin)
		var des_c_dir: Vector3 = (target_wrist - clav_pose.origin)
		if cur_c_dir.length_squared() > 0.0001 and des_c_dir.length_squared() > 0.0001:
			cur_c_dir = cur_c_dir.normalized()
			des_c_dir = des_c_dir.normalized()
			var dot_c: float = clampf(cur_c_dir.dot(des_c_dir), -1.0, 1.0)
			var ang_c: float = acos(dot_c)
			if ang_c > 0.01:
				var axis_c: Vector3 = cur_c_dir.cross(des_c_dir)
				if axis_c.length_squared() > 0.0001:
					var step_c: float = minf(ang_c, deg_to_rad(18.0)) * ik_weight
					var q_c_delta: Quaternion = Quaternion(axis_c.normalized(), step_c)
					var c_target_q: Quaternion = (Basis(q_c_delta) * clav_pose.basis).orthonormalized().get_rotation_quaternion()
					_set_bone_global_rotation(skel, _clavicle_l, c_target_q)
					p_sh = skel.get_bone_global_pose(_upperarm_l).origin
					p_el = skel.get_bone_global_pose(_lowerarm_l).origin
					p_ha = skel.get_bone_global_pose(_hand_l).origin

	# IK analitica 2-bone (legge dei coseni)
	var to_t: Vector3 = target_wrist - p_sh
	var raw_d: float = to_t.length()
	if raw_d < 0.001:
		return
	var dist: float = clampf(raw_d, absf(len1 - len2) + 0.02, (len1 + len2) - 0.012)
	var dir: Vector3 = to_t / raw_d
	var cos_a: float = clampf((len1 * len1 + dist * dist - len2 * len2) / (2.0 * len1 * dist), -1.0, 1.0)
	var sin_a: float = sqrt(maxf(0.0, 1.0 - cos_a * cos_a))

	var s3_b: Basis = skel.get_bone_global_pose(_spine_03).basis
	var pole: Vector3 = (s3_b * Vector3(0.82, -0.52, -0.26)).normalized()
	var bend: Vector3 = pole - dir * pole.dot(dir)
	if bend.length_squared() < 0.0004:
		var cur_bend: Vector3 = p_el - p_sh
		bend = cur_bend - dir * cur_bend.dot(dir)
	if bend.length_squared() < 0.0004:
		bend = Vector3.DOWN - dir * Vector3.DOWN.dot(dir)
	bend = bend.normalized()

	var p_el_new: Vector3 = p_sh + dir * (len1 * cos_a) + bend * (len1 * sin_a)

	# Rotazione upperarm_l
	var cur_u: Vector3 = (p_el - p_sh).normalized()
	var des_u: Vector3 = (p_el_new - p_sh).normalized()
	var q_u_delta: Quaternion = Quaternion(cur_u, des_u)
	var u_glob: Basis = skel.get_bone_global_pose(_upperarm_l).basis
	var u_target: Basis = (Basis(q_u_delta) * u_glob).orthonormalized()
	var u_final_q: Quaternion = u_glob.get_rotation_quaternion().slerp(u_target.get_rotation_quaternion(), ik_weight)
	_set_bone_global_rotation(skel, _upperarm_l, u_final_q)

	# Rotazione lowerarm_l
	var p_el_cur: Vector3 = skel.get_bone_global_pose(_lowerarm_l).origin
	var p_ha_cur: Vector3 = skel.get_bone_global_pose(_hand_l).origin
	var cur_l: Vector3 = (p_ha_cur - p_el_cur).normalized()
	var des_l: Vector3 = (target_wrist - p_el_cur).normalized()
	var q_l_delta: Quaternion = Quaternion(cur_l, des_l)
	var l_glob: Basis = skel.get_bone_global_pose(_lowerarm_l).basis
	var l_target: Basis = (Basis(q_l_delta) * l_glob).orthonormalized()
	var l_final_q: Quaternion = l_glob.get_rotation_quaternion().slerp(l_target.get_rotation_quaternion(), ik_weight)
	_set_bone_global_rotation(skel, _lowerarm_l, l_final_q)

	# Orientamento polso hand_l
	var h_glob: Basis = skel.get_bone_global_pose(_hand_l).basis
	var h_final_q: Quaternion = h_glob.get_rotation_quaternion().slerp(target_hand_basis.get_rotation_quaternion(), ik_weight)
	_set_bone_global_rotation(skel, _hand_l, h_final_q)


func _set_bone_global_rotation(skel: Skeleton3D, bone_idx: int, target_global_q: Quaternion) -> void:
	var parent_idx: int = skel.get_bone_parent(bone_idx)
	var parent_b: Basis = skel.get_bone_global_pose(parent_idx).basis if parent_idx >= 0 else Basis.IDENTITY
	var local_q: Quaternion = (parent_b.inverse() * Basis(target_global_q)).orthonormalized().get_rotation_quaternion()
	skel.set_bone_pose_rotation(bone_idx, local_q)
