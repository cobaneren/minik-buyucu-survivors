class_name SpellSystem
extends Node3D

var _player: PlayerWizard
var _monsters: MonsterManager
var _vfx: VFXManager
var _halo_tex: GradientTexture2D
var _on_shake: Callable

var _cooldowns: Dictionary = {}
var _shield_cd: float = 0.0
var _frost_nova_cd: float = 3.5

var _bolt_pool: Array[Dictionary] = []
var _fire_pool: Array[Dictionary] = []
var _meteor_pool: Array[Dictionary] = []
var _magma_pool: Array[Dictionary] = []
var _tornado_pool: Array[Dictionary] = []
var _thunder_pool: Array[Dictionary] = []
var _frost_nodes: Array[Dictionary] = []
var _frost_angle: float = 0.0
var _aura_mesh: MeshInstance3D
var _aura_mat: ShaderMaterial

const BOLT_POOL_SIZE := 64
const FIRE_POOL_SIZE := 14
const METEOR_POOL_SIZE := 8
const MAGMA_POOL_SIZE := 10
const TORNADO_POOL_SIZE := 10
const THUNDER_POOL_SIZE := 12

func setup(player: PlayerWizard, monsters: MonsterManager, vfx: VFXManager, halo_tex: GradientTexture2D, on_shake: Callable) -> void:
	_player = player
	_monsters = monsters
	_vfx = vfx
	_halo_tex = halo_tex
	_on_shake = on_shake
	_init_pools()
	reset_all()

func _make_trail(lifetime: float, width: float, head_col: Color, tail_col: Color) -> Trail3D:
	var t := Trail3D.new()
	t.limit_mode = Trail3D.LIMIT_MODE_LIFETIME
	t.lifetime = lifetime
	t.width = width
	var wc := Curve.new()
	wc.add_point(Vector2(0.0, 1.0))
	wc.add_point(Vector2(1.0, 0.0))
	t.width_curve = wc
	var grad := Gradient.new()
	grad.set_color(0, head_col)
	grad.set_color(1, Color(tail_col.r, tail_col.g, tail_col.b, 0.0))
	t.color_gradient = grad
	t.mesh_alignment = LineBase3D.MESH_ALIGNMENT_BILLBOARD
	t.material_mode = LineBase3D.MATERIAL_MODE_ADD
	t.min_section_length = 0.09
	t.emitting = false
	return t

