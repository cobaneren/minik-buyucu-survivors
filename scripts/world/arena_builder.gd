class_name ArenaBuilder
extends Node3D

var _ground_mesh: MeshInstance3D
var _ground_mat: ShaderMaterial
var _fireflies: CPUParticles3D
var _props_root: Node3D
var _prop_cells: Dictionary = {}
var _last_cell := Vector2i(9999, 9999)
var _halo_tex: GradientTexture2D
var _mats: Dictionary = {}
var _meshes: Dictionary = {}

const CELL_SIZE := 15.0
const VIEW_CELLS := 3

func setup(halo_texture: GradientTexture2D) -> void:
	_halo_tex = halo_texture
	_init_shared_assets()
	_setup_environment()
	_setup_lights()
	_setup_ground()
	_setup_fireflies()
	_props_root = Node3D.new()
	_props_root.name = "PropsRoot"
	add_child(_props_root)
	update_around(Vector3.ZERO)

func _init_shared_assets() -> void:
	var f_shader := load("res://shaders/fresnel_glow.gdshader") as Shader

	var cyan_c := ShaderMaterial.new()
	cyan_c.shader = f_shader
	cyan_c.set_shader_parameter("base_color", Color(0.10, 0.56, 0.88))
	cyan_c.set_shader_parameter("rim_color", Color(0.55, 1.0, 1.0))
	cyan_c.set_shader_parameter("rim_strength", 2.1)
	_mats["crystal_cyan"] = cyan_c

	var gold_c := ShaderMaterial.new()
	gold_c.shader = f_shader
	gold_c.set_shader_parameter("base_color", Color(0.88, 0.44, 0.14))
	gold_c.set_shader_parameter("rim_color", Color(1.0, 0.90, 0.42))
	gold_c.set_shader_parameter("rim_strength", 2.0)
	_mats["crystal_gold"] = gold_c

	var make_std := func(col: Color, rough: float, met: float = 0.0, em_str: float = 0.0) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = met
		if em_str > 0.0:
			m.emission_enabled = true
			m.emission = col * em_str
		return m

	var make_glow_disc := func(col: Color) -> StandardMaterial3D:
		var d := StandardMaterial3D.new()
		d.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		d.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		d.albedo_texture = _halo_tex
		d.albedo_color = col
		d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		d.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		return d

	_mats["bark"] = make_std.call(Color(0.38, 0.24, 0.17), 0.88)
	_mats["leaf_dark"] = make_std.call(Color(0.11, 0.42, 0.34), 0.72, 0.0, 0.08)
	_mats["leaf_mid"] = make_std.call(Color(0.16, 0.58, 0.44), 0.65, 0.0, 0.14)
	_mats["leaf_top"] = make_std.call(Color(0.28, 0.76, 0.58), 0.58, 0.0, 0.20)
	_mats["blossom_leaf"] = make_std.call(Color(0.95, 0.54, 0.74), 0.62, 0.0, 0.22)
	_mats["lantern"] = make_std.call(Color(1.0, 0.88, 0.42), 0.2, 0.0, 2.2)
	_mats["gold_trim"] = make_std.call(Color(1.0, 0.80, 0.28), 0.28, 0.62, 0.35)
	_mats["stone"] = make_std.call(Color(0.28, 0.32, 0.44), 0.85)
	_mats["rune_cyan"] = make_std.call(Color(0.45, 0.98, 1.0), 0.15, 0.0, 2.0)
	_mats["stem"] = make_std.call(Color(0.96, 0.90, 0.78), 0.78)
	_mats["cap_coral"] = make_std.call(Color(0.98, 0.34, 0.40), 0.46, 0.0, 0.38)
	_mats["cap_aqua"] = make_std.call(Color(0.22, 0.90, 0.82), 0.42, 0.0, 0.48)
	_mats["grass"] = make_std.call(Color(0.20, 0.62, 0.42), 0.75, 0.0, 0.10)
	_mats["disc_cyan"] = make_glow_disc.call(Color(0.32, 0.92, 0.98, 0.28))
	_mats["disc_gold"] = make_glow_disc.call(Color(1.0, 0.76, 0.28, 0.30))

	# Shared low-poly stylized meshes
	var disc_q := QuadMesh.new()
	disc_q.size = Vector2(2.8, 2.8)
	_meshes["glow_disc"] = disc_q

	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.38
	trunk.height = 1.9
	trunk.radial_segments = 7
	_meshes["trunk"] = trunk

	var canopy1 := CylinderMesh.new()
	canopy1.top_radius = 0.42
	canopy1.bottom_radius = 1.55
	canopy1.height = 1.45
	canopy1.radial_segments = 9
	_meshes["canopy1"] = canopy1

	var canopy2 := CylinderMesh.new()
	canopy2.top_radius = 0.26
	canopy2.bottom_radius = 1.18
	canopy2.height = 1.25
	canopy2.radial_segments = 9
	_meshes["canopy2"] = canopy2

	var canopy3 := CylinderMesh.new()
	canopy3.top_radius = 0.04
	canopy3.bottom_radius = 0.76
	canopy3.height = 1.05
	canopy3.radial_segments = 8
	_meshes["canopy3"] = canopy3

	var lantern_s := SphereMesh.new()
	lantern_s.radius = 0.16
	lantern_s.height = 0.36
	lantern_s.radial_segments = 8
	lantern_s.rings = 5
	_meshes["lantern"] = lantern_s

	var shard_big := CylinderMesh.new()
	shard_big.top_radius = 0.03
	shard_big.bottom_radius = 0.24
	shard_big.height = 1.38
	shard_big.radial_segments = 5
	_meshes["shard_big"] = shard_big

	var shard_sm := CylinderMesh.new()
	shard_sm.top_radius = 0.02
	shard_sm.bottom_radius = 0.16
	shard_sm.height = 0.85
	shard_sm.radial_segments = 5
	_meshes["shard_sm"] = shard_sm

	var m_stem := CylinderMesh.new()
	m_stem.top_radius = 0.12
	m_stem.bottom_radius = 0.19
	m_stem.height = 0.48
	m_stem.radial_segments = 7
	_meshes["m_stem"] = m_stem

	var m_cap := SphereMesh.new()
	m_cap.radius = 0.42
	m_cap.height = 0.38
	m_cap.radial_segments = 10
	m_cap.rings = 5
	_meshes["m_cap"] = m_cap

	var m_spot := SphereMesh.new()
	m_spot.radius = 0.08
	m_spot.height = 0.08
	m_spot.radial_segments = 6
	m_spot.rings = 4
	_meshes["m_spot"] = m_spot

	var obelisk := CylinderMesh.new()
	obelisk.top_radius = 0.28
	obelisk.bottom_radius = 0.46
	obelisk.height = 1.85
	obelisk.radial_segments = 6
	_meshes["obelisk"] = obelisk

	var band := TorusMesh.new()
	band.inner_radius = 0.30
	band.outer_radius = 0.40
	band.rings = 10
	band.ring_segments = 5
	_meshes["band"] = band

	var grass_blade := CylinderMesh.new()
	grass_blade.top_radius = 0.01
	grass_blade.bottom_radius = 0.08
	grass_blade.height = 0.42
	grass_blade.radial_segments = 4
	_meshes["grass_blade"] = grass_blade

