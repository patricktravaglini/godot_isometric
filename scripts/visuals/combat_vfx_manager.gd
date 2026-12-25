class_name CombatVFXManager
extends Node3D

## Gestisce tutti i VFX di combattimento e movimento del giocatore in modo leggero
## e coerente con lo stile Neo-PSX:
## - Scia (ribbon trail) su lama DX e SX durante gli attacchi melee
## - Scintille direzionali con micro-flash luce su hit, parry e parata
## - Polvere leggera ai piedi su sprint, roll e atterraggio
## - Hitstop sicuro tramite `ignore_time_scale` + `Time.get_ticks_msec()`
## - Scie di anime smeraldo che scaturiscono dal nemico ucciso e volano al petto del player

const TRAIL_MAX_POINTS: int = 14
const TRAIL_LIFETIME: float = 0.17

var _trail_right: MeshInstance3D
var _trail_right_mesh: ImmediateMesh
var _trail_right_pts: Array[Dictionary] = []

var _trail_left: MeshInstance3D
var _trail_left_mesh: ImmediateMesh
var _trail_left_pts: Array[Dictionary] = []

var _fx_container: Node3D
var _sparks: Array[Dictionary] = []
var _dust_puffs: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _soul_streams: Array[Dictionary] = []

var _hitstop_active: bool = false
var _hitstop_end_msec: int = 0
var _spark_mesh: BoxMesh
var _dust_mesh: SphereMesh
var _wisp_mesh: SphereMesh


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fx_container = Node3D.new()
	_fx_container.name = "WorldVFXContainer"
	_fx_container.top_level = true
	add_child(_fx_container)

	_trail_right_mesh = ImmediateMesh.new()
	_trail_right = _make_trail_instance("SlashTrailRight", _trail_right_mesh)
	add_child(_trail_right)

	_trail_left_mesh = ImmediateMesh.new()
	_trail_left = _make_trail_instance("SlashTrailLeft", _trail_left_mesh)
	add_child(_trail_left)

	_spark_mesh = BoxMesh.new()
	_spark_mesh.size = Vector3(0.028, 0.028, 0.24)

	_dust_mesh = SphereMesh.new()
	_dust_mesh.radius = 0.14
	_dust_mesh.height = 0.24
	_dust_mesh.radial_segments = 6
	_dust_mesh.rings = 4

	_wisp_mesh = SphereMesh.new()
	_wisp_mesh.radius = 0.09
	_wisp_mesh.height = 0.18
	_wisp_mesh.radial_segments = 6
	_wisp_mesh.rings = 4


func _exit_tree() -> void:
	if _hitstop_active or not is_equal_approx(Engine.time_scale, 1.0):
		_hitstop_active = false
		Engine.time_scale = 1.0


func _process(delta: float) -> void:
	if _hitstop_active and Time.get_ticks_msec() >= _hitstop_end_msec:
		_hitstop_active = false
		Engine.time_scale = 1.0
	if get_tree() != null and get_tree().paused:
		return
	_update_sparks(delta)
	_update_dust(delta)
	_update_flashes(delta)
	_update_soul_streams(delta)


