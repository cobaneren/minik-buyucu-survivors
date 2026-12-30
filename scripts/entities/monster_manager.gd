class_name MonsterManager
extends Node3D

signal boss_spawned(boss_name: String, max_hp: float)
signal boss_hp_changed(hp: float, max_hp: float)
signal boss_defeated(pos: Vector3)
signal monster_killed(total_kills: int)

const MAX_MONSTERS := 140
const MAX_ENEMY_BULLETS := 28

var grid: SpatialGrid = SpatialGrid.new(3.0)
var positions: PackedVector3Array = PackedVector3Array()
var alive: PackedByteArray = PackedByteArray()

var _pool: Array[Dictionary] = []
var _bullets: Array[Dictionary] = []
var _active_boss_idx: int = -1
var _flash_mat: StandardMaterial3D
var _slow_tint_mat: StandardMaterial3D
var _shared_mats: Dictionary = {}
var _vfx: VFXManager
var _halo_tex: GradientTexture2D
var _player_kills: int = 0

var _spawn_timer: float = 0.0
var _next_boss_time: float = 75.0
var _boss_tier: int = 0

const ARCHETYPES := {
	"slime": {"hp": 20.0, "speed": 2.35, "dmg": 10.0, "radius": 0.56, "xp": 1, "xp_kind": 0, "kb_res": 0.0},
	"shroom": {"hp": 16.0, "speed": 3.25, "dmg": 9.0, "radius": 0.50, "xp": 1, "xp_kind": 0, "kb_res": 0.0},
	"bat": {"hp": 26.0, "speed": 3.85, "dmg": 11.0, "radius": 0.52, "xp": 5, "xp_kind": 1, "kb_res": 0.1},
	"skeleton": {"hp": 68.0, "speed": 2.15, "dmg": 18.0, "radius": 0.68, "xp": 5, "xp_kind": 1, "kb_res": 0.55},
	"wraith": {"hp": 44.0, "speed": 2.65, "dmg": 14.0, "radius": 0.60, "xp": 20, "xp_kind": 2, "kb_res": 0.2},
	"boss": {"hp": 1200.0, "speed": 2.35, "dmg": 26.0, "radius": 1.65, "xp": 20, "xp_kind": 2, "kb_res": 0.96}
}

func setup(vfx: VFXManager, halo_tex: GradientTexture2D) -> void:
	_vfx = vfx
	_halo_tex = halo_tex
	positions.resize(MAX_MONSTERS)
	alive.resize(MAX_MONSTERS)
	alive.fill(0)

	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = Color(1.0, 0.98, 0.92)

	_slow_tint_mat = StandardMaterial3D.new()
	_slow_tint_mat.albedo_color = Color(0.42, 0.88, 1.0)
	_slow_tint_mat.emission_enabled = true
	_slow_tint_mat.emission = Color(0.28, 0.78, 1.0) * 0.65
	_slow_tint_mat.roughness = 0.25

	_init_materials()
	_init_monster_pool()
	_init_bullet_pool()