func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.065, 0.095, 0.19)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.48, 0.68)
	env.ambient_light_energy = 1.05
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.glow_enabled = true
	env.glow_intensity = 0.92
	env.glow_strength = 1.08
	env.glow_bloom = 0.26
	env.glow_hdr_threshold = 0.80
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.15, 0.28)
	env.fog_density = 0.0085
	we.environment = env
	add_child(we)

func _setup_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "MoonLight"
	sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.48
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 42.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "AzureRimFill"
	fill.rotation_degrees = Vector3(-34.0, 146.0, 0.0)
	fill.light_color = Color(0.55, 0.84, 1.0)
	fill.light_energy = 0.56
	fill.shadow_enabled = false
	add_child(fill)

func _setup_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(200.0, 200.0)
	plane.subdivide_width = 1
	plane.subdivide_depth = 1
	var shader := load("res://shaders/enchanted_ground.gdshader") as Shader
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = shader
	_ground_mesh = MeshInstance3D.new()
	_ground_mesh.name = "EnchantedGround"
	_ground_mesh.mesh = plane
	_ground_mesh.material_override = _ground_mat
	_ground_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground_mesh)

func _setup_fireflies() -> void:
	_fireflies = CPUParticles3D.new()
	_fireflies.name = "Fireflies"
	_fireflies.amount = 48
	_fireflies.lifetime = 4.6
	_fireflies.preprocess = 3.0
	_fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fireflies.emission_box_extents = Vector3(19.0, 2.8, 19.0)
	_fireflies.direction = Vector3(0.0, 1.0, 0.0)
	_fireflies.spread = 180.0
	_fireflies.gravity = Vector3(0.0, 0.12, 0.0)
	_fireflies.initial_velocity_min = 0.35
	_fireflies.initial_velocity_max = 0.9
	_fireflies.scale_amount_min = 0.18
	_fireflies.scale_amount_max = 0.42
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _halo_tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = mat
	_fireflies.mesh = q
	var grad := Gradient.new()
	grad.set_color(0, Color(0.5, 1.0, 0.95, 0.0))
	grad.add_point(0.22, Color(1.0, 0.90, 0.45, 0.92))
	grad.add_point(0.74, Color(0.45, 0.98, 0.95, 0.78))
	grad.set_color(grad.get_point_count() - 1, Color(0.45, 0.98, 0.95, 0.0))
	_fireflies.color_ramp = grad
	_fireflies.position = Vector3(0.0, 1.8, 0.0)
	add_child(_fireflies)