func update_weapon_trail(
	delta: float,
	hand: String,
	pivot: Node3D,
	is_slashing: bool,
	trail_color: Color,
	blade_length: float = 1.25
) -> void:
	var pts: Array[Dictionary] = _trail_left_pts if hand == "left" else _trail_right_pts
	var mesh: ImmediateMesh = _trail_left_mesh if hand == "left" else _trail_right_mesh
	if mesh == null:
		return

	if is_slashing and pivot != null and is_instance_valid(pivot):
		var b_pos: Vector3 = pivot.global_transform * Vector3(0.0, 0.14, 0.0)
		var t_pos: Vector3 = pivot.global_transform * Vector3(0.0, 0.14 + blade_length, 0.0)
		pts.append({"base": b_pos, "tip": t_pos, "age": 0.0})
		while pts.size() > TRAIL_MAX_POINTS:
			pts.remove_at(0)

	var alive: Array[Dictionary] = []
	for p: Dictionary in pts:
		var next_age: float = float(p["age"]) + delta
		if next_age < TRAIL_LIFETIME:
			p["age"] = next_age
			alive.append(p)
	if hand == "left":
		_trail_left_pts = alive
	else:
		_trail_right_pts = alive

	mesh.clear_surfaces()
	if alive.size() < 2:
		return

	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(alive.size() - 1):
		var p0: Dictionary = alive[i]
		var p1: Dictionary = alive[i + 1]
		var a0: float = 1.0 - (float(p0["age"]) / TRAIL_LIFETIME)
		var a1: float = 1.0 - (float(p1["age"]) / TRAIL_LIFETIME)
		a0 = a0 * a0
		a1 = a1 * a1

		var c_base0: Color = Color(trail_color.r, trail_color.g, trail_color.b, a0 * 0.12)
		var c_tip0: Color = Color(minf(1.0, trail_color.r * 1.25), minf(1.0, trail_color.g * 1.25), minf(1.0, trail_color.b * 1.25), a0 * 0.78)
		var c_base1: Color = Color(trail_color.r, trail_color.g, trail_color.b, a1 * 0.12)
		var c_tip1: Color = Color(minf(1.0, trail_color.r * 1.25), minf(1.0, trail_color.g * 1.25), minf(1.0, trail_color.b * 1.25), a1 * 0.78)

		var b0: Vector3 = p0["base"] as Vector3
		var t0: Vector3 = p0["tip"] as Vector3
		var b1: Vector3 = p1["base"] as Vector3
		var t1: Vector3 = p1["tip"] as Vector3

		mesh.surface_set_color(c_base0); mesh.surface_add_vertex(b0)
		mesh.surface_set_color(c_tip0); mesh.surface_add_vertex(t0)
		mesh.surface_set_color(c_tip1); mesh.surface_add_vertex(t1)

		mesh.surface_set_color(c_base0); mesh.surface_add_vertex(b0)
		mesh.surface_set_color(c_tip1); mesh.surface_add_vertex(t1)
		mesh.surface_set_color(c_base1); mesh.surface_add_vertex(b1)
	mesh.surface_end()


func spawn_sparks(world_pos: Vector3, color: Color, count: int = 10, speed: float = 7.5, light_energy: float = 3.2) -> void:
	if _fx_container == null:
		return
	for i: int in range(count):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _spark_mesh
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(minf(1.0, color.r + 0.25), minf(1.0, color.g + 0.25), minf(1.0, color.b + 0.25))
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 3.6
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = mat
		_fx_container.add_child(mi)
		mi.global_position = world_pos

		var az: float = randf() * TAU
		var elev: float = randf_range(-0.15, 0.95)
		var dir: Vector3 = Vector3(cos(az) * cos(elev), sin(elev), sin(az) * cos(elev)).normalized()
		var spd: float = speed * randf_range(0.55, 1.35)
		_sparks.append({
			"node": mi,
			"mat": mat,
			"vel": dir * spd,
			"age": 0.0,
			"life": randf_range(0.20, 0.38),
		})

	if light_energy > 0.0:
		var lt: OmniLight3D = OmniLight3D.new()
		lt.light_color = color
		lt.light_energy = light_energy
		lt.omni_range = 5.5
		_fx_container.add_child(lt)
		lt.global_position = world_pos
		_flashes.append({"light": lt, "age": 0.0, "life": 0.14, "energy": light_energy})


