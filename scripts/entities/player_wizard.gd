class_name PlayerWizard
extends Node3D

signal hp_changed(hp: float, max_hp: float)
signal xp_changed(xp: float, xp_needed: float, level: int)
signal level_up_ready(new_level: int)
signal player_died()

var level: int = 1
var xp: float = 0.0
var xp_needed: float = 7.0
var max_hp: float = 100.0
var hp: float = 100.0
var invuln_timer: float = 0.0
var shield_active: bool = false
var alive: bool = true
var move_dir: Vector3 = Vector3.ZERO
var facing_angle: float = 0.0
var sprint_boost_timer: float = 0.0
var max_loop_combo: int = 0

var base_speed: float = 7.4
var base_magnet: float = 3.6

var upgrades: Dictionary = {} # upgrade_id -> int level (1..4)

var _visual_root: Node3D
var _hat_pivot: Node3D
var _boot_l: MeshInstance3D
var _boot_r: MeshInstance3D
var _staff_pivot: Node3D
var _chalk_tip_marker: Marker3D
var _chalk_tip_mesh: MeshInstance3D
var _chalk_tip_mat: StandardMaterial3D
var _shield_ring: MeshInstance3D
var _eye_l: MeshInstance3D
var _eye_r: MeshInstance3D
var _hp_bar_fill: MeshInstance3D
var _hp_bar_root: Node3D
var _cast_recoil: float = 0.0
var _walk_phase: float = 0.0
var _blink_timer: float = 2.6
var _hit_flash_timer: float = 0.0
var _cloak_mat: StandardMaterial3D
var _dust_cd: float = 0.0

func setup(shadow_tex: GradientTexture2D) -> void:
	_build_apprentice_rig(shadow_tex)
	reset_run()