func _make_halo(sz: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(sz, sz)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_texture = _halo_tex
	m.albedo_color = col
	mi.mesh = q
	mi.material_override = m
	return mi

func _init_pools() -> void:
	# Starlight bolts
	var bolt_mesh := SphereMesh.new()
	bolt_mesh.radius = 0.22
	bolt_mesh.height = 0.44
	bolt_mesh.radial_segments = 8
	bolt_mesh.rings = 5
	for i in range(BOLT_POOL_SIZE):
		var root := Node3D.new()
		var core := MeshInstance3D.new()
		core.mesh = bolt_mesh
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.albedo_color = Color(0.55, 0.98, 1.0)
		core.material_override = cmat
		root.add_child(core)
		var halo := _make_halo(1.15, Color(0.45, 0.96, 1.0, 0.72))
		root.add_child(halo)
		var tr := _make_trail(0.18, 0.30, Color(0.75, 1.0, 1.0, 0.95), Color(0.25, 0.78, 1.0, 0.0))
		root.add_child(tr)
		root.visible = false
		add_child(root)
		_bolt_pool.append({
			"node": root, "core_mat": cmat, "halo_mat": halo.material_override,
			"trail": tr, "arm_trail": false, "active": false,
			"pos": Vector3.ZERO, "vel": Vector3.ZERO, "life": 0.0,
			"dmg": 18.0, "pierce": 0, "is_mini": false, "is_evo": false,
			"hit_ids": {}
		})

	# Fireballs
	var fire_mesh := SphereMesh.new()
	fire_mesh.radius = 0.44
	fire_mesh.height = 0.88
	fire_mesh.radial_segments = 12
	fire_mesh.rings = 7
	for i in range(FIRE_POOL_SIZE):
		var root := Node3D.new()
		var core := MeshInstance3D.new()
		core.mesh = fire_mesh
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = Color(1.0, 0.72, 0.20)
		core.material_override = fmat
		root.add_child(core)
		root.add_child(_make_halo(2.1, Color(1.0, 0.46, 0.12, 0.78)))
		var tr := _make_trail(0.26, 0.65, Color(1.0, 0.88, 0.32, 0.95), Color(1.0, 0.24, 0.06, 0.0))
		root.add_child(tr)
		root.visible = false
		add_child(root)
		_fire_pool.append({
			"node": root, "trail": tr, "arm_trail": false, "active": false,
			"start": Vector3.ZERO, "target": Vector3.ZERO, "t": 0.0, "dur": 0.55,
			"dmg": 46.0, "radius": 2.9, "is_evo": false
		})

	# Sky Meteors (Evolved Fireball: Ejderha Meteoru)
	var met_mesh := SphereMesh.new()
	met_mesh.radius = 0.85
	met_mesh.height = 1.7
	for i in range(METEOR_POOL_SIZE):
		var root := Node3D.new()
		var core := MeshInstance3D.new()
		core.mesh = met_mesh
		var mmat := StandardMaterial3D.new()
		mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mmat.albedo_color = Color(1.0, 0.42, 0.12)
		core.material_override = mmat
		root.add_child(core)
		root.add_child(_make_halo(3.6, Color(1.0, 0.62, 0.18, 0.82)))
		var tr := _make_trail(0.32, 1.2, Color(1.0, 0.92, 0.42, 0.95), Color(1.0, 0.18, 0.04, 0.0))
		root.add_child(tr)
		root.visible = false
		add_child(root)
		_meteor_pool.append({
			"node": root, "trail": tr, "arm_trail": false, "active": false,
			"start": Vector3.ZERO, "target": Vector3.ZERO, "t": 0.0, "dur": 0.45,
			"dmg": 92.0, "radius": 4.2
		})

	# Magma ground zones left by Ejderha Meteoru
	for i in range(MAGMA_POOL_SIZE):
		var disc := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.0, 2.0)
		var qmat := ShaderMaterial.new()
		qmat.shader = load("res://shaders/magic_circle.gdshader") as Shader
		qmat.set_shader_parameter("ring_color", Color(1.0, 0.34, 0.08, 0.85))
		qmat.set_shader_parameter("accent_color", Color(1.0, 0.85, 0.25, 0.9))
		qmat.set_shader_parameter("spin_speed", 1.8)
		qmat.set_shader_parameter("energy", 1.65)
		disc.mesh = q
		disc.material_override = qmat
		disc.rotation_degrees.x = -90.0
		disc.visible = false
		add_child(disc)
		_magma_pool.append({"node": disc, "active": false, "pos": Vector3.ZERO, "radius": 3.2, "life": 0.0, "tick": 0.0, "dmg": 22.0})

	# Orbiting Frost Shards (up to 10 for evolved dual rings)
	var ice_mesh := CylinderMesh.new()
	ice_mesh.top_radius = 0.0
	ice_mesh.bottom_radius = 0.24
	ice_mesh.height = 0.82
	ice_mesh.radial_segments = 4
	var ice_mat := ShaderMaterial.new()
	ice_mat.shader = load("res://shaders/fresnel_glow.gdshader") as Shader
	ice_mat.set_shader_parameter("base_color", Color(0.28, 0.78, 1.0))
	ice_mat.set_shader_parameter("rim_color", Color(0.85, 0.98, 1.0))
	ice_mat.set_shader_parameter("rim_strength", 2.1)
	for i in range(10):
		var root := Node3D.new()
		var mesh := MeshInstance3D.new()
		mesh.mesh = ice_mesh
		mesh.material_override = ice_mat
		mesh.rotation_degrees.x = 90.0
		root.add_child(mesh)
		root.add_child(_make_halo(1.2, Color(0.45, 0.88, 1.0, 0.65)))
		var tr := _make_trail(0.22, 0.28, Color(0.75, 0.96, 1.0, 0.85), Color(0.20, 0.68, 1.0, 0.0))
		root.add_child(tr)
		root.visible = false
		add_child(root)
		_frost_nodes.append({"node": root, "trail": tr, "arm_trail": false, "hit_cd": {}})

	# Arcane Tornadoes
	for i in range(TORNADO_POOL_SIZE):
		var root := Node3D.new()
		var v_mat := StandardMaterial3D.new()
		v_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		v_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		v_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		v_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		v_mat.albedo_color = Color(0.42, 0.96, 0.72, 0.58)
		for ring_i in range(4):
			var tm := TorusMesh.new()
			var r := 0.45 + float(ring_i) * 0.34
			tm.inner_radius = r * 0.72
			tm.outer_radius = r
			tm.rings = 16
			tm.ring_segments = 6
			var mi := MeshInstance3D.new()
			mi.mesh = tm
			mi.material_override = v_mat
			mi.position.y = 0.28 + float(ring_i) * 0.58
			mi.rotation_degrees.x = 8.0 * (-1.0 if ring_i % 2 == 0 else 1.0)
			root.add_child(mi)
		root.add_child(_make_halo(2.4, Color(0.42, 0.96, 0.72, 0.42)))
		root.visible = false
		add_child(root)
		_tornado_pool.append({
			"node": root, "mat": v_mat, "active": false,
			"pos": Vector3.ZERO, "vel": Vector3.ZERO, "life": 0.0,
			"tick": 0.0, "radius": 2.4, "dmg": 14.0, "is_evo": false
		})

	# Thunder orbs left by evolved Chain Lightning (Fırtına Hükümdarı)
	var orb_m := SphereMesh.new()
	orb_m.radius = 0.38
	orb_m.height = 0.76
	for i in range(THUNDER_POOL_SIZE):
		var root := Node3D.new()
		var core := MeshInstance3D.new()
		core.mesh = orb_m
		var om := StandardMaterial3D.new()
		om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		om.albedo_color = Color(1.0, 0.95, 0.45)
		core.material_override = om
		root.add_child(core)
		root.add_child(_make_halo(2.0, Color(1.0, 0.92, 0.32, 0.78)))
		root.visible = false
		add_child(root)
		_thunder_pool.append({"node": root, "active": false, "pos": Vector3.ZERO, "life": 0.0, "tick": 0.0, "dmg": 24.0})

	# Starlight Aura Ground Disc
	var aq := QuadMesh.new()
	aq.size = Vector2(2.0, 2.0)
	_aura_mat = ShaderMaterial.new()
	_aura_mat.shader = load("res://shaders/magic_circle.gdshader") as Shader
	_aura_mat.set_shader_parameter("ring_color", Color(1.0, 0.86, 0.38, 0.75))
	_aura_mat.set_shader_parameter("accent_color", Color(0.55, 1.0, 0.82, 0.85))
	_aura_mat.set_shader_parameter("energy", 1.35)
	_aura_mat.set_shader_parameter("segments", 10.0)
	_aura_mesh = MeshInstance3D.new()
	_aura_mesh.mesh = aq
	_aura_mesh.material_override = _aura_mat
	_aura_mesh.rotation_degrees.x = -90.0
	_aura_mesh.position.y = 0.05
	_aura_mesh.visible = false
	add_child(_aura_mesh)

