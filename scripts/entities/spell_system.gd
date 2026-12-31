class_name SpellSystem
extends Node3D

signal loop_sealed(caught_count: int, center_pos: Vector3)

var _player: PlayerWizard
var _monsters: MonsterManager
var _vfx: VFXManager
var _on_shake: Callable
var _on_hitstop: Callable

# Core Chalk-Loop Trail Data
const CHALK_STEP_DIST := 0.44
const MAX_CHALK_SEGMENTS := 120

var _chalk_pts: Array[Vector2] = []
var _chalk_ages: Array[float] = []
var _chalk_meshes: Array[MeshInstance3D] = []
var _chalk_mat: StandardMaterial3D
var _chalk_burn_cd: float = 0.0

# Secondary Systems
var _wand_cd: float = 0.35
var _shield_cd: float = 0.0
var _bolt_pool: Array[Dictionary] = []
var _spike_pool: Array[Dictionary] = []
var _pendulums: Array[Dictionary] = []
var _pend_angle: float = 0.0
var _echo_queue: Array[Dictionary] = []
var _burn_zones: Array[Dictionary] = []

const BOLT_POOL_SIZE := 32
const SPIKE_POOL_SIZE := 24

func setup(player: PlayerWizard, monsters: MonsterManager, vfx: VFXManager, on_shake: Callable, on_hitstop: Callable) -> void:
	_player = player
	_monsters = monsters
	_vfx = vfx
	_on_shake = on_shake
	_on_hitstop = on_hitstop
	_init_pools()
	reset_all()

func _init_pools() -> void:
	_chalk_mat = StandardMaterial3D.new()
	_chalk_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_chalk_mat.albedo_color = Color(0.95, 0.75, 0.22)
	_chalk_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var seg_box := BoxMesh.new()
	seg_box.size = Vector3(0.24, 0.03, 1.0)
	for i in range(MAX_CHALK_SEGMENTS):
		var mi := MeshInstance3D.new()
		mi.mesh = seg_box
		mi.material_override = _chalk_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_chalk_meshes.append(mi)

	# Clay-Shard Auto-Wand Pellets (crisp terracotta/brass spheres, zero neon halo)
	var pellet_m := SphereMesh.new()
	pellet_m.radius = 0.20
	pellet_m.height = 0.40
	pellet_m.radial_segments = 10
	pellet_m.rings = 6
	var pellet_mat := StandardMaterial3D.new()
	pellet_mat.albedo_color = Color(0.84, 0.32, 0.20)
	pellet_mat.roughness = 0.48
	for i in range(BOLT_POOL_SIZE):
		var mi := MeshInstance3D.new()
		mi.mesh = pellet_m
		mi.material_override = pellet_mat
		mi.visible = false
		add_child(mi)
		_bolt_pool.append({
			"node": mi, "active": false, "pos": Vector3.ZERO, "vel": Vector3.ZERO,
			"life": 0.0, "dmg": 15.0, "pierce": 0, "shrapnel": false, "hit_ids": {}
		})

	# Echo Seal Radial Stone Spikes
	var spk_m := CylinderMesh.new()
	spk_m.top_radius = 0.03
	spk_m.bottom_radius = 0.16
	spk_m.height = 0.68
	spk_m.radial_segments = 6
	var spk_mat := StandardMaterial3D.new()
	spk_mat.albedo_color = Color(0.88, 0.64, 0.20)
	spk_mat.roughness = 0.45
	for i in range(SPIKE_POOL_SIZE):
		var root := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = spk_m
		mi.material_override = spk_mat
		mi.rotation_degrees.x = -90.0
		root.add_child(mi)
		root.visible = false
		add_child(root)
		_spike_pool.append({"node": root, "active": false, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "life": 0.0, "dmg": 34.0, "hit_ids": {}})

	# Heavy Brass Pendulum Censer Balls
	var ball_m := SphereMesh.new()
	ball_m.radius = 0.38
	ball_m.height = 0.76
	ball_m.radial_segments = 12
	ball_m.rings = 8
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.88, 0.66, 0.20)
	brass_mat.metallic = 0.55
	brass_mat.roughness = 0.32
	for i in range(4):
		var mi := MeshInstance3D.new()
		mi.mesh = ball_m
		mi.material_override = brass_mat
		mi.visible = false
		add_child(mi)
		_pendulums.append({"node": mi, "hit_cd": {}})

