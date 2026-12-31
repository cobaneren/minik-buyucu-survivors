class_name VFXManager
extends Node3D

var shadow_tex: GradientTexture2D

var _ring_pool: Array[Dictionary] = []
var _chunk_pool: Array[Dictionary] = []
var _dmg_pool: Array[Dictionary] = []
var _gem_pool: Array[Dictionary] = []
var _chest_pool: Array[Dictionary] = []
var _seal_stamps: Array[Dictionary] = []

var _ring_mesh: TorusMesh
var _chunk_mesh: BoxMesh
var _bead_mesh: SphereMesh
var _shadow_quad: QuadMesh
var _shadow_mat: StandardMaterial3D

var _gems_active: Array[Dictionary] = []
var _chests_active: Array[Dictionary] = []

const RING_POOL_SIZE := 18
const CHUNK_POOL_SIZE := 90
const DMG_POOL_SIZE := 32
const GEM_POOL_SIZE := 150
const CHEST_POOL_SIZE := 4

func setup(shared_shadow_tex: GradientTexture2D) -> void:
	shadow_tex = shared_shadow_tex

	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.88
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 24
	_ring_mesh.ring_segments = 6

	_chunk_mesh = BoxMesh.new()
	_chunk_mesh.size = Vector3(0.18, 0.14, 0.22)

	_bead_mesh = SphereMesh.new()
	_bead_mesh.radius = 0.20
	_bead_mesh.height = 0.34
	_bead_mesh.radial_segments = 10
	_bead_mesh.rings = 6

	_shadow_quad = QuadMesh.new()
	_shadow_quad.size = Vector2(0.65, 0.65)

	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shadow_mat.albedo_texture = shadow_tex
	_shadow_mat.albedo_color = Color(0.12, 0.12, 0.18, 0.34)

	_init_pools()

func _make_matte_alpha_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	return m

func _init_pools() -> void:
	for i in range(RING_POOL_SIZE):
		var mi := MeshInstance3D.new()
		mi.mesh = _ring_mesh
		var m := _make_matte_alpha_mat(Color(0.85, 0.31, 0.20, 0.9))
		mi.material_override = m
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_ring_pool.append({"node": mi, "mat": m, "active": false, "t": 0.0, "dur": 0.35, "r0": 0.2, "r1": 3.0, "color": Color.WHITE})

	for i in range(CHUNK_POOL_SIZE):
		var mi := MeshInstance3D.new()
		mi.mesh = _chunk_mesh
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.14, 0.16, 0.20)
		m.roughness = 0.75
		mi.material_override = m
		mi.visible = false
		add_child(mi)
		_chunk_pool.append({"node": mi, "mat": m, "active": false, "t": 0.0, "dur": 0.45, "vel": Vector3.ZERO, "scale0": 1.0})

	for i in range(DMG_POOL_SIZE):
		var lbl := Label3D.new()
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.font_size = 40
		lbl.outline_size = 11
		lbl.outline_modulate = Color(0.12, 0.13, 0.17, 0.96)
		lbl.pixel_size = 0.0145
		lbl.visible = false
		add_child(lbl)
		_dmg_pool.append({"node": lbl, "active": false, "t": 0.0, "dur": 0.65, "vel": Vector3.ZERO, "base_scale": 1.0, "color": Color.WHITE})

	for i in range(GEM_POOL_SIZE):
		var root := Node3D.new()
		var bead := MeshInstance3D.new()
		bead.mesh = _bead_mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.12, 0.48, 0.56)
		mat.roughness = 0.30
		bead.material_override = mat
		root.add_child(bead)

		var sh := MeshInstance3D.new()
		sh.mesh = _shadow_quad
		sh.material_override = _shadow_mat
		sh.rotation_degrees.x = -90.0
		sh.position.y = -0.24
		root.add_child(sh)

		root.visible = false
		add_child(root)
		_gem_pool.append({
			"node": root, "mat": mat, "shadow": sh, "active": false,
			"kind": 0, "value": 1, "pos": Vector3.ZERO, "vel": Vector3.ZERO,
			"magnet": false, "mag_speed": 0.0, "age": 0.0, "bob": 0.0
		})

	for i in range(CHEST_POOL_SIZE):
		var c := _build_chest_visual()
		c.visible = false
		add_child(c)
		_chest_pool.append({"node": c, "active": false, "pos": Vector3.ZERO, "age": 0.0})