func reset_all() -> void:
	_cooldowns = {
		"star_bolt": 0.25,
		"fireball": 0.8,
		"chain_lightning": 0.9,
		"arcane_tornado": 1.1,
		"star_aura": 0.5
	}
	_shield_cd = 0.0
	_frost_nova_cd = 3.5
	_frost_angle = 0.0
	for p in _bolt_pool:
		p.active = false
		p.arm_trail = false
		(p.trail as Trail3D).emitting = false
		(p.trail as Trail3D).clear()
		(p.node as Node3D).visible = false
	for p in _fire_pool:
		p.active = false
		p.arm_trail = false
		(p.trail as Trail3D).emitting = false
		(p.trail as Trail3D).clear()
		(p.node as Node3D).visible = false
	for p in _meteor_pool:
		p.active = false
		p.arm_trail = false
		(p.trail as Trail3D).emitting = false
		(p.trail as Trail3D).clear()
		(p.node as Node3D).visible = false
	for p in _magma_pool:
		p.active = false
		(p.node as Node3D).visible = false
	for p in _tornado_pool:
		p.active = false
		(p.node as Node3D).visible = false
	for p in _thunder_pool:
		p.active = false
		(p.node as Node3D).visible = false
	for f in _frost_nodes:
		f.arm_trail = false
		(f.trail as Trail3D).emitting = false
		(f.trail as Trail3D).clear()
		(f.node as Node3D).visible = false
		(f.hit_cd as Dictionary).clear()
	if _aura_mesh:
		_aura_mesh.visible = false

func trigger_solar_shield_burst() -> void:
	var p_pos := _player.global_position
	var radius := 6.8 * _player.get_area_mult()
	_vfx.spawn_explosion(p_pos + Vector3(0, 0.8, 0), radius, Color(1.0, 0.90, 0.36), 0.52, true)
	_on_shake.call(0.55)
	var hits: Array[int] = []
	_monsters.grid.query_radius(p_pos, radius, _monsters.positions, hits)
	for idx in hits:
		var mp := _monsters.positions[idx]
		var kd := (mp - p_pos)
		var d := _monsters.damage_monster(idx, 88.0, kd, 13.0, true, 0.0, 0.6, Color(1.0, 0.90, 0.38))
		_player.add_spell_damage("star_aura", d)