func update_around(player_pos: Vector3) -> void:
	if _ground_mesh:
		_ground_mesh.position = Vector3(
			floor(player_pos.x / 20.0) * 20.0,
			0.0,
			floor(player_pos.z / 20.0) * 20.0
		)
	if _ground_mat:
		_ground_mat.set_shader_parameter("player_xz", Vector2(player_pos.x, player_pos.z))
	if _fireflies:
		_fireflies.position = Vector3(player_pos.x, 1.8, player_pos.z)

	var cx := int(floor(player_pos.x / CELL_SIZE))
	var cz := int(floor(player_pos.z / CELL_SIZE))
	var cell := Vector2i(cx, cz)
	if cell == _last_cell:
		return
	_last_cell = cell

	var wanted: Dictionary = {}
	for dx in range(-VIEW_CELLS, VIEW_CELLS + 1):
		for dz in range(-VIEW_CELLS, VIEW_CELLS + 1):
			var key := Vector2i(cx + dx, cz + dz)
			wanted[key] = true
			if not _prop_cells.has(key):
				_prop_cells[key] = _spawn_cell(key)

	var to_remove: Array = []
	for key in _prop_cells.keys():
		if not wanted.has(key):
			to_remove.append(key)
	for key in to_remove:
		var node: Node3D = _prop_cells[key]
		if is_instance_valid(node):
			node.queue_free()
		_prop_cells.erase(key)

func _add_m(parent: Node3D, mesh_key: String, mat_key: String, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[mesh_key]
	mi.material_override = _mats[mat_key]
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi

func _spawn_cell(cell: Vector2i) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cell.x * 73856093 ^ cell.y * 19349663) + 424242
	var base_x := float(cell.x) * CELL_SIZE
	var base_z := float(cell.y) * CELL_SIZE

	# Decorative scenic framing props (3-5 per cell)
	var count := rng.randi_range(3, 5)
	for i in range(count):
		var px := base_x + rng.randf_range(1.2, CELL_SIZE - 1.2)
		var pz := base_z + rng.randf_range(1.2, CELL_SIZE - 1.2)
		if Vector2(px, pz).length() < 5.6:
			continue
		var roll := rng.randf()
		var prop: Node3D
		if roll < 0.28:
			prop = _make_fantasy_tree(rng)
		elif roll < 0.56:
			prop = _make_crystal_cluster(rng)
		elif roll < 0.80:
			prop = _make_toadstool(rng)
		else:
			prop = _make_rune_obelisk(rng)
		prop.position = Vector3(px, 0.0, pz)
		prop.rotation.y = rng.randf_range(0.0, TAU)
		var s := rng.randf_range(0.85, 1.25)
		prop.scale = Vector3(s, s, s)
		root.add_child(prop)

	# Soft little grass tuft clusters
	for g in range(4):
		var gx := base_x + rng.randf_range(1.0, CELL_SIZE - 1.0)
		var gz := base_z + rng.randf_range(1.0, CELL_SIZE - 1.0)
		if Vector2(gx, gz).length() < 2.8:
			continue
		var tuft := Node3D.new()
		tuft.position = Vector3(gx, 0.0, gz)
		for b in range(3):
			var ang := TAU * float(b) / 3.0 + rng.randf_range(-0.3, 0.3)
			_add_m(tuft, "grass_blade", "grass", Vector3(cos(ang) * 0.14, 0.18, sin(ang) * 0.14), Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20)))
		root.add_child(tuft)

	_props_root.add_child(root)
	return root