func _init_materials() -> void:
	var make_m := func(col: Color, rough: float, em_str: float = 0.0) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		if em_str > 0.0:
			m.emission_enabled = true
			m.emission = col * em_str
		return m

	_shared_mats["slime"] = make_m.call(Color(0.20, 0.86, 0.44), 0.18, 0.18)
	_shared_mats["slime_eye"] = make_m.call(Color(0.08, 0.12, 0.10), 0.2, 0.0)
	_shared_mats["shroom_cap"] = make_m.call(Color(0.92, 0.26, 0.30), 0.52, 0.12)
	_shared_mats["shroom_stem"] = make_m.call(Color(0.94, 0.88, 0.76), 0.8, 0.0)
	_shared_mats["bat_body"] = make_m.call(Color(0.28, 0.20, 0.42), 0.55, 0.08)
	_shared_mats["bat_eye"] = make_m.call(Color(1.0, 0.78, 0.20), 0.2, 1.4)
	_shared_mats["bone"] = make_m.call(Color(0.90, 0.88, 0.80), 0.6, 0.0)
	_shared_mats["iron"] = make_m.call(Color(0.42, 0.48, 0.58), 0.35, 0.0)
	_shared_mats["cyan_glow"] = make_m.call(Color(0.35, 0.96, 1.0), 0.2, 1.5)
	_shared_mats["wraith"] = make_m.call(Color(0.22, 0.15, 0.34), 0.6, 0.1)
	_shared_mats["magenta_glow"] = make_m.call(Color(1.0, 0.32, 0.78), 0.2, 1.5)
	_shared_mats["boss_stone"] = make_m.call(Color(0.24, 0.20, 0.36), 0.48, 0.12)
	_shared_mats["boss_gold"] = make_m.call(Color(1.0, 0.78, 0.22), 0.28, 0.65)
	_shared_mats["boss_crystal"] = make_m.call(Color(1.0, 0.28, 0.48), 0.18, 1.65)

func _init_monster_pool() -> void:
	for i in range(MAX_MONSTERS):
		var root := Node3D.new()
		root.visible = false
		add_child(root)
		_pool.append({
			"idx": i,
			"root": root,
			"visual": null,
			"meshes": [],
			"orig_mats": [],
			"kind": "slime",
			"hp": 10.0,
			"max_hp": 10.0,
			"speed": 2.0,
			"dmg": 10.0,
			"radius": 0.5,
			"xp": 1,
			"xp_kind": 0,
			"kb_res": 0.0,
			"kb_vel": Vector3.ZERO,
			"flash_t": 0.0,
			"slow_t": 0.0,
			"freeze_t": 0.0,
			"shoot_t": 0.0,
			"slam_t": 0.0,
			"slam_ring": null,
			"slam_charge": 0.0,
			"bob": randf_range(0.0, TAU),
			"age": 0.0,
			"wing_l": null,
			"wing_r": null,
			"built_kind": ""
		})

func _init_bullet_pool() -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	sm.radial_segments = 10
	sm.rings = 6
	var qm := QuadMesh.new()
	qm.size = Vector2(1.25, 1.25)
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = Color(1.0, 0.26, 0.42)
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	hmat.albedo_texture = _halo_tex
	hmat.albedo_color = Color(1.0, 0.22, 0.40, 0.72)
	for i in range(MAX_ENEMY_BULLETS):
		var root := Node3D.new()
		var core := MeshInstance3D.new()
		core.mesh = sm
		core.material_override = bmat
		var halo := MeshInstance3D.new()
		halo.mesh = qm
		halo.material_override = hmat
		root.add_child(core)
		root.add_child(halo)
		root.visible = false
		add_child(root)
		_bullets.append({"node": root, "active": false, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "life": 0.0, "dmg": 14.0})