func update_spells(delta: float) -> void:
	if not _player.alive:
		return
	var p_pos := _player.global_position
	var cd_mult := _player.get_cooldown_mult()
	var area_mult := _player.get_area_mult()
	var bonus_proj := _player.get_bonus_projectiles()

	# 1. Starlight Bolts (Starter)
	var bolt_lv := int(_player.spells.get("star_bolt", 0))
	if bolt_lv > 0:
		_cooldowns["star_bolt"] = float(_cooldowns.get("star_bolt", 0.0)) - delta
		if float(_cooldowns["star_bolt"]) <= 0.0:
			var is_evo := bool(_player.evolved.get("star_bolt", false))
			var base_cd := maxf(0.28, 0.82 - float(bolt_lv - 1) * 0.11)
			if is_evo:
				base_cd = 0.24
			_cooldowns["star_bolt"] = base_cd * cd_mult
			_cast_star_bolts(bolt_lv, is_evo, bonus_proj, p_pos)

	# 2. Fireball / Ejderha Meteoru
	var fire_lv := int(_player.spells.get("fireball", 0))
	if fire_lv > 0:
		_cooldowns["fireball"] = float(_cooldowns.get("fireball", 0.0)) - delta
		if float(_cooldowns["fireball"]) <= 0.0:
			var is_evo := bool(_player.evolved.get("fireball", false))
			var base_cd := maxf(1.25, 2.75 - float(fire_lv - 1) * 0.28)
			if is_evo:
				base_cd = 1.65
			_cooldowns["fireball"] = base_cd * cd_mult
			_cast_fireballs(fire_lv, is_evo, area_mult, bonus_proj, p_pos)

	# 3. Frost Shards / Mutlak Sıfır Fırtınası
	var frost_lv := int(_player.spells.get("frost_shards", 0))
	_update_frost_shards(delta, frost_lv, bool(_player.evolved.get("frost_shards", false)), area_mult, p_pos)

	# 4. Chain Lightning / Fırtına Hükümdarı
	var lt_lv := int(_player.spells.get("chain_lightning", 0))
	if lt_lv > 0:
		_cooldowns["chain_lightning"] = float(_cooldowns.get("chain_lightning", 0.0)) - delta
		if float(_cooldowns["chain_lightning"]) <= 0.0:
			var is_evo := bool(_player.evolved.get("chain_lightning", false))
			var base_cd := maxf(1.05, 2.4 - float(lt_lv - 1) * 0.26)
			if is_evo:
				base_cd = 0.92
			_cooldowns["chain_lightning"] = base_cd * cd_mult
			_cast_chain_lightning(lt_lv, is_evo, p_pos)

	# 5. Arcane Tornado / Karadelik Hortumu
	var tor_lv := int(_player.spells.get("arcane_tornado", 0))
	if tor_lv > 0:
		_cooldowns["arcane_tornado"] = float(_cooldowns.get("arcane_tornado", 0.0)) - delta
		if float(_cooldowns["arcane_tornado"]) <= 0.0:
			var is_evo := bool(_player.evolved.get("arcane_tornado", false))
			var base_cd := maxf(1.9, 4.1 - float(tor_lv - 1) * 0.36)
			if is_evo:
				base_cd = 2.6
			_cooldowns["arcane_tornado"] = base_cd * cd_mult
			_cast_tornadoes(tor_lv, is_evo, area_mult, bonus_proj, p_pos)

	# 6. Starlight Aura & Bubble Shield / Güneş Tapınağı
	var aura_lv := int(_player.spells.get("star_aura", 0))
	_update_star_aura(delta, aura_lv, bool(_player.evolved.get("star_aura", false)), area_mult, p_pos)

	_update_bolts(delta)
	_update_fireballs(delta)
	_update_meteors(delta)
	_update_magma(delta)
	_update_tornadoes(delta)
	_update_thunder_orbs(delta)

func _cast_star_bolts(lv: int, is_evo: bool, bonus_proj: int, p_pos: Vector3) -> void:
	var target_idx := _monsters.grid.query_nearest(p_pos, 17.5, _monsters.positions, _monsters.alive)
	if target_idx == -1:
		return
	var target_pos := _monsters.positions[target_idx]
	var base_dir := (target_pos - p_pos)
	base_dir.y = 0.0
	if base_dir.length_squared() < 0.001:
		base_dir = Vector3.FORWARD
	base_dir = base_dir.normalized()
	var count := mini(10, lv + 1 + bonus_proj)
	if is_evo:
		count = mini(12, count + 2)
	var dmg := (17.0 + float(lv) * 5.2) * (1.35 if is_evo else 1.0)
	var pierce := (1 if lv >= 3 else 0) + (1 if lv >= 5 else 0) + (1 if is_evo else 0)
	var spread := 0.14 if not is_evo else 0.20

	for i in range(count):
		var offset := (float(i) - float(count - 1) * 0.5) * spread
		var dir := base_dir.rotated(Vector3.UP, offset)
		var col := Color(0.45, 0.96, 1.0) if not is_evo else Color.from_hsv(fmod(float(i) * 0.14 + Time.get_ticks_msec() * 0.001, 1.0), 0.72, 1.0)
		_spawn_bolt(p_pos + Vector3(0, 0.9, 0), dir * 18.5, dmg, pierce, false, is_evo, col)
	_player.trigger_cast_animation()
	SoundManager.play_bolt()

func _spawn_bolt(pos: Vector3, vel: Vector3, dmg: float, pierce: int, is_mini: bool, is_evo: bool, col: Color) -> void:
	for p in _bolt_pool:
		if not p.active:
			p.active = true
			p.pos = pos
			p.vel = vel
			p.life = 0.65 if is_mini else 1.65
			p.dmg = dmg
			p.pierce = pierce
			p.is_mini = is_mini
			p.is_evo = is_evo
			(p.hit_ids as Dictionary).clear()
			var tr: Trail3D = p.trail
			tr.emitting = false
			tr.clear()
			tr.color = col
			(p.core_mat as StandardMaterial3D).albedo_color = col
			(p.halo_mat as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.72)
			var n: Node3D = p.node
			n.global_position = pos
			n.scale = Vector3.ONE * (0.72 if is_mini else (1.18 if is_evo else 1.0))
			n.visible = true
			p.arm_trail = true
			return

