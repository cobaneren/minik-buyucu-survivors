class_name ArenaBuilder
extends Node3D

const ARENA_RADIUS := 23.0

var _ground_mesh: MeshInstance3D
var _ground_mat: ShaderMaterial
var _shadow_tex: GradientTexture2D
var _mats: Dictionary = {}

func setup(shadow_texture: GradientTexture2D) -> void:
	_shadow_tex = shadow_texture
	_init_materials()
	_setup_environment()
	_setup_lights()
	_setup_ground()
	_build_courtyard_architecture()

func _init_materials() -> void:
	var make_clay := func(col: Color, rough: float = 0.78) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = 0.0
		return m

	_mats["sandstone"] = make_clay.call(Color(0.88, 0.81, 0.69), 0.80)
	_mats["sandstone_dark"] = make_clay.call(Color(0.74, 0.66, 0.54), 0.84)
	_mats["terracotta"] = make_clay.call(Color(0.80, 0.33, 0.22), 0.68)
	_mats["cypress"] = make_clay.call(Color(0.28, 0.44, 0.30), 0.82)
	_mats["cypress_light"] = make_clay.call(Color(0.38, 0.56, 0.36), 0.78)
	_mats["brass"] = make_clay.call(Color(0.86, 0.65, 0.24), 0.42)
	(_mats["brass"] as StandardMaterial3D).metallic = 0.45

	var sh := StandardMaterial3D.new()
	sh.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sh.albedo_texture = _shadow_tex
	sh.albedo_color = Color(0.14, 0.14, 0.20, 0.36)
	_mats["shadow"] = sh

func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.76, 0.70, 0.58)
	# Warm sunlit ceramic fill + cool slate-blue shadows (Tunic figure-ground rule, ZERO fake bloom!)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.55, 0.66)
	env.ambient_light_energy = 0.56
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = false
	env.fog_enabled = false
	we.environment = env
	add_child(we)

func _setup_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-56.0, -36.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 0.96
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 52.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)

	var sky_fill := DirectionalLight3D.new()
	sky_fill.name = "CoolShadowFill"
	sky_fill.rotation_degrees = Vector3(-38.0, 144.0, 0.0)
	sky_fill.light_color = Color(0.66, 0.75, 0.90)
	sky_fill.light_energy = 0.22
	sky_fill.shadow_enabled = false
	add_child(sky_fill)

func _setup_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(120.0, 120.0)
	var shader := load("res://shaders/courtyard_stone.gdshader") as Shader
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = shader
	_ground_mat.set_shader_parameter("arena_radius", ARENA_RADIUS)
	_ground_mesh = MeshInstance3D.new()
	_ground_mesh.name = "CourtyardFloor"
	_ground_mesh.mesh = plane
	_ground_mesh.material_override = _ground_mat
	_ground_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground_mesh)

func _build_courtyard_architecture() -> void:
	var ring_root := Node3D.new()
	ring_root.name = "CourtyardPerimeter"
	add_child(ring_root)

	var plinth_m := BoxMesh.new()
	plinth_m.size = Vector3(1.15, 0.65, 1.15)
	var col_m := CylinderMesh.new()
	col_m.top_radius = 0.36
	col_m.bottom_radius = 0.42
	col_m.height = 2.1
	col_m.radial_segments = 10
	var cap_m := BoxMesh.new()
	cap_m.size = Vector3(0.98, 0.28, 0.98)
	var pot_m := CylinderMesh.new()
	pot_m.top_radius = 0.52
	pot_m.bottom_radius = 0.36
	pot_m.height = 0.62
	pot_m.radial_segments = 10
	var cyp_m := CapsuleMesh.new()
	cyp_m.radius = 0.56
	cyp_m.height = 2.3
	cyp_m.radial_segments = 10
	cyp_m.rings = 6
	var curb_m := BoxMesh.new()
	curb_m.size = Vector3(3.4, 0.36, 0.55)
	var shadow_q := QuadMesh.new()
	shadow_q.size = Vector2(2.2, 2.2)

	# 20 perimeter stations around the circular courtyard (4 cardinal gates open for monster waves)
	var count := 20
	for i in range(count):
		var ang := TAU * float(i) / float(count)
		var pos := Vector3(cos(ang) * (ARENA_RADIUS + 0.55), 0.0, sin(ang) * (ARENA_RADIUS + 0.55))

		# Leave 4 cardinal entrance gates framed by twin pillars
		var is_gate := (i % 5 == 0)
		if is_gate:
			continue

		var st := Node3D.new()
		st.position = pos
		st.rotation.y = -ang + PI * 0.5
		ring_root.add_child(st)

		var sh := MeshInstance3D.new()
		sh.mesh = shadow_q
		sh.material_override = _mats["shadow"]
		sh.rotation_degrees.x = -90.0
		sh.position.y = 0.02
		st.add_child(sh)

		var curb := MeshInstance3D.new()
		curb.mesh = curb_m
		curb.material_override = _mats["sandstone_dark"]
		curb.position = Vector3(0.0, 0.18, 0.0)
		st.add_child(curb)

		if i % 2 == 1:
			# Sculpted Sandstone Column with Brass Finial
			var pl := MeshInstance3D.new()
			pl.mesh = plinth_m
			pl.material_override = _mats["sandstone_dark"]
			pl.position.y = 0.32
			st.add_child(pl)

			var col := MeshInstance3D.new()
			col.mesh = col_m
			col.material_override = _mats["sandstone"]
			col.position.y = 1.65
			st.add_child(col)

			var cap := MeshInstance3D.new()
			cap.mesh = cap_m
			cap.material_override = _mats["terracotta"]
			cap.position.y = 2.82
			st.add_child(cap)
		else:
			# Terracotta Planter with Rounded Mediterranean Cypress
			var pot := MeshInstance3D.new()
			pot.mesh = pot_m
			pot.material_override = _mats["terracotta"]
			pot.position.y = 0.45
			st.add_child(pot)

			var cyp := MeshInstance3D.new()
			cyp.mesh = cyp_m
			cyp.material_override = _mats["cypress"] if (i % 4 == 0) else _mats["cypress_light"]
			cyp.position.y = 1.72
			st.add_child(cyp)

	# Center brass sundial medallion inlay (flat on floor so movement is unobstructed)
	var center_ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.05
	tm.rings = 20
	tm.ring_segments = 6
	center_ring.mesh = tm
	center_ring.material_override = _mats["brass"]
	center_ring.position.y = 0.02
	center_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(center_ring)

func update_around(_player_pos: Vector3) -> void:
	pass
