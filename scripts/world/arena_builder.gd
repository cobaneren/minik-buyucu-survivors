class_name ArenaBuilder
extends Node3D

var _ground_mesh: MeshInstance3D
var _ground_mat: ShaderMaterial
var _fireflies: CPUParticles3D
var _props_root: Node3D
var _prop_cells: Dictionary = {}
var _last_cell := Vector2i(9999, 9999)
var _halo_tex: GradientTexture2D

const CELL_SIZE := 14.0
const VIEW_CELLS := 3

func setup(halo_texture: GradientTexture2D) -> void:
	_halo_tex = halo_texture
	_setup_environment()
	_setup_lights()
	_setup_ground()
	_setup_fireflies()
	_props_root = Node3D.new()
	_props_root.name = "PropsRoot"
	add_child(_props_root)
	update_around(Vector3.ZERO)

func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.068, 0.145)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.36, 0.58)
	env.ambient_light_energy = 0.92
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_strength = 1.05
	env.glow_bloom = 0.24
	env.glow_hdr_threshold = 0.82
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Color(0.075, 0.095, 0.19)
	env.fog_density = 0.011
	we.environment = env
	add_child(we)

func _setup_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "MoonLight"
	sun.rotation_degrees = Vector3(-56.0, -34.0, 0.0)
	sun.light_color = Color(0.92, 0.94, 1.0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 44.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "WarmRimFill"
	fill.rotation_degrees = Vector3(-35.0, 142.0, 0.0)
	fill.light_color = Color(1.0, 0.80, 0.55)
	fill.light_energy = 0.42
	fill.shadow_enabled = false
	add_child(fill)

func _setup_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(180.0, 180.0)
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
	_fireflies.amount = 42
	_fireflies.lifetime = 4.5
	_fireflies.preprocess = 3.0
	_fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fireflies.emission_box_extents = Vector3(18.0, 2.2, 18.0)
	_fireflies.direction = Vector3(0.0, 1.0, 0.0)
	_fireflies.spread = 180.0
	_fireflies.gravity = Vector3(0.0, 0.08, 0.0)
	_fireflies.initial_velocity_min = 0.25
	_fireflies.initial_velocity_max = 0.7
	_fireflies.scale_amount_min = 0.14
	_fireflies.scale_amount_max = 0.34
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _halo_tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = false
	q.material = mat
	_fireflies.mesh = q
	var grad := Gradient.new()
	grad.set_color(0, Color(0.5, 0.98, 0.95, 0.0))
	grad.add_point(0.25, Color(1.0, 0.88, 0.48, 0.85))
	grad.add_point(0.75, Color(0.45, 0.95, 0.92, 0.72))
	grad.set_color(grad.get_point_count() - 1, Color(0.45, 0.95, 0.92, 0.0))
	_fireflies.color_ramp = grad
	_fireflies.position = Vector3(0.0, 1.6, 0.0)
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
		_fireflies.position = Vector3(player_pos.x, 1.6, player_pos.z)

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

func _spawn_cell(cell: Vector2i) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cell.x * 73856093 ^ cell.y * 19349663) + 424242
	var base_x := float(cell.x) * CELL_SIZE
	var base_z := float(cell.y) * CELL_SIZE
	var count := rng.randi_range(2, 4)

	for i in range(count):
		var px := base_x + rng.randf_range(1.2, CELL_SIZE - 1.2)
		var pz := base_z + rng.randf_range(1.2, CELL_SIZE - 1.2)
		# Keep spawn origin clear for dramatic start vista
		if Vector2(px, pz).length() < 4.5:
			continue
		var roll := rng.randf()
		var prop: Node3D
		if roll < 0.36:
			prop = _make_crystal_cluster(rng)
		elif roll < 0.72:
			prop = _make_toadstool(rng)
		else:
			prop = _make_rune_stone(rng)
		prop.position = Vector3(px, 0.0, pz)
		prop.rotation.y = rng.randf_range(0.0, TAU)
		var s := rng.randf_range(0.85, 1.35)
		prop.scale = Vector3(s, s, s)
		root.add_child(prop)

	_props_root.add_child(root)
	return root