func _build_visual_for(m: Dictionary, kind: String) -> void:
	if m.built_kind == kind and m.visual != null:
		return
	var root: Node3D = m.root
	for ch in root.get_children():
		ch.queue_free()
	var vis := Node3D.new()
	root.add_child(vis)
	var meshes: Array = []
	var orig_mats: Array = []
	m.wing_l = null
	m.wing_r = null
	m.slam_ring = null

	var add_part := func(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = pos
		mi.rotation_degrees = rot
		mi.scale = scl
		parent.add_child(mi)
		meshes.append(mi)
		orig_mats.append(mat)
		return mi

	match kind:
		"slime":
			var body := SphereMesh.new()
			body.radius = 0.54
			body.height = 0.80
			body.radial_segments = 12
			body.rings = 7
			add_part.call(vis, body, _shared_mats["slime"], Vector3(0, 0.36, 0))
			var inner := SphereMesh.new()
			inner.radius = 0.28
			inner.height = 0.42
			add_part.call(vis, inner, _shared_mats["cyan_glow"], Vector3(0, 0.34, 0.04))
			var em := SphereMesh.new()
			em.radius = 0.08
			em.height = 0.16
			add_part.call(vis, em, _shared_mats["slime_eye"], Vector3(-0.19, 0.44, -0.45))
			add_part.call(vis, em, _shared_mats["slime_eye"], Vector3(0.19, 0.44, -0.45))
		"shroom":
			var stem := CylinderMesh.new()
			stem.top_radius = 0.24
			stem.bottom_radius = 0.28
			stem.height = 0.48
			stem.radial_segments = 8
			add_part.call(vis, stem, _shared_mats["shroom_stem"], Vector3(0, 0.24, 0))
			var cap := SphereMesh.new()
			cap.radius = 0.48
			cap.height = 0.44
			cap.radial_segments = 12
			cap.rings = 6
			add_part.call(vis, cap, _shared_mats["shroom_cap"], Vector3(0, 0.58, 0))
			var spot := SphereMesh.new()
			spot.radius = 0.11
			spot.height = 0.12
			add_part.call(vis, spot, _shared_mats["shroom_stem"], Vector3(-0.18, 0.76, -0.15))
			add_part.call(vis, spot, _shared_mats["shroom_stem"], Vector3(0.20, 0.74, 0.12))
			add_part.call(vis, spot, _shared_mats["shroom_stem"], Vector3(0.0, 0.79, -0.22))
			var eye := SphereMesh.new()
			eye.radius = 0.065
			eye.height = 0.13
			add_part.call(vis, eye, _shared_mats["slime_eye"], Vector3(-0.11, 0.32, -0.25))
			add_part.call(vis, eye, _shared_mats["slime_eye"], Vector3(0.11, 0.32, -0.25))
		"bat":
			var body := SphereMesh.new()
			body.radius = 0.32
			body.height = 0.62
			body.radial_segments = 10
			body.rings = 6
			add_part.call(vis, body, _shared_mats["bat_body"], Vector3(0, 1.05, 0))
			var ear := CylinderMesh.new()
			ear.top_radius = 0.02
			ear.bottom_radius = 0.09
			ear.height = 0.24
			ear.radial_segments = 4
			add_part.call(vis, ear, _shared_mats["bat_body"], Vector3(-0.16, 1.38, -0.04), Vector3(0, 0, 18))
			add_part.call(vis, ear, _shared_mats["bat_body"], Vector3(0.16, 1.38, -0.04), Vector3(0, 0, -18))
			var wm := BoxMesh.new()
			wm.size = Vector3(0.66, 0.07, 0.36)
			m.wing_l = add_part.call(vis, wm, _shared_mats["bat_body"], Vector3(-0.48, 1.12, 0.0), Vector3(0, 0, 15))
			m.wing_r = add_part.call(vis, wm, _shared_mats["bat_body"], Vector3(0.48, 1.12, 0.0), Vector3(0, 0, -15))
			var em := SphereMesh.new()
			em.radius = 0.07
			em.height = 0.14
			add_part.call(vis, em, _shared_mats["bat_eye"], Vector3(-0.12, 1.10, -0.26))
			add_part.call(vis, em, _shared_mats["bat_eye"], Vector3(0.12, 1.10, -0.26))
		"skeleton":
			var torso := BoxMesh.new()
			torso.size = Vector3(0.60, 0.64, 0.44)
			add_part.call(vis, torso, _shared_mats["iron"], Vector3(0, 0.48, 0))
			var skull := SphereMesh.new()
			skull.radius = 0.35
			skull.height = 0.64
			skull.radial_segments = 10
			skull.rings = 6
			add_part.call(vis, skull, _shared_mats["bone"], Vector3(0, 1.04, 0))
			var helm := CylinderMesh.new()
			helm.top_radius = 0.28
			helm.bottom_radius = 0.39
			helm.height = 0.28
			helm.radial_segments = 8
			add_part.call(vis, helm, _shared_mats["iron"], Vector3(0, 1.26, 0))
			var horn := CylinderMesh.new()
			horn.top_radius = 0.02
			horn.bottom_radius = 0.08
			horn.height = 0.34
			horn.radial_segments = 5
			add_part.call(vis, horn, _shared_mats["boss_gold"], Vector3(-0.34, 1.40, 0.0), Vector3(0, 0, 46))
			add_part.call(vis, horn, _shared_mats["boss_gold"], Vector3(0.34, 1.40, 0.0), Vector3(0, 0, -46))
			var shield := BoxMesh.new()
			shield.size = Vector3(0.16, 0.68, 0.58)
			add_part.call(vis, shield, _shared_mats["iron"], Vector3(-0.44, 0.56, -0.18))
			var em := SphereMesh.new()
			em.radius = 0.075
			em.height = 0.15
			add_part.call(vis, em, _shared_mats["cyan_glow"], Vector3(-0.12, 1.02, -0.30))
			add_part.call(vis, em, _shared_mats["cyan_glow"], Vector3(0.12, 1.02, -0.30))
		"wraith":
			var robe := CylinderMesh.new()
			robe.top_radius = 0.22
			robe.bottom_radius = 0.54
			robe.height = 1.08
			robe.radial_segments = 10
			add_part.call(vis, robe, _shared_mats["wraith"], Vector3(0, 0.78, 0))
			var hood := SphereMesh.new()
			hood.radius = 0.33
			hood.height = 0.64
			hood.radial_segments = 10
			hood.rings = 6
			add_part.call(vis, hood, _shared_mats["wraith"], Vector3(0, 1.34, 0))
			var core := SphereMesh.new()
			core.radius = 0.20
			core.height = 0.40
			add_part.call(vis, core, _shared_mats["magenta_glow"], Vector3(0, 0.90, -0.26))
		"boss":
			var torso := BoxMesh.new()
			torso.size = Vector3(2.3, 2.2, 1.6)
			add_part.call(vis, torso, _shared_mats["boss_stone"], Vector3(0, 1.48, 0))
			var chest_core := SphereMesh.new()
			chest_core.radius = 0.48
			chest_core.height = 0.96
			add_part.call(vis, chest_core, _shared_mats["boss_crystal"], Vector3(0, 1.55, -0.78))
			var head := BoxMesh.new()
			head.size = Vector3(1.2, 1.05, 1.1)
			add_part.call(vis, head, _shared_mats["boss_stone"], Vector3(0, 2.90, -0.1))
			var crown := CylinderMesh.new()
			crown.top_radius = 0.82
			crown.bottom_radius = 0.64
			crown.height = 0.44
			crown.radial_segments = 6
			add_part.call(vis, crown, _shared_mats["boss_gold"], Vector3(0, 3.56, -0.1))
			var sh_crys := CylinderMesh.new()
			sh_crys.top_radius = 0.04
			sh_crys.bottom_radius = 0.50
			sh_crys.height = 1.55
			sh_crys.radial_segments = 5
			add_part.call(vis, sh_crys, _shared_mats["boss_crystal"], Vector3(-1.42, 2.40, 0.0), Vector3(0, 0, 28))
			add_part.call(vis, sh_crys, _shared_mats["boss_crystal"], Vector3(1.42, 2.40, 0.0), Vector3(0, 0, -28))
			var em := SphereMesh.new()
			em.radius = 0.17
			em.height = 0.34
			add_part.call(vis, em, _shared_mats["boss_crystal"], Vector3(-0.30, 2.95, -0.62))
			add_part.call(vis, em, _shared_mats["boss_crystal"], Vector3(0.30, 2.95, -0.62))
			# Telegraph ring under boss
			var tr := MeshInstance3D.new()
			var tq := TorusMesh.new()
			tq.inner_radius = 0.88
			tq.outer_radius = 1.0
			tq.rings = 24
			tr.mesh = tq
			var tmat := StandardMaterial3D.new()
			tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			tmat.albedo_color = Color(1.0, 0.2, 0.32, 0.78)
			tr.material_override = tmat
			tr.position.y = 0.10
			tr.visible = false
			root.add_child(tr)
			m.slam_ring = tr

	m.visual = vis
	m.meshes = meshes
	m.orig_mats = orig_mats
	m.built_kind = kind

func reset_all() -> void:
	alive.fill(0)
	for m in _pool:
		(m.root as Node3D).visible = false
		m.flash_t = 0.0
		m.slow_t = 0.0
		m.freeze_t = 0.0
		m.slam_charge = 0.0
	for b in _bullets:
		b.active = false
		(b.node as Node3D).visible = false
	_active_boss_idx = -1
	_player_kills = 0
	_spawn_timer = 0.25
	_next_boss_time = 75.0
	_boss_tier = 0
	grid.clear()

func spawn_monster(kind: String, pos: Vector3, elapsed_sec: float) -> int:
	var arch: Dictionary = ARCHETYPES[kind]
	for i in range(MAX_MONSTERS):
		if alive[i] == 0:
			var m: Dictionary = _pool[i]
			_build_visual_for(m, kind)
			var scale_hp := 1.0 + elapsed_sec * 0.011 + pow(elapsed_sec / 60.0, 1.45) * 0.38
			var hp_val := float(arch["hp"]) * scale_hp
			if kind == "boss":
				hp_val = float(arch["hp"]) * (1.0 + float(_boss_tier) * 0.85)
			m.kind = kind
			m.hp = hp_val
			m.max_hp = hp_val
			m.speed = float(arch["speed"]) * (1.0 + minf(elapsed_sec * 0.0018, 0.35))
			m.dmg = float(arch["dmg"]) * (1.0 + elapsed_sec * 0.003)
			m.radius = float(arch["radius"])
			m.xp = int(arch["xp"])
			m.xp_kind = int(arch["xp_kind"])
			m.kb_res = float(arch["kb_res"])
			m.kb_vel = Vector3.ZERO
			m.flash_t = 0.0
			m.slow_t = 0.0
			m.freeze_t = 0.0
			m.shoot_t = randf_range(2.2, 4.2)
			m.slam_t = 5.5
			m.slam_charge = 0.0
			m.age = 0.0
			alive[i] = 1
			positions[i] = Vector3(pos.x, 0.0, pos.z)
			var root: Node3D = m.root
			root.global_position = positions[i]
			root.visible = true
			if m.visual:
				(m.visual as Node3D).scale = Vector3.ONE
			if m.slam_ring:
				(m.slam_ring as Node3D).visible = false
			_restore_mats(m)
			if kind == "boss":
				_active_boss_idx = i
				var b_names := ["Kadim Kristal Golem", "Kızıl Taçlı Golem", "Ebedi Büyü Titanı"]
				var b_name: String = b_names[_boss_tier % b_names.size()]
				_boss_tier += 1
				boss_spawned.emit(b_name, m.max_hp)
				SoundManager.play_boss_warning()
			return i
	return -1

func _restore_mats(m: Dictionary) -> void:
	var meshes: Array = m.meshes
	var orig: Array = m.orig_mats
	for k in range(meshes.size()):
		(meshes[k] as MeshInstance3D).material_override = orig[k]

func _set_override_all(m: Dictionary, mat: Material) -> void:
	var meshes: Array = m.meshes
	for k in range(meshes.size()):
		(meshes[k] as MeshInstance3D).material_override = mat

func damage_monster(idx: int, dmg: float, knock_dir: Vector3, knock_force: float, is_crit: bool, slow_dur: float = 0.0, freeze_dur: float = 0.0, custom_color: Color = Color(1, 1, 1, 0)) -> float:
	if idx < 0 or idx >= MAX_MONSTERS or alive[idx] == 0:
		return 0.0
	var m: Dictionary = _pool[idx]
	m.hp = float(m.hp) - dmg
	m.flash_t = 0.075
	_set_override_all(m, _flash_mat)
	if slow_dur > 0.0:
		m.slow_t = maxf(float(m.slow_t), slow_dur)
	if freeze_dur > 0.0 and m.kind != "boss":
		m.freeze_t = maxf(float(m.freeze_t), freeze_dur)
	if knock_force > 0.0 and knock_dir.length_squared() > 0.001:
		var kb := knock_dir.normalized() * knock_force * (1.0 - float(m.kb_res))
		m.kb_vel = Vector3(kb.x, 0.0, kb.z)
	if m.visual:
		(m.visual as Node3D).scale = Vector3(1.24, 0.78, 1.24)
	_vfx.spawn_damage_number(positions[idx], maxi(1, int(roundf(dmg))), is_crit, custom_color)
	SoundManager.play_hit()

	if m.kind == "boss":
		boss_hp_changed.emit(maxf(0.0, float(m.hp)), float(m.max_hp))

	if float(m.hp) <= 0.0:
		_kill_monster(idx)
	return dmg

func _kill_monster(idx: int) -> void:
	var m: Dictionary = _pool[idx]
	var pos := positions[idx]
	alive[idx] = 0
	(m.root as Node3D).visible = false
	_player_kills += 1
	monster_killed.emit(_player_kills)
	SoundManager.play_monster_pop()

	var is_boss: bool = (str(m.kind) == "boss")
	var col := Color(0.32, 0.96, 0.56)
	match m.kind:
		"shroom": col = Color(0.95, 0.36, 0.40)
		"bat": col = Color(0.75, 0.52, 1.0)
		"skeleton": col = Color(0.50, 0.92, 1.0)
		"wraith": col = Color(1.0, 0.38, 0.80)
		"boss": col = Color(1.0, 0.78, 0.25)

	_vfx.spawn_sparks(pos + Vector3(0, 0.65, 0), col, 18 if is_boss else 6, 8.5 if is_boss else 4.8, 1.4 if is_boss else 0.9)
	if is_boss:
		_vfx.spawn_explosion(pos + Vector3(0, 1.0, 0), 5.2, Color(1.0, 0.78, 0.22), 0.65, true)
		_vfx.spawn_chest(pos)
		for g in range(8):
			_vfx.spawn_pickup(pos + Vector3(randf_range(-1.8, 1.8), 0, randf_range(-1.8, 1.8)), 2, 20)
		_active_boss_idx = -1
		boss_defeated.emit(pos)
	else:
		_vfx.spawn_pickup(pos, int(m.xp_kind), int(m.xp))
		var drop_roll := randf()
		if drop_roll < 0.012:
			_vfx.spawn_pickup(pos, 4, 30) # Healing flask
		elif drop_roll < 0.018:
			_vfx.spawn_pickup(pos, 3, 1)  # Global magnet star

func _spawn_enemy_bullet(pos: Vector3, target: Vector3, dmg: float) -> void:
	var dir := (target - pos)
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		return
	dir = dir.normalized()
	for b in _bullets:
		if not b.active:
			b.active = true
			b.pos = Vector3(pos.x, 0.85, pos.z)
			b.vel = dir * 6.8
			b.life = 4.2
			b.dmg = dmg
			var n: Node3D = b.node
			n.global_position = b.pos
			n.visible = true
			return

func get_active_count() -> int:
	var c := 0
	for i in range(MAX_MONSTERS):
		if alive[i] != 0:
			c += 1
	return c

func update_director(delta: float, elapsed_sec: float, player_pos: Vector3) -> void:
	if elapsed_sec >= _next_boss_time and _active_boss_idx == -1:
		_next_boss_time += 75.0
		var ang := randf_range(0.0, TAU)
		spawn_monster("boss", player_pos + Vector3(cos(ang) * 16.5, 0.0, sin(ang) * 16.5), elapsed_sec)

	_spawn_timer -= delta
	if _spawn_timer > 0.0:
		return
	var active := get_active_count()
	var cap := mini(MAX_MONSTERS - 6, 38 + int(elapsed_sec * 0.92))
	if active >= cap:
		_spawn_timer = 0.35
		return

	# Escalating cozy-to-chaotic wave pace!
	var interval := clampf(1.25 - elapsed_sec * 0.0042, 0.28, 1.25)
	_spawn_timer = interval
	var batch := mini(10, 2 + int(elapsed_sec / 24.0))

	for k in range(batch):
		var ang := randf_range(0.0, TAU)
		var dist := randf_range(14.5, 19.5)
		var pos := player_pos + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		var r := randf()
		var kind := "slime"
		if elapsed_sec < 20.0:
			kind = "slime" if r < 0.72 else "shroom"
		elif elapsed_sec < 45.0:
			if r < 0.45: kind = "slime"
			elif r < 0.78: kind = "shroom"
			else: kind = "bat"
		elif elapsed_sec < 85.0:
			if r < 0.28: kind = "slime"
			elif r < 0.52: kind = "shroom"
			elif r < 0.78: kind = "bat"
			elif r < 0.92: kind = "skeleton"
			else: kind = "wraith"
		else:
			if r < 0.20: kind = "shroom"
			elif r < 0.44: kind = "bat"
			elif r < 0.72: kind = "skeleton"
			else: kind = "wraith"
		spawn_monster(kind, pos, elapsed_sec)

func update_monsters(delta: float, player_pos: Vector3, player_radius: float, on_player_hit: Callable, on_boss_slam: Callable) -> void:
	grid.clear()
	for i in range(MAX_MONSTERS):
		if alive[i] != 0:
			grid.insert(i, positions[i])

	var neighbors: Array[int] = []
	for i in range(MAX_MONSTERS):
		if alive[i] == 0:
			continue
		var m: Dictionary = _pool[i]
		m.age = float(m.age) + delta
		var pos := positions[i]

		# Hit flash & frost state restoration
		if float(m.flash_t) > 0.0:
			m.flash_t = float(m.flash_t) - delta
			if float(m.flash_t) <= 0.0:
				if float(m.slow_t) > 0.0 or float(m.freeze_t) > 0.0:
					_set_override_all(m, _slow_tint_mat)
				else:
					_restore_mats(m)
		elif float(m.slow_t) > 0.0 or float(m.freeze_t) > 0.0:
			if float(m.slow_t) > 0.0:
				m.slow_t = float(m.slow_t) - delta
			if float(m.freeze_t) > 0.0:
				m.freeze_t = float(m.freeze_t) - delta
			if float(m.slow_t) <= 0.0 and float(m.freeze_t) <= 0.0:
				_restore_mats(m)

		# Knockback decay
		var kb: Vector3 = m.kb_vel
		if kb.length_squared() > 0.01:
			pos += kb * delta
			m.kb_vel = kb.lerp(Vector3.ZERO, clampf(delta * 10.0, 0.0, 1.0))

		# Steering toward Leo + lightweight soft separation
		var to_p := Vector3(player_pos.x - pos.x, 0.0, player_pos.z - pos.z)
		var dist_p := to_p.length()
		var dir := to_p / maxf(dist_p, 0.001)

		var spd := float(m.speed)
		if float(m.freeze_t) > 0.0:
			spd = 0.0
		elif float(m.slow_t) > 0.0:
			spd *= 0.52

		var sep := Vector3.ZERO
		if m.kind != "boss":
			grid.query_radius(pos, 1.45, positions, neighbors)
			var checked := 0
			for n_idx in neighbors:
				if n_idx == i or alive[n_idx] == 0:
					continue
				var diff := pos - positions[n_idx]
				diff.y = 0.0
				var d2 := diff.length_squared()
				if d2 > 0.0001 and d2 < 1.9:
					sep += diff / (d2 + 0.15)
				checked += 1
				if checked >= 6:
					break
			if sep.length_squared() > 0.01:
				sep = sep.normalized() * 1.45

		# Ranged wraith stops slightly outside melee to cast void orb
		var move_vec := dir * spd + sep
		if m.kind == "wraith" and dist_p < 9.5 and dist_p > 5.0:
			move_vec = sep * 0.7
		pos += move_vec * delta
		pos.y = 0.0

		# Wraith void orb attack
		if m.kind == "wraith" and dist_p < 14.5 and float(m.freeze_t) <= 0.0:
			m.shoot_t = float(m.shoot_t) - delta
			if float(m.shoot_t) <= 0.0:
				m.shoot_t = randf_range(3.2, 4.4)
				_spawn_enemy_bullet(pos, player_pos, float(m.dmg))

		# Boss telegraphed slam ring!
		if m.kind == "boss":
			m.slam_t = float(m.slam_t) - delta
			if float(m.slam_t) <= 0.0 and float(m.slam_charge) <= 0.0 and dist_p < 11.0:
				m.slam_charge = 1.15
				if m.slam_ring:
					(m.slam_ring as Node3D).visible = true
			if float(m.slam_charge) > 0.0:
				m.slam_charge = float(m.slam_charge) - delta
				var progress := 1.0 - maxf(0.0, float(m.slam_charge)) / 1.15
				if m.slam_ring:
					var r := lerpf(1.4, 5.2, progress)
					(m.slam_ring as Node3D).scale = Vector3(r, 0.25, r)
				if float(m.slam_charge) <= 0.0:
					m.slam_t = 6.2
					if m.slam_ring:
						(m.slam_ring as Node3D).visible = false
					on_boss_slam.call(pos, 5.2, float(m.dmg) * 1.25)

		# Reposition very far monsters back onto the outer ring so action never stalls
		if dist_p > 30.0 and m.kind != "boss":
			var ang := randf_range(0.0, TAU)
			pos = player_pos + Vector3(cos(ang) * 17.5, 0.0, sin(ang) * 17.5)

		positions[i] = pos
		var root: Node3D = m.root
		root.global_position = pos

		var vis: Node3D = m.visual
		if vis:
			vis.rotation.y = atan2(-dir.x, -dir.z)
			vis.scale = vis.scale.lerp(Vector3.ONE, clampf(delta * 10.0, 0.0, 1.0))
			if m.kind == "bat":
				vis.position.y = sin(float(m.age) * 6.5 + float(m.bob)) * 0.22
				if m.wing_l and m.wing_r:
					var flap := sin(float(m.age) * 14.0 + float(m.bob)) * 34.0
					(m.wing_l as Node3D).rotation_degrees.z = 12.0 + flap
					(m.wing_r as Node3D).rotation_degrees.z = -12.0 - flap
			elif m.kind == "wraith":
				vis.position.y = sin(float(m.age) * 3.2 + float(m.bob)) * 0.25
			else:
				var hop_spd := 7.8 if m.kind == "shroom" else (5.2 if m.kind == "slime" else 4.2)
				vis.position.y = absf(sin(float(m.age) * hop_spd + float(m.bob))) * (0.24 if m.kind != "boss" else 0.14)

		# Contact hit against player
		var hit_r := float(m.radius) + player_radius
		if dist_p < hit_r:
			on_player_hit.call(float(m.dmg), pos)

	# Update enemy void bullets
	for b in _bullets:
		if not b.active:
			continue
		b.life = float(b.life) - delta
		var bp: Vector3 = b.pos
		bp += (b.vel as Vector3) * delta
		b.pos = bp
		var bn: Node3D = b.node
		bn.global_position = bp
		if float(b.life) <= 0.0:
			b.active = false
			bn.visible = false
			continue
		if Vector2(bp.x - player_pos.x, bp.z - player_pos.z).length() < player_radius + 0.34:
			b.active = false
			bn.visible = false
			on_player_hit.call(float(b.dmg), bp)