func _build_apprentice_rig(shadow_tex: GradientTexture2D) -> void:
	# Crisp contact drop shadow on sunlit sandstone
	var sh := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(1.55, 1.55)
	var shmat := StandardMaterial3D.new()
	shmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shmat.albedo_texture = shadow_tex
	shmat.albedo_color = Color(0.10, 0.11, 0.16, 0.42)
	sh.mesh = sq
	sh.material_override = shmat
	sh.rotation_degrees.x = -90.0
	sh.position.y = 0.022
	add_child(sh)

	# Compact diegetic HP bar
	_hp_bar_root = Node3D.new()
	_hp_bar_root.position = Vector3(0.0, 2.55, 0.0)
	var bg := MeshInstance3D.new()
	var bgm := QuadMesh.new()
	bgm.size = Vector2(1.36, 0.16)
	var bgmat := StandardMaterial3D.new()
	bgmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bgmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bgmat.no_depth_test = true
	bgmat.albedo_color = Color(0.12, 0.13, 0.17, 0.92)
	bg.mesh = bgm
	bg.material_override = bgmat
	_hp_bar_root.add_child(bg)

	_hp_bar_fill = MeshInstance3D.new()
	var fm := QuadMesh.new()
	fm.size = Vector2(1.26, 0.10)
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fmat.no_depth_test = true
	fmat.albedo_color = Color(0.85, 0.31, 0.20)
	_hp_bar_fill.mesh = fm
	_hp_bar_fill.material_override = fmat
	_hp_bar_fill.position = Vector3(0.0, 0.0, 0.01)
	_hp_bar_root.add_child(_hp_bar_fill)
	add_child(_hp_bar_root)

	_visual_root = Node3D.new()
	add_child(_visual_root)

	# Painted ceramic materials (vermilion cloak, ivory trim, charcoal ink, brass)
	_cloak_mat = StandardMaterial3D.new()
	_cloak_mat.albedo_color = Color(0.85, 0.31, 0.20) # Vermilion terracotta
	_cloak_mat.roughness = 0.68

	var ivory_mat := StandardMaterial3D.new()
	ivory_mat.albedo_color = Color(0.97, 0.94, 0.86)
	ivory_mat.roughness = 0.72

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.88, 0.66, 0.22)
	brass_mat.metallic = 0.48
	brass_mat.roughness = 0.34

	var ink_mat := StandardMaterial3D.new()
	ink_mat.albedo_color = Color(0.12, 0.13, 0.17)
	ink_mat.roughness = 0.74

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.98, 0.84, 0.72)
	skin_mat.roughness = 0.68

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.36, 0.24, 0.16)
	wood_mat.roughness = 0.78

	# Charcoal ceramic boots
	var bm := CapsuleMesh.new()
	bm.radius = 0.13
	bm.height = 0.32
	_boot_l = MeshInstance3D.new()
	_boot_l.mesh = bm
	_boot_l.material_override = ink_mat
	_boot_l.position = Vector3(-0.18, 0.14, 0.04)
	_boot_l.rotation_degrees.x = 75.0
	_visual_root.add_child(_boot_l)

	_boot_r = MeshInstance3D.new()
	_boot_r.mesh = bm
	_boot_r.material_override = ink_mat
	_boot_r.position = Vector3(0.18, 0.14, 0.04)
	_boot_r.rotation_degrees.x = 75.0
	_visual_root.add_child(_boot_r)

	# Bell-shaped ceramic cloak + ivory hem & collar
	var cloak := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 0.52
	cm.height = 0.82
	cm.radial_segments = 16
	cloak.mesh = cm
	cloak.material_override = _cloak_mat
	cloak.position.y = 0.57
	_visual_root.add_child(cloak)

	var hem := MeshInstance3D.new()
	var hm := TorusMesh.new()
	hm.inner_radius = 0.44
	hm.outer_radius = 0.53
	hem.mesh = hm
	hem.material_override = ivory_mat
	hem.position.y = 0.20
	_visual_root.add_child(hem)

	var collar := MeshInstance3D.new()
	var clm := TorusMesh.new()
	clm.inner_radius = 0.21
	clm.outer_radius = 0.35
	collar.mesh = clm
	collar.material_override = ivory_mat
	collar.position.y = 0.95
	_visual_root.add_child(collar)

	# Head & crisp ink eyes
	var head := MeshInstance3D.new()
	var hdm := SphereMesh.new()
	hdm.radius = 0.36
	hdm.height = 0.68
	hdm.radial_segments = 16
	hdm.rings = 10
	head.mesh = hdm
	head.material_override = skin_mat
	head.position.y = 1.25
	_visual_root.add_child(head)

	var em := SphereMesh.new()
	em.radius = 0.072
	em.height = 0.144
	_eye_l = MeshInstance3D.new()
	_eye_l.mesh = em
	_eye_l.material_override = ink_mat
	_eye_l.position = Vector3(-0.13, 1.26, -0.32)
	_visual_root.add_child(_eye_l)

	_eye_r = MeshInstance3D.new()
	_eye_r.mesh = em
	_eye_r.material_override = ink_mat
	_eye_r.position = Vector3(0.13, 1.26, -0.32)
	_visual_root.add_child(_eye_r)

	# Sculpted Vermilion Cone Hat with Brass Band
	_hat_pivot = Node3D.new()
	_hat_pivot.position = Vector3(0.0, 1.48, 0.0)
	_visual_root.add_child(_hat_pivot)

	var brim := MeshInstance3D.new()
	var brm := CylinderMesh.new()
	brm.top_radius = 0.74
	brm.bottom_radius = 0.80
	brm.height = 0.09
	brm.radial_segments = 18
	brim.mesh = brm
	brim.material_override = _cloak_mat
	_hat_pivot.add_child(brim)

	var band := MeshInstance3D.new()
	var bnd := CylinderMesh.new()
	bnd.top_radius = 0.42
	bnd.bottom_radius = 0.45
	bnd.height = 0.14
	bnd.radial_segments = 16
	band.mesh = bnd
	band.material_override = brass_mat
	band.position.y = 0.08
	_hat_pivot.add_child(band)

	var cone := MeshInstance3D.new()
	var cnm := CylinderMesh.new()
	cnm.top_radius = 0.03
	cnm.bottom_radius = 0.43
	cnm.height = 0.92
	cnm.radial_segments = 14
	cone.mesh = cnm
	cone.material_override = _cloak_mat
	cone.position = Vector3(0.0, 0.52, 0.12)
	cone.rotation_degrees.x = 18.0
	_hat_pivot.add_child(cone)

	# Oversized Chalk-Drawing Staff angled so its chalk stick drags right behind the apprentice!
	_staff_pivot = Node3D.new()
	_staff_pivot.position = Vector3(0.32, 0.78, -0.18)
	_staff_pivot.rotation_degrees.y = 18.0
	_visual_root.add_child(_staff_pivot)

	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.06
	sm.bottom_radius = 0.065
	sm.height = 1.75
	sm.radial_segments = 8
	shaft.mesh = sm
	shaft.material_override = wood_mat
	shaft.position = Vector3(0.0, -0.10, 0.35)
	shaft.rotation_degrees.x = 46.0
	_staff_pivot.add_child(shaft)

	var ferrule := MeshInstance3D.new()
	var frm := CylinderMesh.new()
	frm.top_radius = 0.09
	frm.bottom_radius = 0.10
	frm.height = 0.22
	frm.radial_segments = 10
	ferrule.mesh = frm
	ferrule.material_override = brass_mat
	ferrule.position = Vector3(0.0, -0.52, 0.78)
	ferrule.rotation_degrees.x = 46.0
	_staff_pivot.add_child(ferrule)

	_chalk_tip_mat = StandardMaterial3D.new()
	_chalk_tip_mat.albedo_color = Color(0.95, 0.80, 0.32)
	_chalk_tip_mat.roughness = 0.82
	_chalk_tip_mesh = MeshInstance3D.new()
	var ctm := CylinderMesh.new()
	ctm.top_radius = 0.085
	ctm.bottom_radius = 0.05
	ctm.height = 0.28
	ctm.radial_segments = 8
	_chalk_tip_mesh.mesh = ctm
	_chalk_tip_mesh.material_override = _chalk_tip_mat
	_chalk_tip_mesh.position = Vector3(0.0, -0.68, 0.94)
	_chalk_tip_mesh.rotation_degrees.x = 46.0
	_staff_pivot.add_child(_chalk_tip_mesh)

	_chalk_tip_marker = Marker3D.new()
	_chalk_tip_marker.position = Vector3(0.0, -0.76, 1.02)
	_staff_pivot.add_child(_chalk_tip_marker)

	# Porcelain Kiln-Armor Orbital Plates (when kiln_armor unlocked)
	_shield_ring = MeshInstance3D.new()
	var srm := TorusMesh.new()
	srm.inner_radius = 0.92
	srm.outer_radius = 1.04
	srm.rings = 20
	srm.ring_segments = 6
	_shield_ring.mesh = srm
	_shield_ring.material_override = ivory_mat
	_shield_ring.position.y = 0.55
	_shield_ring.visible = false
	add_child(_shield_ring)

