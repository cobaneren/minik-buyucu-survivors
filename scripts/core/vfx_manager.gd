class_name VFXManager
extends Node3D

var halo_tex: GradientTexture2D

var _exp_pool: Array[Dictionary] = []
var _ring_pool: Array[Dictionary] = []
var _light_pool: Array[Dictionary] = []
var _beam_pool: Array[Dictionary] = []
var _spark_pool: Array[Dictionary] = []
var _dmg_pool: Array[Dictionary] = []
var _gem_pool: Array[Dictionary] = []
var _chest_pool: Array[Dictionary] = []

var _mat_add_sphere: StandardMaterial3D
var _sphere_mesh: SphereMesh
var _ring_mesh: TorusMesh
var _spark_mesh: BoxMesh
var _gem_mesh: CylinderMesh
var _quad_mesh: QuadMesh

var _gems_active: Array[Dictionary] = []
var _chests_active: Array[Dictionary] = []

const EXP_POOL_SIZE := 24
const RING_POOL_SIZE := 22
const LIGHT_POOL_SIZE := 4
const BEAM_POOL_SIZE := 40
const SPARK_POOL_SIZE := 140
const DMG_POOL_SIZE := 48
const GEM_POOL_SIZE := 260
const CHEST_POOL_SIZE := 6

func setup(shared_halo: GradientTexture2D) -> void:
	halo_tex = shared_halo
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 1.0
	_sphere_mesh.height = 2.0
	_sphere_mesh.radial_segments = 14
	_sphere_mesh.rings = 8

	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.84
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 20
	_ring_mesh.ring_segments = 6

	_spark_mesh = BoxMesh.new()
	_spark_mesh.size = Vector3(0.14, 0.14, 0.28)

	_gem_mesh = CylinderMesh.new()
	_gem_mesh.top_radius = 0.0
	_gem_mesh.bottom_radius = 0.22
	_gem_mesh.height = 0.34
	_gem_mesh.radial_segments = 4

	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = Vector2(1.0, 1.0)

	_mat_add_sphere = StandardMaterial3D.new()
	_mat_add_sphere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_add_sphere.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_add_sphere.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_add_sphere.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_init_pools()

func _make_add_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_color = col
	return m