func _update_bolts(delta: float) -> void:
	var hits: Array[int] = []
	for p in _bolt_pool:
		if not p.active:
			continue
		if p.arm_trail:
			(p.trail as Trail3D).emitting = true
			p.arm_trail = false
		p.life = float(p.life) - delta
		if float(p.life) <= 0.0:
			p.active = false
			(p.trail as Trail3D).emitting = false
			(p.node as Node3D).visible = false
			continue
		var pos: Vector3 = p.pos
		pos += (p.vel as Vector3) * delta
		p.pos = pos
		(p.node as Node3D).global_position = pos

		_monsters.grid.query_radius(pos, 1.05, _monsters.positions, hits)
		for idx in hits:
			var hit_map: Dictionary = p.hit_ids
			if hit_map.has(idx):
				continue
			hit_map[idx] = true
			var crit := randf() < (0.24 if p.is_evo else 0.12)
			var final_dmg := float(p.dmg) * (1.75 if crit else 1.0)
			var d := _monsters.damage_monster(idx, final_dmg, p.vel, 3.2, crit)
			_player.add_spell_damage("star_bolt", d)
			_vfx.spawn_sparks(pos, (p.core_mat as StandardMaterial3D).albedo_color, 4, 4.2, 0.7)
			if p.is_evo and not p.is_mini:
				for k in range(3):
					var ang := randf_range(0.0, TAU)
					var mcol := Color.from_hsv(randf(), 0.7, 1.0)
					_spawn_bolt(pos, Vector3(cos(ang), 0, sin(ang)) * 15.0, float(p.dmg) * 0.48, 0, true, false, mcol)
			if int(p.pierce) <= 0:
				p.active = false
				(p.trail as Trail3D).emitting = false
				(p.node as Node3D).visible = false
				break
			else:
				p.pierce = int(p.pierce) - 1

func _cast_fireballs(lv: int, is_evo: bool, area_mult: float, bonus_proj: int, p_pos: Vector3) -> void:
	var count := mini(5, (1 if lv < 3 else (2 if lv < 5 else 3)) + bonus_proj)
	var base_r := (2.65 + float(lv - 1) * 0.42) * area_mult
	var base_dmg := 42.0 + float(lv) * 16.0
	for i in range(count):
		var t_idx := _monsters.grid.query_densest_cluster(p_pos, 15.5, base_r, _monsters.positions, _monsters.alive)
		var target := p_pos + Vector3(randf_range(-8.5, 8.5), 0.0, randf_range(-8.5, 8.5))
		if t_idx != -1:
			target = _monsters.positions[t_idx] + Vector3(randf_range(-1.1, 1.1), 0.0, randf_range(-1.1, 1.1))
		target.y = 0.0
		if is_evo:
			_spawn_meteor(target, base_dmg * 1.65, base_r * 1.25)
		else:
			_spawn_fireball(p_pos + Vector3(0, 1.1, 0), target, base_dmg, base_r)
	_player.trigger_cast_animation()

func _spawn_fireball(start_p: Vector3, target_p: Vector3, dmg: float, radius: float) -> void:
	for p in _fire_pool:
		if not p.active:
			p.active = true
			p.start = start_p
			p.target = target_p
			p.t = 0.0
			p.dur = clampf(start_p.distance_to(target_p) * 0.045, 0.35, 0.65)
			p.dmg = dmg
			p.radius = radius
			var tr: Trail3D = p.trail
			tr.emitting = false
			tr.clear()
			var n: Node3D = p.node
			n.global_position = start_p
			n.visible = true
			p.arm_trail = true
			return

func _update_fireballs(delta: float) -> void:
	var hits: Array[int] = []
	for p in _fire_pool:
		if not p.active:
			continue
		if p.arm_trail:
			(p.trail as Trail3D).emitting = true
			p.arm_trail = false
		p.t = float(p.t) + delta
		var alpha := minf(float(p.t) / float(p.dur), 1.0)
		var pos := (p.start as Vector3).lerp(p.target as Vector3, alpha)
		pos.y += sin(alpha * PI) * 4.2
		(p.node as Node3D).global_position = pos
		if alpha >= 1.0:
			p.active = false
			(p.trail as Trail3D).emitting = false
			(p.node as Node3D).visible = false
			var tp: Vector3 = p.target
			var r := float(p.radius)
			_vfx.spawn_explosion(tp + Vector3(0, 0.55, 0), r, Color(1.0, 0.48, 0.14), 0.38, true)
			_vfx.spawn_sparks(tp + Vector3(0, 0.5, 0), Color(1.0, 0.72, 0.22), 12, 7.2, 1.1)
			_on_shake.call(0.32)
			SoundManager.play_fireball()
			_monsters.grid.query_radius(tp, r, _monsters.positions, hits)
			for idx in hits:
				var kd := _monsters.positions[idx] - tp
				var crit := randf() < 0.16
				var d := _monsters.damage_monster(idx, float(p.dmg) * (1.7 if crit else 1.0), kd, 6.8, crit, 0.0, 0.0, Color(1.0, 0.65, 0.25))
				_player.add_spell_damage("fireball", d)

func _spawn_meteor(target_p: Vector3, dmg: float, radius: float) -> void:
	for p in _meteor_pool:
		if not p.active:
			p.active = true
			p.target = target_p
			p.start = target_p + Vector3(-5.0, 14.5, -4.5)
			p.t = 0.0
			p.dur = 0.42
			p.dmg = dmg
			p.radius = radius
			var tr: Trail3D = p.trail
			tr.emitting = false
			tr.clear()
			var n: Node3D = p.node
			n.global_position = p.start
			n.visible = true
			p.arm_trail = true
			_vfx.spawn_ring(Vector3(target_p.x, 0.08, target_p.z), 0.6, radius, Color(1.0, 0.35, 0.12), 0.42)
			return

