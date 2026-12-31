class_name MonsterManager
extends Node3D

signal boss_spawned(boss_name: String, max_hp: float)
signal boss_hp_changed(hp: float, max_hp: float)
signal boss_defeated(pos: Vector3)
signal monster_killed(total_kills: int)

const MAX_MONSTERS := 110

var grid: SpatialGrid = SpatialGrid.new(3.0)
var positions: PackedVector3Array = PackedVector3Array()
var alive: PackedByteArray = PackedByteArray()

var _pool: Array[Dictionary] = []
var _active_boss_idx: int = -1
var _flash_mat: StandardMaterial3D
var _burn_mat: StandardMaterial3D
var _shared_mats: Dictionary = {}
var _vfx: VFXManager
var _shadow_tex: GradientTexture2D
var _player_kills: int = 0

var _spawn_timer: float = 0.0
var _next_boss_time: float = 50.0
var _boss_tier: int = 0

const ARCHETYPES := {
	"blob": {"hp": 24.0, "speed": 2.85, "dmg": 11.0, "radius": 0.56, "xp": 1, "xp_kind": 0, "kb_res": 0.0},
	"charger": {"hp": 36.0, "speed": 3.10, "dmg": 16.0, "radius": 0.60, "xp": 4, "xp_kind": 1, "kb_res": 0.25},
	"guard": {"hp": 88.0, "speed": 2.05, "dmg": 20.0, "radius": 0.74, "xp": 4, "xp_kind": 1, "kb_res": 0.82},
	"boss": {"hp": 950.0, "speed": 2.25, "dmg": 26.0, "radius": 1.65, "xp": 15, "xp_kind": 2, "kb_res": 0.95}
}

func setup(vfx: VFXManager, shadow_tex: GradientTexture2D) -> void:
	_vfx = vfx
	_shadow_tex = shadow_tex
	positions.resize(MAX_MONSTERS)
	alive.resize(MAX_MONSTERS)
	alive.fill(0)

	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = Color(0.98, 0.95, 0.86)

	_burn_mat = StandardMaterial3D.new()
	_burn_mat.albedo_color = Color(0.78, 0.26, 0.16)
	_burn_mat.roughness = 0.6

	_init_materials()
	_init_monster_pool()

func _init_materials() -> void:
	var make_m := func(col: Color, rough: float = 0.74) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		return m

	# High-contrast Ink-Charcoal & Porcelain-Mask palette against warm sunlit sandstone!
	_shared_mats["ink"] = make_m.call(Color(0.12, 0.14, 0.18), 0.72)
	_shared_mats["ink_slate"] = make_m.call(Color(0.20, 0.23, 0.29), 0.68)
	_shared_mats["porcelain"] = make_m.call(Color(0.96, 0.93, 0.86), 0.45)
	_shared_mats["amber"] = make_m.call(Color(0.95, 0.62, 0.08), 0.35)
	_shared_mats["crimson"] = make_m.call(Color(0.82, 0.22, 0.18), 0.55)
	_shared_mats["brass"] = make_m.call(Color(0.86, 0.65, 0.22), 0.35)

	var sh := StandardMaterial3D.new()
	sh.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sh.albedo_texture = _shadow_tex
	sh.albedo_color = Color(0.10, 0.11, 0.16, 0.38)
	_shared_mats["shadow"] = sh

	var tele := StandardMaterial3D.new()
	tele.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tele.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tele.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	tele.cull_mode = BaseMaterial3D.CULL_DISABLED
	tele.albedo_color = Color(0.84, 0.24, 0.18, 0.58)
	_shared_mats["telegraph"] = tele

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
			"kind": "blob",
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
			"stun_t": 0.0,
			"state": 0, # 0=chase, 1=windup, 2=dash/recover
			"state_t": 0.0,
			"dash_dir": Vector3.ZERO,
			"telegraph": null,
			"bob": randf_range(0.0, TAU),
			"age": 0.0,
			"built_kind": ""
		})