func _init_pools() -> void:
	for i in range(EXP_POOL_SIZE):
		var mi := MeshInstance3D.new()
		mi.mesh = _sphere_mesh
		var m := _make_add_mat(Color.WHITE)
		mi.material_override = m
		mi.visible = false
		add_child(mi)
		_exp_pool.append({"node": mi, "mat": m, "active": false, "t": 0.0, "dur": 0.35, "max_r": 2.0, "color": Color.WHITE})

	for i in range(RING_POOL_SIZE):
		var mi := MeshInstance3D.new()
		mi.mesh = _ring_mesh
		var m := _make_add_mat(Color.WHITE)
		mi.material_override = m
		mi.visible = false
		add_child(mi)
		_ring_pool.append({"node": mi, "mat": m, "active": false, "t": 0.0, "dur": 0.4, "r0": 0.2, "r1": 3.0, "color": Color.WHITE})

	for i in range(LIGHT_POOL_SIZE):
		var l := OmniLight3D.new()
		l.light_energy = 0.0
		l.omni_range = 8.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_light_pool.append({"node": l, "active": false, "t": 0.0, "dur": 0.25, "energy": 3.0})

	for i in range(BEAM_POOL_SIZE):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.11, 0.11, 1.0)
		mi.mesh = bm
		var m := _make_add_mat(Color(1.0, 0.96, 0.45, 0.95))
		mi.material_override = m
		mi.visible = false
		add_child(mi)
		_beam_pool.append({"node": mi, "mat": m, "active": false, "t": 0.0, "dur": 0.18, "color": Color.WHITE})

	for i in range(SPARK_POOL_SIZE):
		var mi := MeshInstance3D.new()
		mi.mesh = _spark_mesh
		var m := _make_add_mat(Color.WHITE)
		mi.material_override = m
		mi.visible = false
		add_child(mi)
		_spark_pool.append({"node": mi, "mat": m, "active": false, "t": 0.0, "dur": 0.4, "vel": Vector3.ZERO, "color": Color.WHITE, "scale0": 1.0})

	for i in range(DMG_POOL_SIZE):
		var lbl := Label3D.new()
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.font_size = 38
		lbl.outline_size = 10
		lbl.outline_modulate = Color(0.05, 0.05, 0.10, 0.95)
		lbl.pixel_size = 0.014
		lbl.visible = false
		add_child(lbl)
		_dmg_pool.append({"node": lbl, "active": false, "t": 0.0, "dur": 0.65, "vel": Vector3.ZERO, "base_scale": 1.0, "color": Color.WHITE})

	for i in range(GEM_POOL_SIZE):
		var root := Node3D.new()
		var top := MeshInstance3D.new()
		top.mesh = _gem_mesh
		top.position.y = 0.17
		var bot := MeshInstance3D.new()
		bot.mesh = _gem_mesh
		bot.rotation_degrees.x = 180.0
		bot.position.y = -0.17
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.32, 1.0, 0.58)
		top.material_override = mat
		bot.material_override = mat
		var halo := MeshInstance3D.new()
		halo.mesh = _quad_mesh
		var hmat := StandardMaterial3D.new()
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		hmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		hmat.albedo_texture = halo_tex
		hmat.albedo_color = Color(0.35, 1.0, 0.6, 0.55)
		halo.material_override = hmat
		halo.scale = Vector3(1.1, 1.1, 1.1)
		root.add_child(top)
		root.add_child(bot)
		root.add_child(halo)
		root.visible = false
		add_child(root)
		_gem_pool.append({
			"node": root, "mat": mat, "hmat": hmat, "active": false,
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
	bm.size = Vector3(1.05, 0.68, 0.78)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.25, 0.14)
	wood.roughness = 0.55
	body.mesh = bm
	body.material_override = wood
	body.position.y = 0.34
	root.add_child(body)

	var lid := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(1.12, 0.26, 0.86)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.80, 0.22)
	gold.metallic = 0.65
	gold.roughness = 0.28
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.72, 0.15) * 0.65
	lid.mesh = lm
	lid.material_override = gold
	lid.position.y = 0.76
	root.add_child(lid)

	var lock := MeshInstance3D.new()
	var lkm := BoxMesh.new()
	lkm.size = Vector3(0.24, 0.26, 0.14)
	lock.mesh = lkm
	lock.material_override = gold
	lock.position = Vector3(0.0, 0.56, 0.42)
	root.add_child(lock)

	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.68
	cyl.bottom_radius = 0.92
	cyl.height = 9.0
	cyl.radial_segments = 12
	var bmat := _make_add_mat(Color(1.0, 0.85, 0.32, 0.18))
	beam.mesh = cyl
	beam.material_override = bmat
	beam.position.y = 4.5
	root.add_child(beam)
	return root

func reset_all() -> void:
	for p in _exp_pool:
		p.active = false
		(p.node as Node3D).visible = false
	for p in _ring_pool:
		p.active = false
		(p.node as Node3D).visible = false
	for p in _light_pool:
		p.active = false
		(p.node as Node3D).visible = false
	for p in _beam_pool:
		p.active = false
		(p.node as Node3D).visible = false
	for p in _spark_pool:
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
	_gems_active.clear()
	_chests_active.clear()

func spawn_explosion(pos: Vector3, max_radius: float, color: Color, dur: float = 0.34, with_light: bool = true) -> void:
	for p in _exp_pool:
		if not p.active:
			p.active = true
			p.t = 0.0
			p.dur = dur
			p.max_r = max_radius
			p.color = color
			var n: MeshInstance3D = p.node
			n.global_position = pos
			n.scale = Vector3(0.25, 0.25, 0.25)
			n.visible = true
			(p.mat as StandardMaterial3D).albedo_color = Color(color.r, color.g, color.b, 0.85)
			break
	spawn_ring(Vector3(pos.x, 0.09, pos.z), 0.3, max_radius * 1.12, color, dur * 1.15)
	if with_light:
		spawn_flash_light(pos + Vector3(0, 0.8, 0), color, max_radius * 2.5, 3.2, 0.24)