func _update_meteors(delta: float) -> void:
	var hits: Array[int] = []
	for p in _meteor_pool:
		if not p.active:
			continue
		if p.arm_trail:
			(p.trail as Trail3D).emitting = true
			p.arm_trail = false
		p.t = float(p.t) + delta
		var alpha := minf(float(p.t) / float(p.dur), 1.0)
		var pos := (p.start as Vector3).lerp(p.target as Vector3, alpha * alpha)
		(p.node as Node3D).global_position = pos
		if alpha >= 1.0:
			p.active = false
			(p.trail as Trail3D).emitting = false
			(p.node as Node3D).visible = false
			var tp: Vector3 = p.target
			var r := float(p.radius)
			_vfx.spawn_explosion(tp + Vector3(0, 0.7, 0), r * 1.15, Color(1.0, 0.32, 0.08), 0.48, true)
			_vfx.spawn_sparks(tp + Vector3(0, 0.7, 0), Color(1.0, 0.85, 0.25), 18, 9.5, 1.3)
			_on_shake.call(0.46)
			SoundManager.play_fireball()
			_monsters.grid.query_radius(tp, r, _monsters.positions, hits)
			for idx in hits:
				var kd := _monsters.positions[idx] - tp
				var d := _monsters.damage_monster(idx, float(p.dmg), kd, 8.5, true, 0.0, 0.0, Color(1.0, 0.56, 0.16))
				_player.add_spell_damage("fireball", d)
			_spawn_magma(tp, r * 0.82, float(p.dmg) * 0.26)

func _spawn_magma(pos: Vector3, radius: float, tick_dmg: float) -> void:
	for p in _magma_pool:
		if not p.active:
			p.active = true
			p.pos = Vector3(pos.x, 0.06, pos.z)
			p.radius = radius
			p.life = 3.5
			p.tick = 0.0
			p.dmg = tick_dmg
			var n: Node3D = p.node
			n.global_position = p.pos
			n.scale = Vector3(radius, radius, 1.0)
			n.visible = true
			return

func _update_magma(delta: float) -> void:
	var hits: Array[int] = []
	for p in _magma_pool:
		if not p.active:
			continue
		p.life = float(p.life) - delta
		if float(p.life) <= 0.0:
			p.active = false
			(p.node as Node3D).visible = false
			continue
		p.tick = float(p.tick) - delta
		if float(p.tick) <= 0.0:
			p.tick = 0.45
			_monsters.grid.query_radius(p.pos, float(p.radius), _monsters.positions, hits)
			for idx in hits:
				var d := _monsters.damage_monster(idx, float(p.dmg), Vector3.ZERO, 0.0, false, 0.0, 0.0, Color(1.0, 0.50, 0.15))
				_player.add_spell_damage("fireball", d)

func _update_frost_shards(delta: float, lv: int, is_evo: bool, area_mult: float, p_pos: Vector3) -> void:
	if lv <= 0:
		for f in _frost_nodes:
			(f.node as Node3D).visible = false
			(f.trail as Trail3D).emitting = false
		return
	var inner_count := mini(6, lv + 1)
	var total_count := inner_count + (4 if is_evo else 0)
	var orbit_spd := (2.6 + float(lv - 1) * 0.42) * (1.28 if is_evo else 1.0)
	_frost_angle += delta * orbit_spd
	var r_inner := (2.85 + float(lv - 1) * 0.22) * area_mult
	var r_outer := r_inner + 1.85
	var dmg := (20.0 + float(lv) * 6.5) * (1.35 if is_evo else 1.0)
	var hits: Array[int] = []

	for i in range(_frost_nodes.size()):
		var f: Dictionary = _frost_nodes[i]
		var n: Node3D = f.node
		var tr: Trail3D = f.trail
		if i >= total_count:
			n.visible = false
			tr.emitting = false
			f.arm_trail = false
			continue
		var is_outer := (i >= inner_count)
		var ring_count := 4 if is_outer else inner_count
		var ring_idx := (i - inner_count) if is_outer else i
		var ang := (_frost_angle * (-0.85 if is_outer else 1.0)) + TAU * float(ring_idx) / float(ring_count)
		var rr := r_outer if is_outer else r_inner
		var target := p_pos + Vector3(cos(ang) * rr, 0.95, sin(ang) * rr)
		var was_hidden := not n.visible
		n.global_position = target
		n.rotation.y = -ang
		n.visible = true
		if was_hidden:
			tr.emitting = false
			tr.clear()
			f.arm_trail = true
		elif f.arm_trail:
			tr.emitting = true
			f.arm_trail = false

		var cd_map: Dictionary = f.hit_cd
		for k in cd_map.keys():
			var rem := float(cd_map[k]) - delta
			if rem <= 0.0:
				cd_map.erase(k)
			else:
				cd_map[k] = rem

		_monsters.grid.query_radius(target, 1.15, _monsters.positions, hits)
		for idx in hits:
			if cd_map.has(idx):
				continue
			cd_map[idx] = 0.45
			var kd := _monsters.positions[idx] - p_pos
			var d := _monsters.damage_monster(idx, dmg, kd, 5.2, false, 2.2, 0.45 if is_evo else 0.0, Color(0.55, 0.92, 1.0))
			_player.add_spell_damage("frost_shards", d)
			_vfx.spawn_sparks(target, Color(0.62, 0.95, 1.0), 4, 4.0, 0.75)
			SoundManager.play_frost()

	if is_evo:
		_frost_nova_cd -= delta
		if _frost_nova_cd <= 0.0:
			_frost_nova_cd = 4.2
			var nova_r := r_outer + 1.4
			_vfx.spawn_ring(Vector3(p_pos.x, 0.12, p_pos.z), 0.5, nova_r, Color(0.52, 0.92, 1.0), 0.52)
			_monsters.grid.query_radius(p_pos, nova_r, _monsters.positions, hits)
			for idx in hits:
				var kd := _monsters.positions[idx] - p_pos
				var d := _monsters.damage_monster(idx, 36.0, kd, 6.0, true, 3.0, 1.35, Color(0.62, 0.95, 1.0))
				_player.add_spell_damage("frost_shards", d)
			SoundManager.play_frost()