func _build_visual_for(m: Dictionary, kind: String) -> void:
	if m.built_kind == kind and m.visual != null:
		return
	var root: Node3D = m.root
	for ch in root.get_children():
		ch.queue_free()

	# Ground contact shadow
	var sh := MeshInstance3D.new()
	var sq := QuadMesh.new()
	var sh_sz := 3.6 if kind == "boss" else (1.75 if kind == "guard" else 1.35)
	sq.size = Vector2(sh_sz, sh_sz)
	sh.mesh = sq
	sh.material_override = _shared_mats["shadow"]
	sh.rotation_degrees.x = -90.0
	sh.position.y = 0.02
	root.add_child(sh)

	var vis := Node3D.new()
	root.add_child(vis)
	var meshes: Array = []
	var orig_mats: Array = []
	m.telegraph = null

	var add_part := func(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = pos
		mi.rotation_degrees = rot
		parent.add_child(mi)
		meshes.append(mi)
		orig_mats.append(mat)
		return mi

	match kind:
		"blob":
			var body := SphereMesh.new()
			body.radius = 0.52
			body.height = 0.80
			body.radial_segments = 12
			body.rings = 7
			add_part.call(vis, body, _shared_mats["ink"], Vector3(0, 0.36, 0))
			var mask := CylinderMesh.new()
			mask.top_radius = 0.30
			mask.bottom_radius = 0.28
			mask.height = 0.10
			mask.radial_segments = 10
			add_part.call(vis, mask, _shared_mats["porcelain"], Vector3(0, 0.44, -0.46), Vector3(90, 0, 0))
			var eye := SphereMesh.new()
			eye.radius = 0.065
			eye.height = 0.13
			add_part.call(vis, eye, _shared_mats["ink"], Vector3(-0.11, 0.45, -0.51))
			add_part.call(vis, eye, _shared_mats["ink"], Vector3(0.11, 0.45, -0.51))
		"charger":
			var body := CapsuleMesh.new()
			body.radius = 0.42
			body.height = 0.96
			add_part.call(vis, body, _shared_mats["ink"], Vector3(0, 0.48, 0), Vector3(90, 0, 0))
			var mask := BoxMesh.new()
			mask.size = Vector3(0.62, 0.52, 0.16)
			add_part.call(vis, mask, _shared_mats["porcelain"], Vector3(0, 0.54, -0.48))
			var horn := CylinderMesh.new()
			horn.top_radius = 0.02
			horn.bottom_radius = 0.10
			horn.height = 0.46
			horn.radial_segments = 6
			add_part.call(vis, horn, _shared_mats["crimson"], Vector3(-0.36, 0.72, -0.42), Vector3(-25, 0, 48))
			add_part.call(vis, horn, _shared_mats["crimson"], Vector3(0.36, 0.72, -0.42), Vector3(-25, 0, -48))
			var eye := SphereMesh.new()
			eye.radius = 0.075
			eye.height = 0.15
			add_part.call(vis, eye, _shared_mats["amber"], Vector3(-0.14, 0.56, -0.56))
			add_part.call(vis, eye, _shared_mats["amber"], Vector3(0.14, 0.56, -0.56))
			# Floor dash-lane telegraph strip!
			var strip := MeshInstance3D.new()
			var pq := QuadMesh.new()
			pq.size = Vector2(0.85, 8.5)
			strip.mesh = pq
			strip.material_override = _shared_mats["telegraph"]
			strip.rotation_degrees.x = -90.0
			strip.position = Vector3(0.0, 0.03, -4.25)
			strip.visible = false
			vis.add_child(strip)
			m.telegraph = strip
		"guard":
			var jar := CylinderMesh.new()
			jar.top_radius = 0.46
			jar.bottom_radius = 0.56
			jar.height = 1.15
			jar.radial_segments = 12
			add_part.call(vis, jar, _shared_mats["ink_slate"], Vector3(0, 0.58, 0))
			var lid := CylinderMesh.new()
			lid.top_radius = 0.32
			lid.bottom_radius = 0.52
			lid.height = 0.24
			lid.radial_segments = 12
			add_part.call(vis, lid, _shared_mats["brass"], Vector3(0, 1.24, 0))
			var shield := BoxMesh.new()
			shield.size = Vector3(0.96, 1.05, 0.18)
			add_part.call(vis, shield, _shared_mats["porcelain"], Vector3(0, 0.58, -0.58))
			var crest := BoxMesh.new()
			crest.size = Vector3(0.32, 0.65, 0.22)
			add_part.call(vis, crest, _shared_mats["crimson"], Vector3(0, 0.58, -0.60))
		"boss":
			var monolith := CylinderMesh.new()
			monolith.top_radius = 1.05
			monolith.bottom_radius = 1.38
			monolith.height = 2.6
			monolith.radial_segments = 8
			add_part.call(vis, monolith, _shared_mats["ink"], Vector3(0, 1.30, 0))
			var mask := BoxMesh.new()
			mask.size = Vector3(1.55, 1.45, 0.26)
			add_part.call(vis, mask, _shared_mats["porcelain"], Vector3(0, 1.65, -1.12))
			var crown := CylinderMesh.new()
			crown.top_radius = 0.92
			crown.bottom_radius = 0.76
			crown.height = 0.48
			crown.radial_segments = 6
			add_part.call(vis, crown, _shared_mats["brass"], Vector3(0, 2.82, 0))
			var eye := SphereMesh.new()
			eye.radius = 0.16
			eye.height = 0.32
			add_part.call(vis, eye, _shared_mats["crimson"], Vector3(-0.34, 1.72, -1.24))
			add_part.call(vis, eye, _shared_mats["crimson"], Vector3(0.34, 1.72, -1.24))
			var ring := MeshInstance3D.new()
			var tq := TorusMesh.new()
			tq.inner_radius = 0.88
			tq.outer_radius = 1.0
			tq.rings = 24
			ring.mesh = tq
			ring.material_override = _shared_mats["telegraph"]
			ring.position.y = 0.04
			ring.visible = false
			root.add_child(ring)
			m.telegraph = ring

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
		m.stun_t = 0.0
		m.state = 0
		m.state_t = 0.0
	_active_boss_idx = -1
	_player_kills = 0
	_spawn_timer = 0.3
	_next_boss_time = 50.0
	_boss_tier = 0
	grid.clear()

func spawn_monster(kind: String, pos: Vector3, elapsed_sec: float) -> int:
	var arch_key := kind if ARCHETYPES.has(kind) else "blob"
	var arch: Dictionary = ARCHETYPES[arch_key]
	for i in range(MAX_MONSTERS):
		if alive[i] == 0:
			var m: Dictionary = _pool[i]
			_build_visual_for(m, arch_key)
			var scale_hp := 1.0 + elapsed_sec * 0.012 + pow(elapsed_sec / 60.0, 1.35) * 0.35
			var hp_val := float(arch["hp"]) * scale_hp
			if arch_key == "boss":
				hp_val = float(arch["hp"]) * (1.0 + float(_boss_tier) * 0.75)
			m.kind = arch_key
			m.hp = hp_val
			m.max_hp = hp_val
			m.speed = float(arch["speed"]) * (1.0 + minf(elapsed_sec * 0.0018, 0.30))
			m.dmg = float(arch["dmg"]) * (1.0 + elapsed_sec * 0.0025)
			m.radius = float(arch["radius"])
			m.xp = int(arch["xp"])
			m.xp_kind = int(arch["xp_kind"])
			m.kb_res = float(arch["kb_res"])
			m.kb_vel = Vector3.ZERO
			m.flash_t = 0.0
			m.slow_t = 0.0
			m.stun_t = 0.0
			m.state = 0
			m.state_t = randf_range(1.6, 3.0)
			m.age = 0.0
			alive[i] = 1
			positions[i] = Vector3(pos.x, 0.0, pos.z)
			var root: Node3D = m.root
			root.global_position = positions[i]
			root.visible = true
			if m.visual:
				(m.visual as Node3D).scale = Vector3.ONE
			if m.telegraph:
				(m.telegraph as Node3D).visible = false
			_restore_mats(m)
			if arch_key == "boss":
				_active_boss_idx = i
				var b_names := ["Baş Mühürdar", "Obsidyen İdol", "Kızıl Kırıcı"]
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

func damage_monster(idx: int, dmg: float, knock_dir: Vector3, knock_force: float, is_seal: bool, slow_dur: float = 0.0, stun_dur: float = 0.0) -> float:
	if idx < 0 or idx >= MAX_MONSTERS or alive[idx] == 0:
		return 0.0
	var m: Dictionary = _pool[idx]
	# Guards take +40% bonus damage from Chalk Loop Seals, -35% from weak wand pellets!
	var actual_dmg := dmg
	if m.kind == "guard":
		actual_dmg *= 1.40 if is_seal else 0.65
	m.hp = float(m.hp) - actual_dmg
	m.flash_t = 0.085
	_set_override_all(m, _flash_mat)
	if slow_dur > 0.0:
		m.slow_t = maxf(float(m.slow_t), slow_dur)
	if stun_dur > 0.0 and m.kind != "boss":
		m.stun_t = maxf(float(m.stun_t), stun_dur)
	if knock_force > 0.0 and knock_dir.length_squared() > 0.001:
		var res := 0.25 if is_seal else float(m.kb_res)
		var kb := knock_dir.normalized() * knock_force * maxf(0.0, 1.0 - res)
		m.kb_vel = Vector3(kb.x, 0.0, kb.z)
	if m.visual:
		(m.visual as Node3D).scale = Vector3(1.34, 0.66, 1.34) if is_seal else Vector3(1.20, 0.80, 1.20)
	_vfx.spawn_damage_number(positions[idx], maxi(1, int(roundf(actual_dmg))), is_seal)
	if not is_seal:
		SoundManager.play_hit()

	if m.kind == "boss":
		boss_hp_changed.emit(maxf(0.0, float(m.hp)), float(m.max_hp))
	if float(m.hp) <= 0.0:
		_kill_monster(idx)
	return actual_dmg

func _kill_monster(idx: int) -> void:
	var m: Dictionary = _pool[idx]
	var pos := positions[idx]
	alive[idx] = 0
	(m.root as Node3D).visible = false
	_player_kills += 1
	monster_killed.emit(_player_kills)
	SoundManager.play_monster_pop()

	var is_boss: bool = (str(m.kind) == "boss")
	# Dark ink & porcelain clay shards fly out and bounce on stone
	_vfx.spawn_sparks(pos + Vector3(0, 0.55, 0), Color(0.14, 0.16, 0.20), 14 if is_boss else 5, 7.5 if is_boss else 5.2, 1.35 if is_boss else 0.95)
	_vfx.spawn_sparks(pos + Vector3(0, 0.65, 0), Color(0.95, 0.92, 0.84), 6 if is_boss else 2, 6.2, 0.85)
	if is_boss:
		_vfx.spawn_ring(pos, 0.4, 5.2, Color(0.85, 0.31, 0.20), 0.55)
		_vfx.spawn_chest(pos)
		for g in range(6):
			_vfx.spawn_pickup(pos + Vector3(randf_range(-1.6, 1.6), 0, randf_range(-1.6, 1.6)), 2, 15)
		_active_boss_idx = -1
		boss_defeated.emit(pos)
	else:
		_vfx.spawn_pickup(pos, int(m.xp_kind), int(m.xp))
		if randf() < 0.022:
			_vfx.spawn_pickup(pos, 4, 28) # Heart vial

func get_active_count() -> int:
	var c := 0
	for i in range(MAX_MONSTERS):
		if alive[i] != 0:
			c += 1
	return c

func update_director(delta: float, elapsed_sec: float, _player_pos: Vector3) -> void:
	if elapsed_sec >= _next_boss_time and _active_boss_idx == -1:
		_next_boss_time += 60.0
		var gate_ang := float(randi_range(0, 3)) * PI * 0.5
		spawn_monster("boss", Vector3(cos(gate_ang) * 19.5, 0.0, sin(gate_ang) * 19.5), elapsed_sec)

	_spawn_timer -= delta
	if _spawn_timer > 0.0:
		return
	var active := get_active_count()
	var cap := mini(MAX_MONSTERS - 4, 24 + int(elapsed_sec * 0.72))
	if active >= cap:
		_spawn_timer = 0.4
		return

	_spawn_timer = clampf(1.30 - elapsed_sec * 0.0045, 0.34, 1.30)
	var batch := mini(7, 2 + int(elapsed_sec / 25.0))

	# Spawn in cohesive packs near the courtyard perimeter gates so encircling them feels natural!
	var base_ang := randf_range(0.0, TAU)
	for k in range(batch):
		var ang := base_ang + randf_range(-0.22, 0.22)
		var dist := randf_range(18.5, 21.8)
		var pos := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		var r := randf()
		var kind := "blob"
		if elapsed_sec < 18.0:
			kind = "blob" if r < 0.80 else "charger"
		elif elapsed_sec < 42.0:
			if r < 0.55: kind = "blob"
			elif r < 0.85: kind = "charger"
			else: kind = "guard"
		else:
			if r < 0.42: kind = "blob"
			elif r < 0.74: kind = "charger"
			else: kind = "guard"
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

		if float(m.flash_t) > 0.0:
			m.flash_t = float(m.flash_t) - delta
			if float(m.flash_t) <= 0.0:
				_set_override_all(m, _burn_mat) if float(m.slow_t) > 0.0 else _restore_mats(m)
		elif float(m.slow_t) > 0.0:
			m.slow_t = float(m.slow_t) - delta
			if float(m.slow_t) <= 0.0:
				_restore_mats(m)

		if float(m.stun_t) > 0.0:
			m.stun_t = float(m.stun_t) - delta

		var kb: Vector3 = m.kb_vel
		if kb.length_squared() > 0.01:
			pos += kb * delta
			m.kb_vel = kb.lerp(Vector3.ZERO, clampf(delta * 11.0, 0.0, 1.0))

		var to_p := Vector3(player_pos.x - pos.x, 0.0, player_pos.z - pos.z)
		var dist_p := to_p.length()
		var dir := to_p / maxf(dist_p, 0.001)
		var spd := float(m.speed) * (0.55 if float(m.slow_t) > 0.0 else 1.0)
		if float(m.stun_t) > 0.0:
			spd = 0.0

		var vis: Node3D = m.visual
		var face_dir := dir

		# Archetype-specific tactile movement & telegraphs!
		if m.kind == "charger" and float(m.stun_t) <= 0.0:
			var st := int(m.state)
			if st == 0:
				m.state_t = float(m.state_t) - delta
				pos += dir * spd * delta
				if dist_p < 7.8 and float(m.state_t) <= 0.0:
					m.state = 1 # Windup telegraph!
					m.state_t = 0.62
					m.dash_dir = dir
					if m.telegraph:
						(m.telegraph as Node3D).visible = true
			elif st == 1:
				face_dir = m.dash_dir
				m.state_t = float(m.state_t) - delta
				if vis:
					vis.position.x = randf_range(-0.06, 0.06)
				if float(m.state_t) <= 0.0:
					m.state = 2 # Locked straight lunge!
					m.state_t = 0.52
					if vis:
						vis.position.x = 0.0
					if m.telegraph:
						(m.telegraph as Node3D).visible = false
			elif st == 2:
				face_dir = m.dash_dir
				pos += (m.dash_dir as Vector3) * 13.8 * delta
				m.state_t = float(m.state_t) - delta
				if float(m.state_t) <= 0.0:
					m.state = 0
					m.state_t = 2.4
					m.stun_t = 0.35 # Catch your breath after dash — prime loop window!
		elif m.kind == "boss":
			var st := int(m.state)
			if st == 0:
				pos += dir * spd * delta
				m.state_t = float(m.state_t) - delta
				if float(m.state_t) <= 0.0 and dist_p < 9.5:
					m.state = 1
					m.state_t = 1.05
					if m.telegraph:
						(m.telegraph as Node3D).visible = true
			elif st == 1:
				m.state_t = float(m.state_t) - delta
				var prog := 1.0 - maxf(0.0, float(m.state_t)) / 1.05
				if m.telegraph:
					var rr := lerpf(1.4, 5.0, prog)
					(m.telegraph as Node3D).scale = Vector3(rr, 0.2, rr)
				if float(m.state_t) <= 0.0:
					m.state = 0
					m.state_t = 5.0
					if m.telegraph:
						(m.telegraph as Node3D).visible = false
					on_boss_slam.call(pos, 5.0, float(m.dmg) * 1.25)
		else:
			# Rhythmic hop cadence for blobs, steady march for pottery guards
			var cadence := 1.0
			if m.kind == "blob":
				cadence = 0.35 + 1.15 * maxf(0.0, sin(float(m.age) * 6.2 + float(m.bob)))
			var sep := Vector3.ZERO
			grid.query_radius(pos, 1.35, positions, neighbors)
			var checked := 0
			for n_idx in neighbors:
				if n_idx == i or alive[n_idx] == 0:
					continue
				var diff := pos - positions[n_idx]
				diff.y = 0.0
				var d2 := diff.length_squared()
				if d2 > 0.0001 and d2 < 1.65:
					sep += diff / (d2 + 0.15)
				checked += 1
				if checked >= 5:
					break
			if sep.length_squared() > 0.01:
				sep = sep.normalized() * 1.35
			pos += (dir * spd * cadence + sep) * delta

		# Keep monsters inside courtyard
		var flat := Vector2(pos.x, pos.z)
		if flat.length() > ArenaBuilder.ARENA_RADIUS - 0.5:
			flat = flat.normalized() * (ArenaBuilder.ARENA_RADIUS - 0.5)
			pos.x = flat.x
			pos.z = flat.y
		pos.y = 0.0
		positions[i] = pos
		(m.root as Node3D).global_position = pos

		if vis:
			vis.rotation.y = atan2(-face_dir.x, -face_dir.z)
			vis.scale = vis.scale.lerp(Vector3.ONE, clampf(delta * 11.0, 0.0, 1.0))
			if m.kind == "blob":
				vis.position.y = maxf(0.0, sin(float(m.age) * 6.2 + float(m.bob))) * 0.28
			else:
				vis.position.y = absf(sin(float(m.age) * 4.5 + float(m.bob))) * 0.09

		if dist_p < float(m.radius) + player_radius:
			on_player_hit.call(float(m.dmg), pos)