func spawn_dust(world_pos: Vector3, count: int = 4, scale_mult: float = 1.0) -> void:
	if _fx_container == null:
		return
	for i: int in range(count):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _dust_mesh
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.62, 0.60, 0.57, 0.30)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = mat
		_fx_container.add_child(mi)
		mi.global_position = world_pos + Vector3(randf_range(-0.22, 0.22), 0.06, randf_range(-0.22, 0.22))
		var s0: float = scale_mult * randf_range(0.65, 1.15)
		mi.scale = Vector3.ONE * s0

		var az: float = randf() * TAU
		_dust_puffs.append({
			"node": mi,
			"mat": mat,
			"vel": Vector3(cos(az) * randf_range(0.4, 1.2), randf_range(0.45, 1.15), sin(az) * randf_range(0.4, 1.2)),
			"s0": s0,
			"age": 0.0,
			"life": randf_range(0.32, 0.48),
		})


func trigger_hitstop(duration: float, slow_scale: float = 0.06) -> void:
	var dur_ms: int = clampi(int(round(duration * 1000.0)), 15, 160)
	var target_end: int = Time.get_ticks_msec() + dur_ms
	if not _hitstop_active or target_end > _hitstop_end_msec:
		_hitstop_end_msec = target_end
	_hitstop_active = true
	Engine.time_scale = clampf(slow_scale, 0.04, 1.0)


func spawn_soul_absorb(from_pos: Vector3, target_player: Node3D, souls_amount: int) -> void:
	if _fx_container == null or target_player == null:
		return
	var stream_wisps: Array[Dictionary] = []
	var glow_col: Color = Color(0.30, 0.98, 0.72)

	for i: int in range(8):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _wisp_mesh
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.76, 1.0, 0.90)
		mat.emission_enabled = true
		mat.emission = glow_col
		mat.emission_energy_multiplier = 3.8
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = mat
		_fx_container.add_child(mi)
		mi.global_position = from_pos

		var az: float = (float(i) / 8.0) * TAU + randf_range(-0.2, 0.2)
		var out_dir: Vector3 = Vector3(cos(az), randf_range(0.35, 1.15), sin(az)).normalized()
		stream_wisps.append({
			"node": mi,
			"scatter_pos": from_pos + out_dir * randf_range(0.95, 1.65),
			"start_pos": from_pos,
			"delay": float(i) * 0.035,
			"curve_side": Vector3(-sin(az), 0.35, cos(az)) * randf_range(0.6, 1.2),
		})

	var lt: OmniLight3D = OmniLight3D.new()
	lt.light_color = glow_col
	lt.light_energy = 3.5
	lt.omni_range = 6.5
	_fx_container.add_child(lt)
	lt.global_position = from_pos
	_flashes.append({"light": lt, "age": 0.0, "life": 0.35, "energy": 3.5})

	_soul_streams.append({
		"wisps": stream_wisps,
		"target": target_player,
		"amount": souls_amount,
		"age": 0.0,
		"total_life": 0.95,
		"delivered": false,
	})


func _update_sparks(delta: float) -> void:
	var alive: Array[Dictionary] = []
	for s: Dictionary in _sparks:
		var raw_node: Variant = s["node"]
		if not is_instance_valid(raw_node):
			continue
		var mi: MeshInstance3D = raw_node as MeshInstance3D
		var age: float = float(s["age"]) + delta
		var life: float = float(s["life"])
		if age >= life:
			mi.queue_free()
			continue
		var vel: Vector3 = s["vel"] as Vector3
		vel.y -= 14.0 * delta
		vel *= maxf(0.0, 1.0 - 2.6 * delta)
		mi.global_position += vel * delta
		if vel.length_squared() > 0.05:
			mi.look_at(mi.global_position + vel, Vector3.UP)
		var t: float = 1.0 - age / life
		mi.scale = Vector3(t, t, lerpf(0.35, 1.25, t))
		(s["mat"] as StandardMaterial3D).albedo_color.a = t
		s["vel"] = vel
		s["age"] = age
		alive.append(s)
	_sparks = alive