func _cast_chain_lightning(lv: int, is_evo: bool, p_pos: Vector3) -> void:
	var jumps := 2 + lv + (1 if lv >= 5 else 0) + (2 if is_evo else 0)
	var dmg := (28.0 + float(lv) * 9.5) * (1.3 if is_evo else 1.0)
	var visited: Dictionary = {}
	var cur_pos := p_pos + Vector3(0.4, 1.5, 0.0)
	var last_target := Vector3.ZERO
	var found_any := false
	var candidates: Array[int] = []

	for j in range(jumps):
		_monsters.grid.query_radius(cur_pos, 10.5 if j == 0 else 7.8, _monsters.positions, candidates)
		var best_idx := -1
		var best_d2 := 999999.0
		for idx in candidates:
			if visited.has(idx) or _monsters.alive[idx] == 0:
				continue
			var d2 := cur_pos.distance_squared_to(_monsters.positions[idx])
			if d2 < best_d2:
				best_d2 = d2
				best_idx = idx
		if best_idx == -1:
			break
		visited[best_idx] = true
		found_any = true
		var tp := _monsters.positions[best_idx] + Vector3(0.0, 0.9, 0.0)
		var col := Color(1.0, 0.95, 0.35) if not is_evo else Color(0.62, 0.94, 1.0)
		_vfx.spawn_lightning_chain(cur_pos, tp, col, 1.25 if is_evo else 0.95, 4)
		_vfx.spawn_sparks(tp, col, 5, 5.2, 0.85)
		var crit := randf() < (0.30 if is_evo else 0.16)
		var d := _monsters.damage_monster(best_idx, dmg * (1.75 if crit else 1.0), Vector3.ZERO, 0.0, crit, 0.0, 0.0, col)
		_player.add_spell_damage("chain_lightning", d)
		cur_pos = tp
		last_target = _monsters.positions[best_idx]

	if found_any:
		if is_evo:
			_spawn_thunder_orb(last_target, dmg * 0.45)
		_player.trigger_cast_animation()
		_on_shake.call(0.16)
		SoundManager.play_lightning()

func _spawn_thunder_orb(pos: Vector3, dmg: float) -> void:
	for p in _thunder_pool:
		if not p.active:
			p.active = true
			p.pos = Vector3(pos.x, 1.15, pos.z)
			p.life = 2.8
			p.tick = 0.0
			p.dmg = dmg
			(p.node as Node3D).global_position = p.pos
			(p.node as Node3D).visible = true
			return

func _update_thunder_orbs(delta: float) -> void:
	var hits: Array[int] = []
	for p in _thunder_pool:
		if not p.active:
			continue
		p.life = float(p.life) - delta
		if float(p.life) <= 0.0:
			p.active = false
			(p.node as Node3D).visible = false
			continue
		(p.node as Node3D).rotate_y(delta * 6.0)
		p.tick = float(p.tick) - delta
		if float(p.tick) <= 0.0:
			p.tick = 0.45
			_monsters.grid.query_radius(p.pos, 4.8, _monsters.positions, hits)
			if not hits.is_empty():
				var idx := hits[0]
				var tp := _monsters.positions[idx] + Vector3(0, 0.85, 0)
				_vfx.spawn_lightning_chain(p.pos, tp, Color(0.65, 0.96, 1.0), 0.85, 3)
				var d := _monsters.damage_monster(idx, float(p.dmg), Vector3.ZERO, 0.0, false, 0.0, 0.0, Color(0.65, 0.96, 1.0))
				_player.add_spell_damage("chain_lightning", d)