func _build_chest_visual() -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.05, 0.66, 0.76)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.76, 0.28, 0.20)
	wood.roughness = 0.62
	body.mesh = bm
	body.material_override = wood
	body.position.y = 0.33
	root.add_child(body)

	var lid := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(1.12, 0.24, 0.84)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.90, 0.68, 0.22)
	brass.metallic = 0.55
	brass.roughness = 0.32
	lid.mesh = lm
	lid.material_override = brass
	lid.position.y = 0.74
	root.add_child(lid)

	var sh := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(1.8, 1.5)
	sh.mesh = sq
	sh.material_override = _shadow_mat
	sh.rotation_degrees.x = -90.0
	sh.position.y = 0.02
	root.add_child(sh)
	return root

func reset_all() -> void:
	for p in _ring_pool:
		p.active = false
		(p.node as Node3D).visible = false
	for p in _chunk_pool:
		p.active = false
		(p.node as Node3D).visible = false
	for p in _dmg_pool:
		p.active = false
		(p.node as Node3D).visible = false
	for p in _gem_pool:
		p.active = false
		p.magnet = false
		(p.node as Node3D).visible = false
	for p in _chest_pool:
		p.active = false
		(p.node as Node3D).visible = false
	for s in _seal_stamps:
		if is_instance_valid(s.node):
			(s.node as Node3D).queue_free()
	_seal_stamps.clear()
	_gems_active.clear()
	_chests_active.clear()

func spawn_polygon_seal(poly: PackedVector2Array, fill_col: Color, duration: float = 0.65) -> void:
	if poly.size() < 3:
		return
	var indices := Geometry2D.triangulate_polygon(poly)
	if indices.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx in indices:
		var pt := poly[idx]
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(pt.x, 0.032, pt.y))
	var arr_mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = arr_mesh
	var mat := _make_matte_alpha_mat(Color(fill_col.r, fill_col.g, fill_col.b, 0.55))
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_seal_stamps.append({"node": mi, "mat": mat, "t": 0.0, "dur": duration, "color": fill_col})

func spawn_explosion(pos: Vector3, max_radius: float, color: Color, dur: float = 0.34, _with_light: bool = false) -> void:
	spawn_ring(Vector3(pos.x, 0.05, pos.z), 0.25, max_radius, color, dur)
	spawn_sparks(pos + Vector3(0, 0.35, 0), color, 8, 6.2, 1.05)

func spawn_ring(pos: Vector3, start_r: float, end_r: float, color: Color, dur: float = 0.36) -> void:
	for p in _ring_pool:
		if not p.active:
			p.active = true
			p.t = 0.0
			p.dur = dur
			p.r0 = start_r
			p.r1 = end_r
			p.color = color
			var n: MeshInstance3D = p.node
			n.global_position = Vector3(pos.x, 0.045, pos.z)
			n.scale = Vector3(start_r, 0.18, start_r)
			n.visible = true
			(p.mat as StandardMaterial3D).albedo_color = Color(color.r, color.g, color.b, 0.88)
			break

func spawn_sparks(pos: Vector3, color: Color, count: int = 7, speed: float = 5.8, scale_mult: float = 1.0) -> void:
	var spawned := 0
	for p in _chunk_pool:
		if not p.active:
			p.active = true
			p.t = 0.0
			p.dur = randf_range(0.28, 0.50)
			var ang := randf_range(0.0, TAU)
			var spd := randf_range(speed * 0.45, speed * 1.15)
			p.vel = Vector3(cos(ang) * spd, randf_range(2.8, 6.4), sin(ang) * spd)
			p.scale0 = randf_range(0.75, 1.30) * scale_mult
			var n: MeshInstance3D = p.node
			n.global_position = pos
			n.scale = Vector3.ONE * p.scale0
			n.rotation = Vector3(randf_range(0, TAU), randf_range(0, TAU), 0.0)
			n.visible = true
			(p.mat as StandardMaterial3D).albedo_color = color
			spawned += 1
			if spawned >= count:
				break