func spawn_ring(pos: Vector3, start_r: float, end_r: float, color: Color, dur: float = 0.38) -> void:
	for p in _ring_pool:
		if not p.active:
			p.active = true
			p.t = 0.0
			p.dur = dur
			p.r0 = start_r
			p.r1 = end_r
			p.color = color
			var n: MeshInstance3D = p.node
			n.global_position = pos
			n.scale = Vector3(start_r, 0.25, start_r)
			n.visible = true
			(p.mat as StandardMaterial3D).albedo_color = Color(color.r, color.g, color.b, 0.9)
			break

func spawn_flash_light(pos: Vector3, color: Color, omni_range: float, energy: float, dur: float) -> void:
	for p in _light_pool:
		if not p.active:
			p.active = true
			p.t = 0.0
			p.dur = dur
			p.energy = energy
			var l: OmniLight3D = p.node
			l.global_position = pos
			l.light_color = color
			l.omni_range = omni_range
			l.light_energy = energy
			l.visible = true
			break

func spawn_lightning_chain(from_pos: Vector3, to_pos: Vector3, color: Color, thickness: float = 1.0, segments: int = 4) -> void:
	var prev := from_pos
	for s in range(1, segments + 1):
		var alpha := float(s) / float(segments)
		var next := from_pos.lerp(to_pos, alpha)
		if s < segments:
			next += Vector3(randf_range(-0.55, 0.55), randf_range(-0.25, 0.45), randf_range(-0.55, 0.55))
		_spawn_beam_segment(prev, next, color, thickness)
		prev = next

func _spawn_beam_segment(a: Vector3, b: Vector3, color: Color, thickness: float) -> void:
	var dist := a.distance_to(b)
	if dist < 0.05:
		return
	for p in _beam_pool:
		if not p.active:
			p.active = true
			p.t = 0.0
			p.dur = 0.20
			p.color = color
			var n: MeshInstance3D = p.node
			n.global_position = (a + b) * 0.5
			var dir := (b - a).normalized()
			if absf(dir.dot(Vector3.UP)) > 0.98:
				n.look_at(b, Vector3.RIGHT)
			else:
				n.look_at(b, Vector3.UP)
			n.scale = Vector3(thickness, thickness, dist)
			n.visible = true
			(p.mat as StandardMaterial3D).albedo_color = Color(color.r, color.g, color.b, 1.0)
			break

func spawn_sparks(pos: Vector3, color: Color, count: int = 8, speed: float = 6.0, scale_mult: float = 1.0) -> void:
	var spawned := 0
	for p in _spark_pool:
		if not p.active:
			p.active = true
			p.t = 0.0
			p.dur = randf_range(0.24, 0.46)
			var ang := randf_range(0.0, TAU)
			var spd := randf_range(speed * 0.45, speed * 1.15)
			p.vel = Vector3(cos(ang) * spd, randf_range(2.2, 6.2), sin(ang) * spd)
			p.color = color
			p.scale0 = randf_range(0.75, 1.35) * scale_mult
			var n: MeshInstance3D = p.node
			n.global_position = pos
			n.scale = Vector3.ONE * p.scale0
			n.visible = true
			(p.mat as StandardMaterial3D).albedo_color = Color(color.r, color.g, color.b, 1.0)
			spawned += 1
			if spawned >= count:
				break

func spawn_damage_number(pos: Vector3, amount: int, is_crit: bool = false, custom_color: Color = Color(1, 1, 1, 0)) -> void:
	for p in _dmg_pool:
		if not p.active:
			p.active = true
			p.t = 0.0
			p.dur = 0.68 if not is_crit else 0.85
			p.vel = Vector3(randf_range(-1.2, 1.2), randf_range(3.2, 4.6), randf_range(-0.6, 0.6))
			var lbl: Label3D = p.node
			lbl.global_position = pos + Vector3(randf_range(-0.35, 0.35), 1.05, randf_range(-0.25, 0.25))
			if is_crit:
				lbl.text = "%d!" % amount
				p.color = Color(1.0, 0.88, 0.26)
				p.base_scale = 1.42
			elif custom_color.a > 0.0:
				lbl.text = "%d" % amount
				p.color = custom_color
				p.base_scale = 1.06
			else:
				lbl.text = "%d" % amount
				p.color = Color(1.0, 0.98, 0.94)
				p.base_scale = 0.98
			lbl.modulate = p.color
			lbl.outline_modulate = Color(0.04, 0.05, 0.12, 0.95)
			lbl.scale = Vector3.ONE * p.base_scale
			lbl.visible = true
			break