func _update_dust(delta: float) -> void:
	var alive: Array[Dictionary] = []
	for d: Dictionary in _dust_puffs:
		var raw_node: Variant = d["node"]
		if not is_instance_valid(raw_node):
			continue
		var mi: MeshInstance3D = raw_node as MeshInstance3D
		var age: float = float(d["age"]) + delta
		var life: float = float(d["life"])
		if age >= life:
			mi.queue_free()
			continue
		var p: float = age / life
		var vel: Vector3 = d["vel"] as Vector3
		vel *= maxf(0.0, 1.0 - 3.2 * delta)
		mi.global_position += vel * delta
		var sc: float = float(d["s0"]) * lerpf(0.7, 2.0, p)
		mi.scale = Vector3.ONE * sc
		(d["mat"] as StandardMaterial3D).albedo_color.a = (1.0 - p) * 0.28
		d["vel"] = vel
		d["age"] = age
		alive.append(d)
	_dust_puffs = alive


func _update_flashes(delta: float) -> void:
	var alive: Array[Dictionary] = []
	for f: Dictionary in _flashes:
		var raw_lt: Variant = f["light"]
		if not is_instance_valid(raw_lt):
			continue
		var lt: OmniLight3D = raw_lt as OmniLight3D
		var age: float = float(f["age"]) + delta
		var life: float = float(f["life"])
		if age >= life:
			lt.queue_free()
			continue
		var t: float = 1.0 - age / life
		lt.light_energy = float(f["energy"]) * t * t
		f["age"] = age
		alive.append(f)
	_flashes = alive


func _update_soul_streams(delta: float) -> void:
	var alive: Array[Dictionary] = []
	for st: Dictionary in _soul_streams:
		var age: float = float(st["age"]) + delta
		var target_raw: Variant = st["target"]
		var target: Node3D = (target_raw as Node3D) if is_instance_valid(target_raw) else null
		var goal: Vector3 = (target.global_position + Vector3(0.0, 1.15, 0.0)) if target != null else Vector3.ZERO
		var all_done: bool = true

		for w: Dictionary in st["wisps"]:
			var mi_raw: Variant = w["node"]
			if not is_instance_valid(mi_raw):
				continue
			var mi: MeshInstance3D = mi_raw as MeshInstance3D
			var wt: float = age - float(w["delay"])
			if wt < 0.0:
				all_done = false
				continue
			var dur: float = 0.72
			var p: float = clampf(wt / dur, 0.0, 1.0)
			if p >= 1.0:
				mi.queue_free()
				w["node"] = null
				continue
			all_done = false
			var start_p: Vector3 = w["start_pos"] as Vector3
			var scat_p: Vector3 = w["scatter_pos"] as Vector3
			var side_c: Vector3 = w["curve_side"] as Vector3
			if p < 0.30:
				var e: float = 1.0 - pow(1.0 - p / 0.30, 2.0)
				mi.global_position = start_p.lerp(scat_p, e)
				mi.scale = Vector3.ONE * lerpf(0.6, 1.25, e)
			else:
				var h: float = (p - 0.30) / 0.70
				var ease_h: float = h * h
				var arc: Vector3 = side_c * sin(h * PI)
				mi.global_position = scat_p.lerp(goal, ease_h) + arc
				mi.scale = Vector3.ONE * lerpf(1.25, 0.35, h)

		if not bool(st["delivered"]) and age >= 0.62:
			st["delivered"] = true
			if target != null and is_instance_valid(target):
				spawn_sparks(goal, Color(0.32, 0.98, 0.72), 8, 4.0, 3.8)
				if target.has_method("on_enemy_souls_absorbed"):
					target.call("on_enemy_souls_absorbed", int(st["amount"]))

		if all_done or age > 1.8:
			for w: Dictionary in st["wisps"]:
				var mi2_raw: Variant = w["node"]
				if is_instance_valid(mi2_raw):
					(mi2_raw as Node).queue_free()
				w["node"] = null
		else:
			st["age"] = age
			alive.append(st)
	_soul_streams = alive


func _make_trail_instance(node_name: String, im: ImmediateMesh) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.top_level = true
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mi.material_override = mat
	return mi