func reset_all() -> void:
	_chalk_pts.clear()
	_chalk_ages.clear()
	_echo_queue.clear()
	_burn_zones.clear()
	_wand_cd = 0.35
	_shield_cd = 0.0
	_pend_angle = 0.0
	for mi in _chalk_meshes:
		mi.visible = false
	for b in _bolt_pool:
		b.active = false
		(b.node as Node3D).visible = false
	for s in _spike_pool:
		s.active = false
		(s.node as Node3D).visible = false
	for p in _pendulums:
		(p.node as Node3D).visible = false
		(p.hit_cd as Dictionary).clear()

func get_max_chalk_points() -> int:
	var mc := _player.get_upgrade_level("master_chalk")
	return mini(MAX_CHALK_SEGMENTS, 64 + mc * 14)

func get_max_chalk_lifetime() -> float:
	var mc := _player.get_upgrade_level("master_chalk")
	return 5.2 + float(mc) * 1.25

func trigger_armor_shatter_wave() -> void:
	var lv := _player.get_upgrade_level("kiln_armor")
	if lv < 2:
		return
	var p_pos := _player.global_position
	var r := 4.8 if lv < 4 else 6.4
	_vfx.spawn_ring(p_pos, 0.4, r, Color(0.95, 0.92, 0.84), 0.36)
	var hits: Array[int] = []
	_monsters.grid.query_radius(p_pos, r, _monsters.positions, hits)
	for idx in hits:
		var kd := _monsters.positions[idx] - p_pos
		_monsters.damage_monster(idx, 28.0 + float(lv) * 14.0, kd, 13.0, false, 0.0, 0.5)

func update_spells(delta: float) -> void:
	if not _player.alive:
		return
	var p_pos := _player.global_position
	var ember_lv := _player.get_upgrade_level("ember_chalk")
	_chalk_mat.albedo_color = Color(0.90, 0.31, 0.18) if ember_lv > 0 else Color(0.94, 0.72, 0.18)

	_update_chalk_trail(delta, ember_lv)
	_update_echo_seals(delta)
	_update_burn_zones(delta)
	_update_auto_wand(delta, p_pos)
	_update_bolts(delta)
	_update_spikes(delta)
	_update_pendulums(delta, p_pos)
	_update_kiln_armor(delta, p_pos)

func _update_chalk_trail(delta: float, ember_lv: int) -> void:
	var max_life := get_max_chalk_lifetime()
	var i := 0
	while i < _chalk_ages.size():
		_chalk_ages[i] += delta
		i += 1
	while not _chalk_ages.is_empty() and _chalk_ages[0] > max_life:
		_chalk_ages.remove_at(0)
		_chalk_pts.remove_at(0)

	var tip3 := _player.get_chalk_tip_world_pos()
	var tip2 := Vector2(tip3.x, tip3.z)

	if _chalk_pts.is_empty():
		_chalk_pts.append(tip2)
		_chalk_ages.append(0.0)
	else:
		var last := _chalk_pts[_chalk_pts.size() - 1]
		if last.distance_to(tip2) >= CHALK_STEP_DIST:
			var closed := _try_close_loop(last, tip2)
			if not closed:
				_chalk_pts.append(tip2)
				_chalk_ages.append(0.0)
				var max_pts := get_max_chalk_points()
				while _chalk_pts.size() > max_pts:
					_chalk_pts.remove_at(0)
					_chalk_ages.remove_at(0)

	# Render crisp physical chalk segments on the stone courtyard
	var seg_n := maxi(0, _chalk_pts.size() - 1)
	for k in range(MAX_CHALK_SEGMENTS):
		var mi := _chalk_meshes[k]
		if k >= seg_n:
			mi.visible = false
			continue
		var a := _chalk_pts[k]
		var b := _chalk_pts[k + 1]
		var d := a.distance_to(b)
		if d < 0.02:
			mi.visible = false
			continue
		var mid := (a + b) * 0.5
		mi.global_position = Vector3(mid.x, 0.032, mid.y)
		var dir2 := (b - a) / d
		mi.rotation = Vector3(0.0, atan2(-dir2.x, -dir2.y), 0.0)
		var fade := clampf(1.2 - _chalk_ages[k] / max_life, 0.25, 1.0)
		mi.scale = Vector3(fade, 1.0, d + 0.08)
		mi.visible = true

	# Ember Chalk: live chalk ribbon burns & slows monsters crossing it!
	if ember_lv > 0 and seg_n > 1:
		_chalk_burn_cd -= delta
		if _chalk_burn_cd <= 0.0:
			_chalk_burn_cd = 0.30
			var dmg := 12.0 + float(ember_lv) * 7.5
			var slow_d := 1.4
			var hits: Array[int] = []
			for s in range(0, seg_n, 2):
				var p2 := _chalk_pts[s]
				_monsters.grid.query_radius(Vector3(p2.x, 0.0, p2.y), 0.85, _monsters.positions, hits)
				for idx in hits:
					_monsters.damage_monster(idx, dmg, Vector3.ZERO, 0.0, false, slow_d)