func spawn_popup_text(pos: Vector3, text: String, color: Color) -> void:
	for p in _dmg_pool:
		if not p.active:
			p.active = true
			p.t = 0.0
			p.dur = 1.0
			p.vel = Vector3(0.0, 2.8, 0.0)
			p.color = color
			p.base_scale = 1.25
			var lbl: Label3D = p.node
			lbl.global_position = pos + Vector3(0.0, 1.45, 0.0)
			lbl.text = text
			lbl.modulate = color
			lbl.scale = Vector3.ONE * p.base_scale
			lbl.visible = true
			break

func spawn_pickup(pos: Vector3, kind: int, value: int = 1) -> void:
	# kind: 0 = green xp, 1 = blue xp, 2 = magenta xp, 3 = magnet star, 4 = healing heart flask
	for p in _gem_pool:
		if not p.active:
			p.active = true
			p.kind = kind
			p.value = value
			p.pos = Vector3(pos.x, 0.45, pos.z)
			var ang := randf_range(0.0, TAU)
			p.vel = Vector3(cos(ang) * randf_range(0.8, 2.6), randf_range(2.8, 4.4), sin(ang) * randf_range(0.8, 2.6))
			p.magnet = false
			p.mag_speed = 0.0
			p.age = 0.0
			p.bob = randf_range(0.0, TAU)
			var col := Color(0.32, 0.98, 0.56)
			var sc := 0.95
			match kind:
				1:
					col = Color(0.32, 0.78, 1.0)
					sc = 1.15
				2:
					col = Color(0.96, 0.42, 0.95)
					sc = 1.38
				3:
					col = Color(1.0, 0.88, 0.25)
					sc = 1.55
				4:
					col = Color(1.0, 0.34, 0.48)
					sc = 1.45
			(p.mat as StandardMaterial3D).albedo_color = col
			(p.hmat as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.58)
			var n: Node3D = p.node
			n.global_position = p.pos
			n.scale = Vector3.ONE * sc
			n.visible = true
			_gems_active.append(p)
			return

func trigger_global_magnet() -> void:
	for p in _gems_active:
		if p.active and int(p.kind) <= 2:
			p.magnet = true
			p.mag_speed = -3.8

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
			spawn_ring(Vector3(pos.x, 0.1, pos.z), 0.5, 4.5, Color(1.0, 0.84, 0.28), 0.7)
			spawn_sparks(pos + Vector3(0, 0.6, 0), Color(1.0, 0.88, 0.3), 18, 8.0, 1.2)
			return