func _cast_tornadoes(lv: int, is_evo: bool, area_mult: float, bonus_proj: int, p_pos: Vector3) -> void:
	var count := mini(5, (1 if lv < 3 else (2 if lv < 5 else 3)) + bonus_proj)
	var r := (2.35 + float(lv - 1) * 0.32) * area_mult * (1.35 if is_evo else 1.0)
	var dmg := (12.0 + float(lv) * 4.5) * (1.4 if is_evo else 1.0)
	for i in range(count):
		var ang := randf_range(0.0, TAU)
		if i == 0:
			var n_idx := _monsters.grid.query_nearest(p_pos, 14.0, _monsters.positions, _monsters.alive)
			if n_idx != -1:
				var d := _monsters.positions[n_idx] - p_pos
				ang = atan2(d.z, d.x)
		for p in _tornado_pool:
			if not p.active:
				p.active = true
				p.pos = Vector3(p_pos.x, 0.0, p_pos.z) + Vector3(cos(ang), 0, sin(ang)) * 1.4
				p.vel = Vector3(cos(ang), 0, sin(ang)) * (3.2 if not is_evo else 2.2)
				p.life = 3.8 + float(lv) * 0.35
				p.tick = 0.0
				p.radius = r
				p.dmg = dmg
				p.is_evo = is_evo
				(p.mat as StandardMaterial3D).albedo_color = Color(0.75, 0.35, 1.0, 0.62) if is_evo else Color(0.42, 0.96, 0.72, 0.56)
				var n: Node3D = p.node
				n.global_position = p.pos
				n.scale = Vector3(r / 2.2, 1.25 if is_evo else 1.0, r / 2.2)
				n.visible = true
				break
	SoundManager.play_tornado()

func _update_tornadoes(delta: float) -> void:
	var hits: Array[int] = []
	for p in _tornado_pool:
		if not p.active:
			continue
		p.life = float(p.life) - delta
		var n: Node3D = p.node
		if float(p.life) <= 0.0:
			p.active = false
			n.visible = false
			if p.is_evo:
				_vfx.spawn_explosion(p.pos + Vector3(0, 0.8, 0), float(p.radius) * 1.25, Color(0.78, 0.38, 1.0), 0.45, true)
				_monsters.grid.query_radius(p.pos, float(p.radius) * 1.25, _monsters.positions, hits)
				for idx in hits:
					var kd := _monsters.positions[idx] - (p.pos as Vector3)
					var d := _monsters.damage_monster(idx, float(p.dmg) * 3.8, kd, 9.0, true, 0.0, 0.0, Color(0.84, 0.52, 1.0))
					_player.add_spell_damage("arcane_tornado", d)
			continue
		var pos: Vector3 = p.pos
		pos += (p.vel as Vector3) * delta
		p.pos = pos
		n.global_position = pos
		n.rotate_y(delta * 8.5)

		# Pull monsters gently inward!
		var pull_r := float(p.radius) * 1.65
		_monsters.grid.query_radius(pos, pull_r, _monsters.positions, hits)
		var tick_now := false
		p.tick = float(p.tick) - delta
		if float(p.tick) <= 0.0:
			p.tick = 0.28
			tick_now = true
		for idx in hits:
			var mp := _monsters.positions[idx]
			var to_c := pos - mp
			to_c.y = 0.0
			if to_c.length() > 0.35:
				_monsters.positions[idx] = mp + to_c.normalized() * delta * (4.6 if p.is_evo else 3.2)
			if tick_now and to_c.length() <= float(p.radius):
				var d := _monsters.damage_monster(idx, float(p.dmg), Vector3.ZERO, 0.0, false, 0.0, 0.0, Color(0.52, 0.96, 0.78))
				_player.add_spell_damage("arcane_tornado", d)

func _update_star_aura(delta: float, lv: int, is_evo: bool, area_mult: float, p_pos: Vector3) -> void:
	if lv <= 0:
		_aura_mesh.visible = false
		return
	var r := (3.1 + float(lv - 1) * 0.42) * area_mult * (1.28 if is_evo else 1.0)
	_aura_mesh.visible = true
	_aura_mesh.global_position = Vector3(p_pos.x, 0.06, p_pos.z)
	_aura_mesh.scale = Vector3(r, r, 1.0)
	if is_evo:
		_aura_mat.set_shader_parameter("ring_color", Color(1.0, 0.88, 0.35, 0.88))
		_aura_mat.set_shader_parameter("energy", 1.75)

	# Rechargeable bubble shield
	if not _player.shield_active:
		_shield_cd -= delta
		if _shield_cd <= 0.0:
			_player.set_shield_visual(true)
			_shield_cd = maxf(4.2, 12.0 - float(lv - 1) * 1.65)
			_vfx.spawn_ring(Vector3(p_pos.x, 0.25, p_pos.z), 0.4, 2.2, Color(1.0, 0.88, 0.35), 0.35)

	# Periodic holy pulse
	_cooldowns["star_aura"] = float(_cooldowns.get("star_aura", 0.0)) - delta
	if float(_cooldowns["star_aura"]) <= 0.0:
		_cooldowns["star_aura"] = 0.62 if not is_evo else 0.50
		var hits: Array[int] = []
		_monsters.grid.query_radius(p_pos, r, _monsters.positions, hits)
		var dmg := (11.0 + float(lv) * 4.5) * (1.45 if is_evo else 1.0)
		if not hits.is_empty():
			for idx in hits:
				var kd := _monsters.positions[idx] - p_pos
				var d := _monsters.damage_monster(idx, dmg, kd, 2.8 + float(lv) * 0.5, false, 0.0, 0.0, Color(1.0, 0.88, 0.42))
				_player.add_spell_damage("star_aura", d)
			if is_evo:
				_player.heal(1.5)
			_vfx.spawn_ring(Vector3(p_pos.x, 0.08, p_pos.z), r * 0.35, r, Color(1.0, 0.86, 0.40), 0.32)
			SoundManager.play_aura()