func _try_close_loop(prev_pt: Vector2, new_pt: Vector2) -> bool:
	var n := _chalk_pts.size()
	if n < 6:
		return false
	var foot_pt := Vector2(_player.global_position.x, _player.global_position.z)
	# Check newest chalk segment (and apprentice foot lead) against older segments [0 .. n-4]
	for i in range(n - 4, -1, -1):
		var a := _chalk_pts[i]
		var b := _chalk_pts[i + 1]
		var hit: Variant = Geometry2D.segment_intersects_segment(prev_pt, new_pt, a, b)
		if hit == null and i <= n - 5:
			hit = Geometry2D.segment_intersects_segment(new_pt, foot_pt, a, b)
		if hit != null:
			var cross_pt: Vector2 = hit
			var poly := PackedVector2Array()
			poly.append(cross_pt)
			var perim := 0.0
			var last_p := cross_pt
			for j in range(i + 1, n):
				var pj := _chalk_pts[j]
				perim += last_p.distance_to(pj)
				poly.append(pj)
				last_p = pj
			perim += last_p.distance_to(cross_pt)
			if poly.size() >= 4 and perim >= 3.0 and _polygon_area(poly) >= 0.75:
				_execute_loop_seal(poly)
				_chalk_pts.clear()
				_chalk_ages.clear()
				_chalk_pts.append(new_pt)
				_chalk_ages.append(0.0)
				return true
	return false

func _polygon_area(poly: PackedVector2Array) -> float:
	var area := 0.0
	var cnt := poly.size()
	for i in range(cnt):
		var p1 := poly[i]
		var p2 := poly[(i + 1) % cnt]
		area += p1.x * p2.y - p2.x * p1.y
	return absf(area) * 0.5