func update_all(delta: float, player_pos: Vector3, magnet_radius: float, on_xp: Callable, on_heal: Callable, on_magnet: Callable, on_chest: Callable) -> void:
	for p in _exp_pool:
		if not p.active:
			continue
		p.t += delta
		var ratio := float(p.t) / float(p.dur)
		if ratio >= 1.0:
			p.active = false
			(p.node as Node3D).visible = false
			continue
		var ease_out := 1.0 - pow(1.0 - ratio, 3.0)
		var r := lerpf(0.25, float(p.max_r), ease_out)
		(p.node as Node3D).scale = Vector3(r, r, r)
		var c: Color = p.color
		(p.mat as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, (1.0 - ratio) * 0.82)

	for p in _ring_pool:
		if not p.active:
			continue
		p.t += delta
		var ratio := float(p.t) / float(p.dur)
		if ratio >= 1.0:
			p.active = false
			(p.node as Node3D).visible = false
			continue
		var ease_out := 1.0 - pow(1.0 - ratio, 2.5)
		var r := lerpf(float(p.r0), float(p.r1), ease_out)
		(p.node as Node3D).scale = Vector3(r, 0.22 * (1.0 - ratio * 0.5), r)
		var c: Color = p.color
		(p.mat as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, (1.0 - ratio) * 0.9)

	for p in _light_pool:
		if not p.active:
			continue
		p.t += delta
		var ratio := float(p.t) / float(p.dur)
		if ratio >= 1.0:
			p.active = false
			(p.node as Node3D).visible = false
			continue
		(p.node as OmniLight3D).light_energy = float(p.energy) * (1.0 - ratio)

	for p in _beam_pool:
		if not p.active:
			continue
		p.t += delta
		var ratio := float(p.t) / float(p.dur)
		if ratio >= 1.0:
			p.active = false
			(p.node as Node3D).visible = false
			continue
		var c: Color = p.color
		(p.mat as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, 1.0 - ratio)

	for p in _spark_pool:
		if not p.active:
			continue
		p.t += delta
		var ratio := float(p.t) / float(p.dur)
		if ratio >= 1.0:
			p.active = false
			(p.node as Node3D).visible = false
			continue
		var v: Vector3 = p.vel
		v.y -= 13.5 * delta
		p.vel = v
		var n: MeshInstance3D = p.node
		n.global_position += v * delta
		var sc := float(p.scale0) * (1.0 - ratio)
		n.scale = Vector3(sc, sc, sc)
		n.rotate_x(delta * 8.0)
		n.rotate_y(delta * 6.0)
		var c: Color = p.color
		(p.mat as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, 1.0 - ratio)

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
		v.y -= 7.2 * delta
		p.vel = v
		var lbl: Label3D = p.node
		lbl.global_position += v * delta
		var punch := 1.0 + sin(minf(ratio * 4.0, 1.0) * PI) * 0.28
		lbl.scale = Vector3.ONE * float(p.base_scale) * punch
		var c: Color = p.color
		var a := clampf(1.3 - ratio * 1.4, 0.0, 1.0)
		lbl.modulate = Color(c.r, c.g, c.b, a)
		lbl.outline_modulate = Color(0.04, 0.05, 0.12, a * 0.95)

	# Update XP gems & pickups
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
		if not g.magnet and float(g.age) > 0.14 and d2 <= mag_r2:
			g.magnet = true
			g.mag_speed = -4.2 # Reverse kick swoop!
		if g.magnet:
			var spd := float(g.mag_speed) + 48.0 * delta
			g.mag_speed = clampf(spd, -8.0, 24.0)
			var dir := (player_pos + Vector3(0, 0.75, 0) - pos)
			var dist := dir.length()
			if dist < 0.72:
				var kind := int(g.kind)
				var val := int(g.value)
				g.active = false
				(g.node as Node3D).visible = false
				_gems_active.remove_at(i)
				if kind <= 2:
					on_xp.call(val)
				elif kind == 3:
					on_magnet.call()
				elif kind == 4:
					on_heal.call(32.0)
				i -= 1
				continue
			pos += (dir / maxf(dist, 0.001)) * float(g.mag_speed) * delta
		else:
			if pos.y > 0.45 or vel.y > 0.0:
				vel.y -= 15.0 * delta
				pos += vel * delta
				if pos.y < 0.45:
					pos.y = 0.45
					vel = Vector3.ZERO
				g.vel = vel
			pos.y = 0.45 + sin(float(g.age) * 3.8 + float(g.bob)) * 0.12
		# Despawn super far gems smoothly to keep pool fresh
		if d2 > 2200.0:
			g.active = false
			(g.node as Node3D).visible = false
			_gems_active.remove_at(i)
			i -= 1
			continue
		g.pos = pos
		var gn: Node3D = g.node
		gn.global_position = pos
		gn.rotate_y(delta * 2.8)
		i -= 1

	# Update Boss Treasure Chests
	var ci := _chests_active.size() - 1
	while ci >= 0:
		var ch: Dictionary = _chests_active[ci]
		ch.age = float(ch.age) + delta
		var cn: Node3D = ch.node
		var cp: Vector3 = ch.pos
		cn.rotate_y(delta * 1.4)
		cn.position.y = sin(float(ch.age) * 3.0) * 0.12
		if Vector2(player_pos.x - cp.x, player_pos.z - cp.z).length() < 1.55:
			ch.active = false
			cn.visible = false
			_chests_active.remove_at(ci)
			on_chest.call()
		ci -= 1