func spawn_damage_number(pos: Vector3, amount: int, is_crit: bool = false, custom_color: Color = Color(1, 1, 1, 0)) -> void:
	for p in _dmg_pool:
		if not p.active:
			p.active = true
			p.t = 0.0
			p.dur = 0.62 if not is_crit else 0.82
			p.vel = Vector3(randf_range(-1.0, 1.0), randf_range(3.4, 4.8), randf_range(-0.5, 0.5))
			var lbl: Label3D = p.node
			lbl.global_position = pos + Vector3(randf_range(-0.3, 0.3), 1.15, randf_range(-0.2, 0.2))
			if is_crit:
				lbl.text = "%d!" % amount
				p.color = Color(0.86, 0.26, 0.16)
				p.base_scale = 1.42
			elif custom_color.a > 0.0:
				lbl.text = "%d" % amount
				p.color = custom_color
				p.base_scale = 1.08
			else:
				lbl.text = "%d" % amount
				p.color = Color(0.98, 0.95, 0.88)
				p.base_scale = 0.96
			lbl.modulate = p.color
			lbl.outline_modulate = Color(0.11, 0.12, 0.16, 0.96)
			lbl.scale = Vector3.ONE * p.base_scale
			lbl.visible = true
			break

func spawn_popup_text(pos: Vector3, text: String, color: Color) -> void:
	for p in _dmg_pool:
		if not p.active:
			p.active = true
			p.t = 0.0
			p.dur = 0.95
			p.vel = Vector3(0.0, 3.0, 0.0)
			p.color = color
			p.base_scale = 1.32
			var lbl: Label3D = p.node
			lbl.global_position = pos + Vector3(0.0, 1.5, 0.0)
			lbl.text = text
			lbl.modulate = color
			lbl.outline_modulate = Color(0.11, 0.12, 0.16, 0.98)
			lbl.scale = Vector3.ONE * p.base_scale
			lbl.visible = true
			break

func spawn_pickup(pos: Vector3, kind: int, value: int = 1) -> void:
	# kind: 0 = cobalt bead (1 XP), 1 = jade bead (4 XP), 2 = gold seal bead (15 XP), 4 = terracotta heart vial
	for p in _gem_pool:
		if not p.active:
			p.active = true
			p.kind = kind
			p.value = value
			p.pos = Vector3(pos.x, 0.28, pos.z)
			var ang := randf_range(0.0, TAU)
			p.vel = Vector3(cos(ang) * randf_range(1.0, 2.8), randf_range(3.0, 4.5), sin(ang) * randf_range(1.0, 2.8))
			p.magnet = false
			p.mag_speed = 0.0
			p.age = 0.0
			p.bob = randf_range(0.0, TAU)
			var col := Color(0.12, 0.48, 0.56)
			var sc := 0.95
			match kind:
				1:
					col = Color(0.20, 0.62, 0.46)
					sc = 1.18
				2:
					col = Color(0.90, 0.66, 0.18)
					sc = 1.40
				4:
					col = Color(0.86, 0.26, 0.20)
					sc = 1.42
			(p.mat as StandardMaterial3D).albedo_color = col
			var n: Node3D = p.node
			n.global_position = p.pos
			n.scale = Vector3.ONE * sc
			n.visible = true
			_gems_active.append(p)
			return

func magnet_gems_in_polygon(poly: PackedVector2Array) -> int:
	var pulled := 0
	for g in _gems_active:
		if not g.active:
			continue
		var pos: Vector3 = g.pos
		if Geometry2D.is_point_in_polygon(Vector2(pos.x, pos.z), poly):
			g.magnet = true
			g.mag_speed = 11.0
			pulled += 1
	return pulled

func spawn_chest(pos: Vector3) -> void:
	for p in _chest_pool:
		if not p.active:
			p.active = true
			p.pos = Vector3(pos.x, 0.0, pos.z)
			p.age = 0.0
			var n: Node3D = p.node
			n.global_position = p.pos
			n.visible = true
			_chests_active.append(p)
			spawn_ring(pos, 0.4, 3.8, Color(0.88, 0.65, 0.18), 0.55)
			spawn_sparks(pos + Vector3(0, 0.5, 0), Color(0.90, 0.68, 0.20), 14, 7.0, 1.15)
			return