func _polygon_centroid(poly: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for p in poly:
		sum += p
	return sum / float(maxi(1, poly.size()))

func _is_caught_in_seal(pt: Vector2, poly: PackedVector2Array) -> bool:
	if Geometry2D.is_point_in_polygon(pt, poly):
		return true
	# Generous 0.70m chalk-line grace buffer so monsters touching the loop border get sealed too!
	var cnt := poly.size()
	for i in range(cnt):
		var closest := Geometry2D.get_closest_point_to_segment(pt, poly[i], poly[(i + 1) % cnt])
		if pt.distance_squared_to(closest) <= 0.49:
			return true
	return false

func _execute_loop_seal(poly: PackedVector2Array) -> void:
	var c2 := _polygon_centroid(poly)
	var center3 := Vector3(c2.x, 0.0, c2.y)
	var echo_lv := _player.get_upgrade_level("echo_seal")
	var ember_lv := _player.get_upgrade_level("ember_chalk")

	# Collect every monster inside or touching the closed chalk polygon
	var caught: Array[int] = []
	for idx in range(MonsterManager.MAX_MONSTERS):
		if _monsters.alive[idx] == 0:
			continue
		var mp := _monsters.positions[idx]
		if _is_caught_in_seal(Vector2(mp.x, mp.z), poly):
			caught.append(idx)

	var count := caught.size()
	if count > _player.max_loop_combo:
		_player.max_loop_combo = count

	var base_dmg := (54.0 + float(_player.level - 1) * 5.5) * (1.40 if echo_lv >= 1 else 1.0)
	var multi_bonus := 1.0 + 0.25 * float(maxi(0, count - 1))
	var final_dmg := base_dmg * multi_bonus

	for idx in caught:
		var mp := _monsters.positions[idx]
		var inward := (center3 - mp)
		_monsters.damage_monster(idx, final_dmg, inward, 5.5, true, 0.0, 0.40)

	# Vacuum every XP ceramic bead inside the closed loop!
	_vfx.magnet_gems_in_polygon(poly)

	var seal_col := Color(0.88, 0.30, 0.18) if ember_lv > 0 else Color(0.88, 0.62, 0.16)
	_vfx.spawn_polygon_seal(poly, seal_col, 3.0 if ember_lv >= 2 else 0.68)
	_vfx.spawn_ring(center3, 0.4, clampf(sqrt(_polygon_area(poly)) * 1.15, 1.8, 7.5), seal_col, 0.42)
	_vfx.spawn_sparks(center3 + Vector3(0, 0.25, 0), seal_col, 10 + mini(count * 2, 14), 6.8, 1.1)

	if count >= 2:
		_vfx.spawn_popup_text(center3, "MÜHÜR x%d!" % count, Color(0.86, 0.26, 0.16))
	elif count == 1:
		_vfx.spawn_popup_text(center3, "MÜHÜR!", Color(0.88, 0.62, 0.16))

	# Tactile feedback: hitstop freeze + camera punch + bronze bell & taiko gong!
	SoundManager.play_seal_snap(count)
	_on_shake.call(clampf(0.30 + float(count) * 0.06, 0.30, 0.72))
	if count >= 1:
		_on_hitstop.call(0.045)
	_player.trigger_sprint_boost()
	loop_sealed.emit(count, center3)

	# Ember Chalk Lv.2+: persistent scorching seal floor; Lv.4: central kiln eruption!
	if ember_lv >= 2:
		_burn_zones.append({"poly": poly, "life": 3.0, "tick": 0.35, "dmg": 18.0 + float(ember_lv) * 8.0})
	if ember_lv >= 4:
		var blast_hits: Array[int] = []
		_monsters.grid.query_radius(center3, 4.2, _monsters.positions, blast_hits)
		for idx in blast_hits:
			_monsters.damage_monster(idx, 68.0, _monsters.positions[idx] - center3, 8.0, true)

	# Echo Seal: radial stone spikes + delayed second shockwave!
	if echo_lv >= 2:
		var spk_n := 6 if echo_lv == 2 else (8 if echo_lv == 3 else 12)
		_fire_radial_spikes(center3, spk_n, 32.0 + float(echo_lv) * 10.0)
	if echo_lv >= 1:
		_echo_queue.append({"poly": poly, "center": center3, "delay": 0.45, "dmg": final_dmg * 0.65, "pull": echo_lv >= 3, "second": echo_lv >= 4})

func _fire_radial_spikes(origin: Vector3, count: int, dmg: float) -> void:
	for k in range(count):
		var ang := TAU * float(k) / float(count)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		for s in _spike_pool:
			if not s.active:
				s.active = true
				s.pos = origin + Vector3(0.0, 0.35, 0.0)
				s.vel = dir * 15.5
				s.life = 0.65
				s.dmg = dmg
				(s.hit_ids as Dictionary).clear()
				var n: Node3D = s.node
				n.global_position = s.pos
				n.rotation.y = atan2(-dir.x, -dir.z)
				n.visible = true
				break

func _update_echo_seals(delta: float) -> void:
	var i := _echo_queue.size() - 1
	while i >= 0:
		var eq: Dictionary = _echo_queue[i]
		eq.delay = float(eq.delay) - delta
		if float(eq.delay) <= 0.0:
			var poly: PackedVector2Array = eq.poly
			var c3: Vector3 = eq.center
			_vfx.spawn_polygon_seal(poly, Color(0.90, 0.66, 0.18), 0.45)
			_vfx.spawn_ring(c3, 0.3, 4.2, Color(0.90, 0.66, 0.18), 0.34)
			var caught := 0
			for idx in range(MonsterManager.MAX_MONSTERS):
				if _monsters.alive[idx] == 0:
					continue
				var mp := _monsters.positions[idx]
				if _is_caught_in_seal(Vector2(mp.x, mp.z), poly):
					caught += 1
					var kd := (c3 - mp) if bool(eq.pull) else (mp - c3)
					_monsters.damage_monster(idx, float(eq.dmg), kd, 6.5, true)
			SoundManager.play_seal_snap(caught)
			_on_shake.call(0.24)
			if bool(eq.second):
				eq.second = false
				eq.delay = 0.42
			else:
				_echo_queue.remove_at(i)
		i -= 1

func _update_burn_zones(delta: float) -> void:
	var i := _burn_zones.size() - 1
	while i >= 0:
		var bz: Dictionary = _burn_zones[i]
		bz.life = float(bz.life) - delta
		if float(bz.life) <= 0.0:
			_burn_zones.remove_at(i)
			i -= 1
			continue
		bz.tick = float(bz.tick) - delta
		if float(bz.tick) <= 0.0:
			bz.tick = 0.40
			var poly: PackedVector2Array = bz.poly
			for idx in range(MonsterManager.MAX_MONSTERS):
				if _monsters.alive[idx] == 0:
					continue
				var mp := _monsters.positions[idx]
				if Geometry2D.is_point_in_polygon(Vector2(mp.x, mp.z), poly):
					_monsters.damage_monster(idx, float(bz.dmg), Vector3.ZERO, 0.0, false, 1.0)
		i -= 1

func _update_auto_wand(delta: float, p_pos: Vector3) -> void:
	var lv := _player.get_upgrade_level("clay_wand")
	_wand_cd -= delta
	if _wand_cd > 0.0:
		return
	var target_idx := _monsters.grid.query_nearest(p_pos, 15.0, _monsters.positions, _monsters.alive)
	if target_idx == -1:
		_wand_cd = 0.15
		return
	_wand_cd = 0.62 if lv == 0 else maxf(0.32, 0.50 - float(lv - 1) * 0.05)
	var tp := _monsters.positions[target_idx]
	var base_dir := Vector3(tp.x - p_pos.x, 0.0, tp.z - p_pos.z).normalized()
	var count := 1 if lv == 0 else (2 if lv <= 2 else (3 if lv == 3 else 4))
	var dmg := 15.0 + float(lv) * 7.0
	var pierce := 1 if lv >= 2 else 0

	for k in range(count):
		var off := (float(k) - float(count - 1) * 0.5) * 0.16
		var dir := base_dir.rotated(Vector3.UP, off)
		_spawn_pellet(p_pos + Vector3(0.0, 0.85, 0.0), dir * 18.0, dmg, pierce, lv >= 4)
	_player.trigger_cast_recoil()
	SoundManager.play_wand()

func _spawn_pellet(pos: Vector3, vel: Vector3, dmg: float, pierce: int, shrapnel: bool) -> void:
	for b in _bolt_pool:
		if not b.active:
			b.active = true
			b.pos = pos
			b.vel = vel
			b.life = 1.25
			b.dmg = dmg
			b.pierce = pierce
			b.shrapnel = shrapnel
			(b.hit_ids as Dictionary).clear()
			var n: Node3D = b.node
			n.global_position = pos
			n.visible = true
			return

func _update_bolts(delta: float) -> void:
	var hits: Array[int] = []
	for b in _bolt_pool:
		if not b.active:
			continue
		b.life = float(b.life) - delta
		if float(b.life) <= 0.0:
			b.active = false
			(b.node as Node3D).visible = false
			continue
		var pos: Vector3 = b.pos + (b.vel as Vector3) * delta
		b.pos = pos
		(b.node as Node3D).global_position = pos

		_monsters.grid.query_radius(pos, 0.92, _monsters.positions, hits)
		for idx in hits:
			var hmap: Dictionary = b.hit_ids
			if hmap.has(idx):
				continue
			hmap[idx] = true
			_monsters.damage_monster(idx, float(b.dmg), b.vel, 4.2, false)
			_vfx.spawn_sparks(pos, Color(0.84, 0.32, 0.20), 3, 4.2, 0.7)
			if bool(b.shrapnel):
				for s in range(3):
					var ang := randf_range(0.0, TAU)
					_spawn_pellet(pos, Vector3(cos(ang), 0, sin(ang)) * 13.0, float(b.dmg) * 0.45, 0, false)
			if int(b.pierce) <= 0:
				b.active = false
				(b.node as Node3D).visible = false
				break
			else:
				b.pierce = int(b.pierce) - 1

func _update_spikes(delta: float) -> void:
	var hits: Array[int] = []
	for s in _spike_pool:
		if not s.active:
			continue
		s.life = float(s.life) - delta
		if float(s.life) <= 0.0:
			s.active = false
			(s.node as Node3D).visible = false
			continue
		var pos: Vector3 = s.pos + (s.vel as Vector3) * delta
		s.pos = pos
		(s.node as Node3D).global_position = pos
		_monsters.grid.query_radius(pos, 1.0, _monsters.positions, hits)
		for idx in hits:
			var hmap: Dictionary = s.hit_ids
			if hmap.has(idx):
				continue
			hmap[idx] = true
			_monsters.damage_monster(idx, float(s.dmg), s.vel, 6.0, true)

func _update_pendulums(delta: float, p_pos: Vector3) -> void:
	var lv := _player.get_upgrade_level("brass_pendulum")
	if lv <= 0:
		for p in _pendulums:
			(p.node as Node3D).visible = false
		return
	var count := mini(4, lv)
	_pend_angle += delta * (2.8 + float(lv) * 0.35)
	var radius := 3.1
	var dmg := 24.0 + float(lv) * 9.0
	var hits: Array[int] = []
	for i in range(4):
		var p: Dictionary = _pendulums[i]
		var n: Node3D = p.node
		if i >= count:
			n.visible = false
			continue
		var ang := _pend_angle + TAU * float(i) / float(count)
		var bpos := p_pos + Vector3(cos(ang) * radius, 0.55, sin(ang) * radius)
		n.global_position = bpos
		n.visible = true

		var cd_map: Dictionary = p.hit_cd
		for k in cd_map.keys():
			var rem := float(cd_map[k]) - delta
			if rem <= 0.0:
				cd_map.erase(k)
			else:
				cd_map[k] = rem

		_monsters.grid.query_radius(bpos, 1.05, _monsters.positions, hits)
		for idx in hits:
			if cd_map.has(idx):
				continue
			cd_map[idx] = 0.45
			var tangent := Vector3(-sin(ang), 0.0, cos(ang))
			_monsters.damage_monster(idx, dmg, tangent, 7.5 + float(lv) * 1.5, false, 0.0, 0.45 if lv >= 3 else 0.0)
			_vfx.spawn_sparks(bpos, Color(0.88, 0.66, 0.20), 4, 4.8, 0.8)
			SoundManager.play_pendulum()

func _update_kiln_armor(delta: float, _p_pos: Vector3) -> void:
	var lv := _player.get_upgrade_level("kiln_armor")
	if lv <= 0 or _player.shield_active:
		return
	_shield_cd -= delta
	if _shield_cd <= 0.0:
		_player.set_shield_visual(true)
		_shield_cd = 10.0 if lv <= 2 else (7.0 if lv == 3 else 5.0)