func _make_fantasy_tree(rng: RandomNumberGenerator) -> Node3D:
	var g := Node3D.new()
	_add_m(g, "trunk", "bark", Vector3(0, 0.9, 0))
	var blossom := rng.randf() < 0.25
	_add_m(g, "canopy1", "blossom_leaf" if blossom else "leaf_dark", Vector3(0, 2.05, 0))
	_add_m(g, "canopy2", "blossom_leaf" if blossom else "leaf_mid", Vector3(0, 2.90, 0))
	_add_m(g, "canopy3", "blossom_leaf" if blossom else "leaf_top", Vector3(0, 3.65, 0))
	# Dangling fairy lantern with warm glow pool on ground
	var lang := rng.randf_range(0.0, TAU)
	var lx := cos(lang) * 1.15
	var lz := sin(lang) * 1.15
	_add_m(g, "lantern", "lantern", Vector3(lx, 1.38, lz))
	_add_m(g, "glow_disc", "disc_gold", Vector3(lx, 0.04, lz), Vector3(-90, 0, 0), Vector3(1.15, 1.15, 1.0))
	return g

func _make_crystal_cluster(rng: RandomNumberGenerator) -> Node3D:
	var g := Node3D.new()
	var is_cyan := rng.randf() < 0.62
	var mat_key := "crystal_cyan" if is_cyan else "crystal_gold"
	_add_m(g, "shard_big", mat_key, Vector3(0, 0.62, 0), Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-12, 12)))
	_add_m(g, "shard_sm", mat_key, Vector3(-0.28, 0.38, 0.16), Vector3(14, 40, 24))
	_add_m(g, "shard_sm", mat_key, Vector3(0.28, 0.36, -0.14), Vector3(-16, -20, -26))
	_add_m(g, "glow_disc", "disc_cyan" if is_cyan else "disc_gold", Vector3(0, 0.04, 0), Vector3(-90, 0, 0))
	return g

func _make_toadstool(rng: RandomNumberGenerator) -> Node3D:
	var g := Node3D.new()
	var is_coral := rng.randf() < 0.55
	var cap_key := "cap_coral" if is_coral else "cap_aqua"
	_add_m(g, "m_stem", "stem", Vector3(0, 0.24, 0))
	_add_m(g, "m_cap", cap_key, Vector3(0, 0.48, 0))
	_add_m(g, "m_spot", "stem", Vector3(-0.18, 0.64, -0.12))
	_add_m(g, "m_spot", "stem", Vector3(0.18, 0.63, 0.14))
	_add_m(g, "m_spot", "stem", Vector3(0.02, 0.67, -0.20))
	# Cute little baby mushroom beside it
	_add_m(g, "m_stem", "stem", Vector3(0.36, 0.14, 0.18), Vector3(0, 0, -10), Vector3(0.55, 0.55, 0.55))
	_add_m(g, "m_cap", cap_key, Vector3(0.38, 0.28, 0.18), Vector3(0, 0, -10), Vector3(0.55, 0.55, 0.55))
	return g

func _make_rune_obelisk(rng: RandomNumberGenerator) -> Node3D:
	var g := Node3D.new()
	_add_m(g, "obelisk", "stone", Vector3(0, 0.90, 0))
	_add_m(g, "band", "gold_trim", Vector3(0, 0.35, 0), Vector3(0, 0, 0), Vector3(1.12, 1.0, 1.12))
	_add_m(g, "band", "gold_trim", Vector3(0, 1.48, 0), Vector3(0, 0, 0), Vector3(0.86, 1.0, 0.86))
	_add_m(g, "shard_sm", "rune_cyan", Vector3(0, 2.25, 0), Vector3(0, rng.randf_range(0, 90), 0), Vector3(0.85, 0.72, 0.85))
	_add_m(g, "glow_disc", "disc_cyan", Vector3(0, 0.04, 0), Vector3(-90, 0, 0), Vector3(1.0, 1.0, 1.0))
	return g