func get_chalk_tip_world_pos() -> Vector3:
	if _chalk_tip_marker and _chalk_tip_marker.is_inside_tree():
		var p := _chalk_tip_marker.global_position
		return Vector3(p.x, 0.035, p.z)
	return Vector3(global_position.x, 0.035, global_position.z)

func reset_run() -> void:
	position = Vector3.ZERO
	level = 1
	xp = 0.0
	xp_needed = 7.0
	max_hp = 100.0
	hp = max_hp
	invuln_timer = 0.0
	shield_active = false
	alive = true
	move_dir = Vector3.ZERO
	facing_angle = 0.0
	sprint_boost_timer = 0.0
	max_loop_combo = 0
	upgrades = {}
	if _shield_ring:
		_shield_ring.visible = false
	if _chalk_tip_mat:
		_chalk_tip_mat.albedo_color = Color(0.95, 0.80, 0.32)
	_update_hp_bar()
	hp_changed.emit(hp, max_hp)
	xp_changed.emit(xp, xp_needed, level)

func get_upgrade_level(id: String) -> int:
	return int(upgrades.get(id, 0))

func get_move_speed() -> float:
	var mc := get_upgrade_level("master_chalk")
	var mult := 1.0 + 0.14 * float(mc)
	if sprint_boost_timer > 0.0:
		mult += 0.32
	return base_speed * mult

func get_magnet_radius() -> float:
	var mc := get_upgrade_level("master_chalk")
	return base_magnet * (1.0 + (0.85 if mc >= 2 else 0.0))

func trigger_cast_recoil() -> void:
	_cast_recoil = 1.0

func trigger_sprint_boost() -> void:
	if get_upgrade_level("master_chalk") >= 4:
		sprint_boost_timer = 2.0

func set_shield_visual(active: bool) -> void:
	shield_active = active
	if _shield_ring:
		_shield_ring.visible = active

func apply_upgrade(id: String) -> void:
	var cur := get_upgrade_level(id)
	var max_lv := int(GameData.UPGRADE_DEFS[id]["max_lv"])
	upgrades[id] = mini(cur + 1, max_lv)
	if id == "ember_chalk" and _chalk_tip_mat:
		_chalk_tip_mat.albedo_color = Color(0.92, 0.32, 0.18)
	elif id == "kiln_armor":
		var bonus := 30.0 if upgrades[id] <= 2 else (40.0 if upgrades[id] == 3 else 50.0)
		max_hp += bonus
		hp = minf(hp + bonus + 15.0, max_hp)
		_update_hp_bar()
		hp_changed.emit(hp, max_hp)

func gain_xp(amount: float) -> void:
	if not alive:
		return
	xp += amount
	while xp >= xp_needed:
		xp -= xp_needed
		level += 1
		xp_needed = roundf(7.0 + float(level - 1) * 5.0 + pow(float(level - 1), 1.32) * 1.35)
		xp_changed.emit(xp, xp_needed, level)
		level_up_ready.emit(level)
		return
	xp_changed.emit(xp, xp_needed, level)

func heal(amount: float) -> void:
	if not alive:
		return
	hp = minf(hp + amount, max_hp)
	_update_hp_bar()
	hp_changed.emit(hp, max_hp)