func _make_crystal_cluster(rng: RandomNumberGenerator) -> Node3D:
	var g := Node3D.new()
	var is_cyan := rng.randf() < 0.65
	var f_shader := load("res://shaders/fresnel_glow.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = f_shader
	if is_cyan:
		mat.set_shader_parameter("base_color", Color(0.12, 0.45, 0.72))
		mat.set_shader_parameter("rim_color", Color(0.45, 0.98, 1.0))
	else:
		mat.set_shader_parameter("base_color", Color(0.75, 0.38, 0.14))
		mat.set_shader_parameter("rim_color", Color(1.0, 0.82, 0.38))
	mat.set_shader_parameter("rim_strength", 1.75)

	var shard_count := rng.randi_range(2, 3)
	for i in range(shard_count):
		var h := rng.randf_range(0.65, 1.35) if i == 0 else rng.randf_range(0.4, 0.85)
		var m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.02
		cyl.bottom_radius = rng.randf_range(0.14, 0.24)
		cyl.height = h
		cyl.radial_segments = 5
		m.mesh = cyl
		m.material_override = mat
		m.position = Vector3(rng.randf_range(-0.22, 0.22), h * 0.45, rng.randf_range(-0.22, 0.22))
		m.rotation_degrees = Vector3(rng.randf_range(-18, 18), rng.randf_range(0, 180), rng.randf_range(-18, 18))
		g.add_child(m)

	# Ground glow decal / additive disc
	var disc := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.1, 2.1)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dmat.albedo_texture = _halo_tex
	dmat.albedo_color = Color(0.32, 0.85, 0.92, 0.22) if is_cyan else Color(1.0, 0.65, 0.25, 0.22)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	disc.mesh = q
	disc.material_override = dmat
	disc.rotation_degrees.x = -90.0
	disc.position.y = 0.04
	g.add_child(disc)
	return g

func _make_toadstool(rng: RandomNumberGenerator) -> Node3D:
	var g := Node3D.new()
	var stem := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.11
	sc.bottom_radius = 0.16
	sc.height = 0.42
	sc.radial_segments = 7
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.92, 0.86, 0.74)
	smat.roughness = 0.8
	stem.mesh = sc
	stem.material_override = smat
	stem.position.y = 0.21
	g.add_child(stem)

	var cap := MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 0.34
	cs.height = 0.32
	cs.radial_segments = 10
	cs.rings = 5
	var cmat := StandardMaterial3D.new()
	var coral := rng.randf() < 0.5
	cmat.albedo_color = Color(0.95, 0.38, 0.42) if coral else Color(0.28, 0.82, 0.76)
	cmat.emission_enabled = true
	cmat.emission = cmat.albedo_color * 0.45
	cmat.roughness = 0.55
	cap.mesh = cs
	cap.material_override = cmat
	cap.position.y = 0.42
	g.add_child(cap)
	return g

func _make_rune_stone(rng: RandomNumberGenerator) -> Node3D:
	var g := Node3D.new()
	var rock := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var w := rng.randf_range(0.55, 0.85)
	var h := rng.randf_range(0.65, 1.35)
	bm.size = Vector3(w, h, rng.randf_range(0.32, 0.48))
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.24, 0.28, 0.38)
	rmat.roughness = 0.9
	rock.mesh = bm
	rock.material_override = rmat
	rock.position.y = h * 0.48
	rock.rotation_degrees = Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-8, 8))
	g.add_child(rock)

	var gem := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(w * 0.28, h * 0.38, 0.08)
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = Color(0.45, 0.96, 0.94)
	gem.mesh = gm
	gem.material_override = gmat
	gem.position = Vector3(0.0, h * 0.55, bm.size.z * 0.48)
	g.add_child(gem)
	return g