func update_all(delta: float, player_pos: Vector3, magnet_radius: float, on_xp: Callable, on_heal: Callable, on_chest: Callable) -> void:
	for p in _ring_pool:
		if not p.active:
			continue
		p.t += delta
		var ratio := float(p.t) / float(p.dur)
		if ratio >= 1.0:
			p.active = false
			(p.node as Node3D).visible = false
			continue
		var ease_out := 1.0 - pow(1.0 - ratio, 2.6)
		var r := lerpf(float(p.r0), float(p.r1), ease_out)
		(p.node as Node3D).scale = Vector3(r, 0.16 * (1.0 - ratio * 0.5), r)
		var c: Color = p.color
		(p.mat as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, (1.0 - ratio) * 0.85)

	var si := _seal_stamps.size() - 1
	while si >= 0:
		var s: Dictionary = _seal_stamps[si]
		s.t = float(s.t) + delta
		var ratio := float(s.t) / float(s.dur)
		if ratio >= 1.0:
			if is_instance_valid(s.node):
				(s.node as Node3D).queue_free()
			_seal_stamps.remove_at(si)
		else:
			var c: Color = s.color
			(s.mat as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, (1.0 - ratio) * 0.48)
		si -= 1

	for p in _chunk_pool:
		if not p.active:
			continue
		p.t += delta
		var ratio := float(p.t) / float(p.dur)
		if ratio >= 1.0:
			p.active = false
			(p.node as Node3D).visible = false
			continue
		var v: Vector3 = p.vel
		v.y -= 17.5 * delta
		var n: MeshInstance3D = p.node
		n.global_position += v * delta
		if n.global_position.y < 0.08 and v.y < 0.0:
			n.global_position.y = 0.08
			v.y = -v.y * 0.35
			v.x *= 0.65
			v.z *= 0.65
		p.vel = v
		var sc := float(p.scale0) * (1.0 - ratio * 0.85)
		n.scale = Vector3(sc, sc, sc)
		n.rotate_x(delta * 9.0)
		n.rotate_z(delta * 7.0)

	for p in _dmg_pool:
		if not p.active:
			continue
		p.t += delta
		var ratio := float(p.t) / float(p.dur)
		if ratio >= 1.0:
			p.active = false
			(p.node as Node3D).visible = false
			continue
		var v: Vector3 = p.vel
		v.y -= 8.0 * delta
		p.vel = v
		var lbl: Label3D = p.node
		lbl.global_position += v * delta
		var punch := 1.0 + sin(minf(ratio * 4.2, 1.0) * PI) * 0.28
		lbl.scale = Vector3.ONE * float(p.base_scale) * punch
		var c: Color = p.color
		var a := clampf(1.3 - ratio * 1.4, 0.0, 1.0)
		lbl.modulate = Color(c.r, c.g, c.b, a)
		lbl.outline_modulate = Color(0.11, 0.12, 0.16, a * 0.96)

	var mag_r2 := magnet_radius * magnet_radius
	var i := _gems_active.size() - 1
	while i >= 0:
		var g: Dictionary = _gems_active[i]
		if not g.active:
			_gems_active.remove_at(i)
			i -= 1
			continue
		g.age = float(g.age) + delta
		var pos: Vector3 = g.pos
		var vel: Vector3 = g.vel
		var to_p := Vector3(player_pos.x - pos.x, 0.0, player_pos.z - pos.z)
		var d2 := to_p.length_squared()
		if not g.magnet and float(g.age) > 0.12 and d2 <= mag_r2:
			g.magnet = true
			g.mag_speed = -3.8
		if g.magnet:
			g.mag_speed = clampf(float(g.mag_speed) + 54.0 * delta, -6.0, 26.0)
			var dir := (player_pos + Vector3(0, 0.65, 0) - pos)
			var dist := dir.length()
			if dist < 0.72:
				var kind := int(g.kind)
				var val := int(g.value)
				g.active = false
				(g.node as Node3D).visible = false
				_gems_active.remove_at(i)
				if kind == 4:
					on_heal.call(28.0)
				else:
					on_xp.call(val)
				i -= 1
				continue
			pos += (dir / maxf(dist, 0.001)) * float(g.mag_speed) * delta
		else:
			if pos.y > 0.28 or vel.y > 0.0:
				vel.y -= 17.0 * delta
				pos += vel * delta
				if pos.y < 0.28:
					pos.y = 0.28
					vel = Vector3.ZERO
				g.vel = vel
			pos.y = 0.28 + sin(float(g.age) * 3.6 + float(g.bob)) * 0.06
		g.pos = pos
		var gn: Node3D = g.node
		gn.global_position = pos
		(g.shadow as Node3D).position.y = -pos.y + 0.02
		i -= 1

	var ci := _chests_active.size() - 1
	while ci >= 0:
		var ch: Dictionary = _chests_active[ci]
		ch.age = float(ch.age) + delta
		var cn: Node3D = ch.node
		var cp: Vector3 = ch.pos
		cn.rotation.y = sin(float(ch.age) * 2.5) * 0.12
		if Vector2(player_pos.x - cp.x, player_pos.z - cp.z).length() < 1.55:
			ch.active = false
			cn.visible = false
			_chests_active.remove_at(ci)
			on_chest.call()
		ci -= 1