func take_damage(amount: float) -> bool:
	if not alive or invuln_timer > 0.0:
		return false
	if shield_active:
		shield_active = false
		if _shield_ring:
			_shield_ring.visible = false
		invuln_timer = 0.7
		SoundManager.play_shield_block()
		return true
	hp = maxf(0.0, hp - amount)
	invuln_timer = 0.6
	_hit_flash_timer = 0.15
	_update_hp_bar()
	hp_changed.emit(hp, max_hp)
	SoundManager.play_player_hurt()
	if hp <= 0.0:
		alive = false
		player_died.emit()
	return false

func _update_hp_bar() -> void:
	if not _hp_bar_fill:
		return
	var ratio := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	_hp_bar_fill.scale.x = maxf(ratio, 0.001)
	_hp_bar_fill.position.x = -(1.0 - ratio) * 0.63

func update_wizard(delta: float, input_vec: Vector2, is_playing: bool, vfx: VFXManager = null) -> void:
	if _hp_bar_root:
		_hp_bar_root.visible = is_playing
	if invuln_timer > 0.0:
		invuln_timer -= delta
	if sprint_boost_timer > 0.0:
		sprint_boost_timer -= delta

	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		_cloak_mat.albedo_color = Color(1.0, 0.96, 0.90)
	else:
		_cloak_mat.albedo_color = Color(0.85, 0.31, 0.20)

	var armor_lv := get_upgrade_level("kiln_armor")
	if is_playing and alive and armor_lv >= 3 and hp < max_hp:
		hp = minf(hp + 1.2 * delta, max_hp)
		_update_hp_bar()
		hp_changed.emit(hp, max_hp)

	# Instant zero-latency movement clamped inside the circular sandstone courtyard
	var moving := false
	if is_playing and alive and input_vec.length() > 0.03:
		moving = true
		var dir := Vector3(input_vec.x, 0.0, input_vec.y)
		var mag := minf(dir.length(), 1.0)
		dir = dir.normalized()
		move_dir = dir
		var next_pos := global_position + dir * get_move_speed() * mag * delta
		var r_lim := ArenaBuilder.ARENA_RADIUS - 0.85
		var flat := Vector2(next_pos.x, next_pos.z)
		if flat.length() > r_lim:
			flat = flat.normalized() * r_lim
			next_pos.x = flat.x
			next_pos.z = flat.y
		global_position = next_pos
		var target_ang := atan2(-dir.x, -dir.z)
		facing_angle = lerp_angle(facing_angle, target_ang, clampf(delta * 20.0, 0.0, 1.0))
		_walk_phase += delta * (11.0 + mag * 5.0)

		_dust_cd -= delta
		if _dust_cd <= 0.0 and vfx != null:
			_dust_cd = 0.14
			vfx.spawn_sparks(get_chalk_tip_world_pos() + Vector3(0, 0.06, 0), _chalk_tip_mat.albedo_color, 1, 1.6, 0.55)
			SoundManager.play_chalk_tick()
	else:
		move_dir = Vector3.ZERO
		_walk_phase += delta * 2.4

	if _visual_root:
		_visual_root.rotation.y = facing_angle
		if moving:
			_visual_root.position.y = absf(sin(_walk_phase)) * 0.18
			_visual_root.rotation.z = sin(_walk_phase) * 0.07
			_visual_root.rotation.x = 0.13
			_boot_l.rotation_degrees.x = 75.0 + sin(_walk_phase) * 34.0
			_boot_r.rotation_degrees.x = 75.0 - sin(_walk_phase) * 34.0
		else:
			_visual_root.position.y = sin(_walk_phase) * 0.035
			_visual_root.rotation.z = lerpf(_visual_root.rotation.z, 0.0, delta * 10.0)
			_visual_root.rotation.x = lerpf(_visual_root.rotation.x, 0.0, delta * 10.0)
			_boot_l.rotation_degrees.x = 75.0
			_boot_r.rotation_degrees.x = 75.0

	if _hat_pivot:
		_hat_pivot.rotation.x = lerpf(_hat_pivot.rotation.x, 0.15 if moving else 0.02, delta * 9.0)

	if _staff_pivot:
		if _cast_recoil > 0.0:
			_cast_recoil = maxf(0.0, _cast_recoil - delta * 6.0)
		_staff_pivot.rotation.x = -0.22 * _cast_recoil

	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.6, 4.8)
	var bsc := 0.15 if _blink_timer < 0.11 else 1.0
	if _eye_l and _eye_r:
		_eye_l.scale.y = bsc
		_eye_r.scale.y = bsc

	if _shield_ring and _shield_ring.visible:
		_shield_ring.rotate_y(delta * 2.2)
