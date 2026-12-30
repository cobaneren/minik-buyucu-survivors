class_name PlayerWizard
extends Node3D

signal hp_changed(hp: float, max_hp: float)
signal xp_changed(xp: float, xp_needed: float, level: int)
signal level_up_ready(new_level: int)
signal player_died()

var level: int = 1
var xp: float = 0.0
var xp_needed: float = 10.0
var max_hp: float = 120.0
var hp: float = 120.0
var invuln_timer: float = 0.0
var shield_active: bool = false
var alive: bool = true
var kills: int = 0
var move_dir: Vector3 = Vector3.ZERO
var facing_angle: float = 0.0

var base_speed: float = 6.2
var base_magnet: float = 3.4

var spells: Dictionary = {}
var evolved: Dictionary = {}
var tomes: Dictionary = {}
var spell_damage: Dictionary = {}

var _visual_root: Node3D
var _hat_pivot: Node3D
var _cape_pivot: Node3D
var _boot_l: MeshInstance3D
var _boot_r: MeshInstance3D
var _staff_pivot: Node3D
var _crystal_mesh: MeshInstance3D
var _crystal_ring: MeshInstance3D
var _shield_mesh: MeshInstance3D
var _eye_l: MeshInstance3D
var _eye_r: MeshInstance3D
var _scarf_trail: Trail3D
var _ground_circle: MeshInstance3D
var _hp_bar_fill: MeshInstance3D
var _hp_bar_root: Node3D
var _cast_bounce: float = 0.0
var _walk_phase: float = 0.0
var _blink_timer: float = 2.8
var _hit_flash_timer: float = 0.0
var _halo_tex: GradientTexture2D
var _robe_mat: StandardMaterial3D
var _hat_mat: StandardMaterial3D

func setup(halo_tex: GradientTexture2D) -> void:
	_halo_tex = halo_tex
	_build_wizard_rig()
	reset_run()

func _build_wizard_rig() -> void:
	# Ground arcane circle beneath Leo's feet
	var c_quad := QuadMesh.new()
	c_quad.size = Vector2(2.85, 2.85)
	var c_mat := ShaderMaterial.new()
	c_mat.shader = load("res://shaders/magic_circle.gdshader") as Shader
	c_mat.set_shader_parameter("ring_color", Color(0.39, 0.94, 0.96, 0.80))
	c_mat.set_shader_parameter("accent_color", Color(1.0, 0.85, 0.36, 0.92))
	c_mat.set_shader_parameter("energy", 1.55)
	_ground_circle = MeshInstance3D.new()
	_ground_circle.mesh = c_quad
	_ground_circle.material_override = c_mat
	_ground_circle.rotation_degrees.x = -90.0
	_ground_circle.position.y = 0.035
	add_child(_ground_circle)

	# Compact world-space HP bar above Leo's hat
	_hp_bar_root = Node3D.new()
	_hp_bar_root.position = Vector3(0.0, 2.75, 0.0)
	var bg := MeshInstance3D.new()
	var bgm := QuadMesh.new()
	bgm.size = Vector2(1.52, 0.17)
	var bgmat := StandardMaterial3D.new()
	bgmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bgmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bgmat.no_depth_test = true
	bgmat.albedo_color = Color(0.06, 0.08, 0.16, 0.90)
	bg.mesh = bgm
	bg.material_override = bgmat
	_hp_bar_root.add_child(bg)

	_hp_bar_fill = MeshInstance3D.new()
	var fm := QuadMesh.new()
	fm.size = Vector2(1.42, 0.11)
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fmat.no_depth_test = true
	fmat.albedo_color = Color(0.32, 0.96, 0.56)
	_hp_bar_fill.mesh = fm
	_hp_bar_fill.material_override = fmat
	_hp_bar_fill.position = Vector3(0.0, 0.0, 0.01)
	_hp_bar_root.add_child(_hp_bar_fill)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	_visual_root = Node3D.new()
	_visual_root.name = "WizardVisual"
	add_child(_visual_root)

	# Rich stylized materials
	_robe_mat = StandardMaterial3D.new()
	_robe_mat.albedo_color = Color(0.18, 0.38, 0.88)
	_robe_mat.roughness = 0.45

	_hat_mat = StandardMaterial3D.new()
	_hat_mat.albedo_color = Color(0.14, 0.27, 0.74)
	_hat_mat.roughness = 0.44

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(1.0, 0.84, 0.32)
	gold_mat.metallic = 0.65
	gold_mat.roughness = 0.26
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(1.0, 0.76, 0.22) * 0.55

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(1.0, 0.86, 0.73)
	skin_mat.roughness = 0.62

	var blush_mat := StandardMaterial3D.new()
	blush_mat.albedo_color = Color(1.0, 0.52, 0.64)
	blush_mat.roughness = 0.75

	var hair_mat := StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.46, 0.28, 0.16)
	hair_mat.roughness = 0.68

	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(0.08, 0.10, 0.22)

	var glint_mat := StandardMaterial3D.new()
	glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint_mat.albedo_color = Color(1.0, 1.0, 1.0)

	var boot_mat := StandardMaterial3D.new()
	boot_mat.albedo_color = Color(0.46, 0.26, 0.15)
	boot_mat.roughness = 0.58

	var scarf_mat := StandardMaterial3D.new()
	scarf_mat.albedo_color = Color(0.96, 0.28, 0.34)
	scarf_mat.roughness = 0.55
	scarf_mat.emission_enabled = true
	scarf_mat.emission = Color(0.96, 0.28, 0.34) * 0.18

	var cyan_gem_mat := StandardMaterial3D.new()
	cyan_gem_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyan_gem_mat.albedo_color = Color(0.48, 0.99, 1.0)

	# Boots with little golden buckles
	var bm := CapsuleMesh.new()
	bm.radius = 0.135
	bm.height = 0.34
	_boot_l = MeshInstance3D.new()
	_boot_l.mesh = bm
	_boot_l.material_override = boot_mat
	_boot_l.position = Vector3(-0.19, 0.14, 0.05)
	_boot_l.rotation_degrees.x = 75.0
	_visual_root.add_child(_boot_l)

	_boot_r = MeshInstance3D.new()
	_boot_r.mesh = bm
	_boot_r.material_override = boot_mat
	_boot_r.position = Vector3(0.19, 0.14, 0.05)
	_boot_r.rotation_degrees.x = 75.0
	_visual_root.add_child(_boot_r)

	# Flared wizard robe + golden hem + waist belt + buckle
	var robe := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.25
	rm.bottom_radius = 0.50
	rm.height = 0.80
	rm.radial_segments = 16
	robe.mesh = rm
	robe.material_override = _robe_mat
	robe.position.y = 0.56
	_visual_root.add_child(robe)

	var hem := MeshInstance3D.new()
	var hm := TorusMesh.new()
	hm.inner_radius = 0.43
	hm.outer_radius = 0.52
	hem.mesh = hm
	hem.material_override = gold_mat
	hem.position.y = 0.22
	_visual_root.add_child(hem)

	var belt := MeshInstance3D.new()
	var bltm := TorusMesh.new()
	bltm.inner_radius = 0.29
	bltm.outer_radius = 0.36
	belt.mesh = bltm
	belt.material_override = boot_mat
	belt.position.y = 0.62
	_visual_root.add_child(belt)

	var buckle := MeshInstance3D.new()
	var bkm := BoxMesh.new()
	bkm.size = Vector3(0.16, 0.13, 0.08)
	buckle.mesh = bkm
	buckle.material_override = gold_mat
	buckle.position = Vector3(0.0, 0.62, -0.34)
	_visual_root.add_child(buckle)

	# Little cozy starry shoulder cape
	_cape_pivot = Node3D.new()
	_cape_pivot.position = Vector3(0.0, 0.90, 0.18)
	_visual_root.add_child(_cape_pivot)
	var cape := MeshInstance3D.new()
	var cpm := BoxMesh.new()
	cpm.size = Vector3(0.56, 0.62, 0.08)
	cape.mesh = cpm
	cape.material_override = _hat_mat
	cape.position = Vector3(0.0, -0.26, 0.12)
	cape.rotation_degrees.x = 18.0
	_cape_pivot.add_child(cape)

	# Cute little gloved mittens (left wave + right holding staff)
	var hand_m := SphereMesh.new()
	hand_m.radius = 0.105
	hand_m.height = 0.21
	var hl := MeshInstance3D.new()
	hl.mesh = hand_m
	hl.material_override = skin_mat
	hl.position = Vector3(-0.38, 0.72, -0.14)
	_visual_root.add_child(hl)
	var hr := MeshInstance3D.new()
	hr.mesh = hand_m
	hr.material_override = skin_mat
	hr.position = Vector3(0.46, 0.76, -0.16)
	_visual_root.add_child(hr)

	# Cozy Scarf + SINGLE hero Godot 4.8 Trail3D flowing ribbon!
	var scarf := MeshInstance3D.new()
	var scm := TorusMesh.new()
	scm.inner_radius = 0.21
	scm.outer_radius = 0.34
	scarf.mesh = scm
	scarf.material_override = scarf_mat
	scarf.position.y = 0.94
	_visual_root.add_child(scarf)

	_scarf_trail = Trail3D.new()
	_scarf_trail.limit_mode = Trail3D.LIMIT_MODE_LIFETIME
	_scarf_trail.lifetime = 0.38
	_scarf_trail.width = 0.28
	var w_curve := Curve.new()
	w_curve.add_point(Vector2(0.0, 1.0))
	w_curve.add_point(Vector2(1.0, 0.16))
	_scarf_trail.width_curve = w_curve
	var g_col := Gradient.new()
	g_col.set_color(0, Color(0.98, 0.32, 0.36, 0.96))
	g_col.add_point(0.5, Color(1.0, 0.76, 0.28, 0.80))
	g_col.set_color(g_col.get_point_count() - 1, Color(1.0, 0.45, 0.38, 0.0))
	_scarf_trail.color_gradient = g_col
	_scarf_trail.mesh_alignment = LineBase3D.MESH_ALIGNMENT_BILLBOARD
	_scarf_trail.material_mode = LineBase3D.MATERIAL_MODE_MIX
	_scarf_trail.min_section_length = 0.08
	_scarf_trail.position = Vector3(0.0, 0.94, 0.25)
	_visual_root.add_child(_scarf_trail)

	# Cute chibi head + tiny hair tufts peeking under the hat
	var head := MeshInstance3D.new()
	var hdm := SphereMesh.new()
	hdm.radius = 0.37
	hdm.height = 0.70
	hdm.radial_segments = 16
	hdm.rings = 10
	head.mesh = hdm
	head.material_override = skin_mat
	head.position.y = 1.25
	_visual_root.add_child(head)

	var tuft_m := SphereMesh.new()
	tuft_m.radius = 0.14
	tuft_m.height = 0.22
	for side in [-1.0, 1.0]:
		var tuft := MeshInstance3D.new()
		tuft.mesh = tuft_m
		tuft.material_override = hair_mat
		tuft.position = Vector3(side * 0.30, 1.38, -0.10)
		_visual_root.add_child(tuft)

	# Big expressive anime/chibi eyes with dual sparkle glints
	var em := SphereMesh.new()
	em.radius = 0.078
	em.height = 0.156
	var glm1 := SphereMesh.new()
	glm1.radius = 0.030
	glm1.height = 0.060
	var glm2 := SphereMesh.new()
	glm2.radius = 0.015
	glm2.height = 0.030

	_eye_l = MeshInstance3D.new()
	_eye_l.mesh = em
	_eye_l.material_override = eye_mat
	_eye_l.position = Vector3(-0.135, 1.26, -0.33)
	var g1l := MeshInstance3D.new()
	g1l.mesh = glm1
	g1l.material_override = glint_mat
	g1l.position = Vector3(-0.022, 0.028, -0.060)
	var g2l := MeshInstance3D.new()
	g2l.mesh = glm2
	g2l.material_override = glint_mat
	g2l.position = Vector3(0.022, -0.022, -0.062)
	_eye_l.add_child(g1l)
	_eye_l.add_child(g2l)
	_visual_root.add_child(_eye_l)

	_eye_r = MeshInstance3D.new()
	_eye_r.mesh = em
	_eye_r.material_override = eye_mat
	_eye_r.position = Vector3(0.135, 1.26, -0.33)
	var g1r := MeshInstance3D.new()
	g1r.mesh = glm1
	g1r.material_override = glint_mat
	g1r.position = Vector3(-0.022, 0.028, -0.060)
	var g2r := MeshInstance3D.new()
	g2r.mesh = glm2
	g2r.material_override = glint_mat
	g2r.position = Vector3(0.022, -0.022, -0.062)
	_eye_r.add_child(g1r)
	_eye_r.add_child(g2r)
	_visual_root.add_child(_eye_r)

	# Rosy cheeks
	var chm := SphereMesh.new()
	chm.radius = 0.072
	chm.height = 0.074
	for side in [-1.0, 1.0]:
		var cheek := MeshInstance3D.new()
		cheek.mesh = chm
		cheek.material_override = blush_mat
		cheek.position = Vector3(side * 0.23, 1.15, -0.28)
		_visual_root.add_child(cheek)

	# Oversized Pointy Wizard Hat with crooked tip, golden ribbon, star buckle & glowing pompom
	_hat_pivot = Node3D.new()
	_hat_pivot.position = Vector3(0.0, 1.48, 0.0)
	_visual_root.add_child(_hat_pivot)

	var brim := MeshInstance3D.new()
	var brm := CylinderMesh.new()
	brm.top_radius = 0.78
	brm.bottom_radius = 0.84
	brm.height = 0.095
	brm.radial_segments = 20
	brim.mesh = brm
	brim.material_override = _hat_mat
	_hat_pivot.add_child(brim)

	var brim_trim := MeshInstance3D.new()
	var btm := TorusMesh.new()
	btm.inner_radius = 0.78
	btm.outer_radius = 0.84
	btm.rings = 20
	brim_trim.mesh = btm
	brim_trim.material_override = gold_mat
	brim_trim.position.y = 0.01
	_hat_pivot.add_child(brim_trim)

	var band := MeshInstance3D.new()
	var bnd := CylinderMesh.new()
	bnd.top_radius = 0.43
	bnd.bottom_radius = 0.47
	bnd.height = 0.15
	bnd.radial_segments = 16
	band.mesh = bnd
	band.material_override = gold_mat
	band.position.y = 0.09
	_hat_pivot.add_child(band)

	var star := MeshInstance3D.new()
	var stm := BoxMesh.new()
	stm.size = Vector3(0.20, 0.20, 0.10)
	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.albedo_color = Color(1.0, 0.95, 0.48)
	star.mesh = stm
	star.material_override = star_mat
	star.position = Vector3(0.0, 0.12, -0.46)
	star.rotation_degrees.z = 45.0
	_hat_pivot.add_child(star)

	var cone1 := MeshInstance3D.new()
	var c1m := CylinderMesh.new()
	c1m.top_radius = 0.23
	c1m.bottom_radius = 0.44
	c1m.height = 0.58
	c1m.radial_segments = 16
	cone1.mesh = c1m
	cone1.material_override = _hat_mat
	cone1.position = Vector3(0.0, 0.40, 0.03)
	cone1.rotation_degrees.x = 12.0
	_hat_pivot.add_child(cone1)

	var cone2 := MeshInstance3D.new()
	var c2m := CylinderMesh.new()
	c2m.top_radius = 0.02
	c2m.bottom_radius = 0.23
	c2m.height = 0.56
	c2m.radial_segments = 12
	cone2.mesh = c2m
	cone2.material_override = _hat_mat
	cone2.position = Vector3(0.0, 0.80, 0.25)
	cone2.rotation_degrees.x = 42.0
	_hat_pivot.add_child(cone2)

	var tip_orb := MeshInstance3D.new()
	var tom := SphereMesh.new()
	tom.radius = 0.10
	tom.height = 0.20
	tip_orb.mesh = tom
	tip_orb.material_override = cyan_gem_mat
	tip_orb.position = Vector3(0.0, 0.98, 0.46)
	_hat_pivot.add_child(tip_orb)

	# Golden Crescent Shepherd-Crook Magic Staff
	_staff_pivot = Node3D.new()
	_staff_pivot.position = Vector3(0.58, 0.74, -0.18)
	_visual_root.add_child(_staff_pivot)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.52, 0.32, 0.18)
	wood_mat.roughness = 0.72
	var stick := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.058
	sm.bottom_radius = 0.046
	sm.height = 1.56
	sm.radial_segments = 8
	stick.mesh = sm
	stick.material_override = wood_mat
	stick.rotation_degrees.x = -12.0
	_staff_pivot.add_child(stick)

	var cradle := MeshInstance3D.new()
	var crdm := TorusMesh.new()
	crdm.inner_radius = 0.22
	crdm.outer_radius = 0.28
	crdm.rings = 14
	cradle.mesh = crdm
	cradle.material_override = gold_mat
	cradle.position = Vector3(0.0, 0.92, -0.19)
	cradle.rotation_degrees.x = 90.0
	_staff_pivot.add_child(cradle)

	# Spinning floating Mana Crystal + golden orbital halo ring
	_crystal_mesh = MeshInstance3D.new()
	var crm := CylinderMesh.new()
	crm.top_radius = 0.0
	crm.bottom_radius = 0.18
	crm.height = 0.34
	crm.radial_segments = 4
	_crystal_mesh.mesh = crm
	_crystal_mesh.material_override = cyan_gem_mat
	_crystal_mesh.position = Vector3(0.0, 0.92, -0.19)
	var cbot := MeshInstance3D.new()
	cbot.mesh = crm
	cbot.material_override = cyan_gem_mat
	cbot.rotation_degrees.x = 180.0
	cbot.position.y = -0.15
	_crystal_mesh.add_child(cbot)
	_staff_pivot.add_child(_crystal_mesh)

	_crystal_ring = MeshInstance3D.new()
	var ringm := TorusMesh.new()
	ringm.inner_radius = 0.30
	ringm.outer_radius = 0.34
	ringm.rings = 16
	_crystal_ring.mesh = ringm
	_crystal_ring.material_override = gold_mat
	_crystal_ring.position = Vector3(0.0, 0.92, -0.19)
	_crystal_ring.rotation_degrees = Vector3(35.0, 0.0, 25.0)
	_staff_pivot.add_child(_crystal_ring)

	var staff_halo := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(1.85, 1.85)
	var shmat := StandardMaterial3D.new()
	shmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	shmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shmat.albedo_texture = _halo_tex
	shmat.albedo_color = Color(0.42, 0.96, 1.0, 0.82)
	staff_halo.mesh = hq
	staff_halo.material_override = shmat
	staff_halo.position = Vector3(0.0, 0.92, -0.19)
	_staff_pivot.add_child(staff_halo)

	var staff_light := OmniLight3D.new()
	staff_light.light_color = Color(0.55, 0.94, 1.0)
	staff_light.light_energy = 2.4
	staff_light.omni_range = 10.5
	staff_light.shadow_enabled = false
	staff_light.position = Vector3(0.0, 1.05, -0.22)
	_staff_pivot.add_child(staff_light)

	# Shimmering bubble shield (activated by Yıldız Kalkanı)
	_shield_mesh = MeshInstance3D.new()
	var shm := SphereMesh.new()
	shm.radius = 1.32
	shm.height = 2.64
	shm.radial_segments = 16
	shm.rings = 10
	var shd_mat := ShaderMaterial.new()
	shd_mat.shader = load("res://shaders/fresnel_glow.gdshader") as Shader
	shd_mat.set_shader_parameter("base_color", Color(1.0, 0.86, 0.35, 0.08))
	shd_mat.set_shader_parameter("rim_color", Color(1.0, 0.92, 0.45, 0.88))
	shd_mat.set_shader_parameter("rim_power", 3.2)
	shd_mat.set_shader_parameter("rim_strength", 2.2)
	_shield_mesh.mesh = shm
	_shield_mesh.material_override = shd_mat
	_shield_mesh.position.y = 1.02
	_shield_mesh.visible = false
	add_child(_shield_mesh)

func reset_run() -> void:
	position = Vector3.ZERO
	level = 1
	xp = 0.0
	xp_needed = 8.0
	max_hp = 120.0
	hp = max_hp
	invuln_timer = 0.0
	shield_active = false
	alive = true
	kills = 0
	move_dir = Vector3.ZERO
	facing_angle = 0.0
	spells = {"star_bolt": 1}
	evolved = {}
	tomes = {}
	spell_damage = {"star_bolt": 0.0}
	if _scarf_trail:
		_scarf_trail.emitting = false
		_scarf_trail.clear()
		_scarf_trail.emitting = true
	if _shield_mesh:
		_shield_mesh.visible = false
	if _hp_bar_root:
		_hp_bar_root.visible = true
	_update_hp_bar()
	hp_changed.emit(hp, max_hp)
	xp_changed.emit(xp, xp_needed, level)

func get_move_speed() -> float:
	return base_speed * (1.0 + 0.12 * float(tomes.get("boots", 0)))

func get_cooldown_mult() -> float:
	return maxf(0.42, pow(0.90, float(tomes.get("wizard_hat", 0))))

func get_area_mult() -> float:
	return 1.0 + 0.18 * float(tomes.get("tome_area", 0))

func get_bonus_projectiles() -> int:
	return int(tomes.get("multicast", 0))

func get_magnet_radius() -> float:
	return base_magnet * (1.0 + 0.35 * float(tomes.get("magnet", 0)))

func get_xp_mult() -> float:
	return 1.0 + 0.15 * float(tomes.get("magnet", 0))

func add_spell_damage(spell_id: String, amt: float) -> void:
	spell_damage[spell_id] = float(spell_damage.get(spell_id, 0.0)) + amt

func trigger_cast_animation() -> void:
	_cast_bounce = 1.0

func set_shield_visual(active: bool) -> void:
	shield_active = active
	if _shield_mesh:
		_shield_mesh.visible = active

func apply_upgrade(kind: String, id: String) -> void:
	if kind == "spell":
		var cur := int(spells.get(id, 0))
		spells[id] = mini(cur + 1, 5)
		if not spell_damage.has(id):
			spell_damage[id] = 0.0
	elif kind == "evolve":
		spells[id] = 5
		evolved[id] = true
		if not spell_damage.has(id):
			spell_damage[id] = 0.0
	elif kind == "tome":
		var cur := int(tomes.get(id, 0))
		tomes[id] = mini(cur + 1, 5)
		if id == "crystal_heart":
			max_hp += 25.0
			hp = minf(hp + 30.0, max_hp)
			_update_hp_bar()
			hp_changed.emit(hp, max_hp)

func get_evolvable_spells() -> Array[String]:
	var out: Array[String] = []
	for sid in GameData.SPELL_ORDER:
		if int(spells.get(sid, 0)) >= 5 and not bool(evolved.get(sid, false)):
			var req_tome: String = GameData.SPELL_DEFS[sid]["evo_tome"]
			if int(tomes.get(req_tome, 0)) >= 1:
				out.append(sid)
	return out

func gain_xp(amount: float) -> void:
	if not alive:
		return
	xp += amount * get_xp_mult()
	while xp >= xp_needed:
		xp -= xp_needed
		level += 1
		xp_needed = roundf(8.0 + float(level - 1) * 5.2 + pow(float(level - 1), 1.35) * 1.4)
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
		if _shield_mesh:
			_shield_mesh.visible = false
		invuln_timer = 0.65
		SoundManager.play_shield_block()
		return true
	hp = maxf(0.0, hp - amount)
	invuln_timer = 0.55
	_hit_flash_timer = 0.14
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
	_hp_bar_fill.position.x = -(1.0 - ratio) * 0.71
	var mat: StandardMaterial3D = _hp_bar_fill.material_override
	if ratio > 0.55:
		mat.albedo_color = Color(0.32, 0.96, 0.56)
	elif ratio > 0.28:
		mat.albedo_color = Color(1.0, 0.78, 0.24)
	else:
		mat.albedo_color = Color(1.0, 0.34, 0.38)

func update_wizard(delta: float, input_vec: Vector2, is_playing: bool) -> void:
	if invuln_timer > 0.0:
		invuln_timer -= delta
	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		_robe_mat.emission_enabled = true
		_robe_mat.emission = Color(1.0, 0.3, 0.3) * 1.4
	else:
		_robe_mat.emission_enabled = false

	var heart_lv := int(tomes.get("crystal_heart", 0))
	if is_playing and alive and heart_lv > 0 and hp < max_hp:
		hp = minf(hp + 0.6 * float(heart_lv) * delta, max_hp)
		_update_hp_bar()
		hp_changed.emit(hp, max_hp)

	var spd := get_move_speed()
	var moving := false
	if is_playing and alive and input_vec.length() > 0.05:
		moving = true
		var dir := Vector3(input_vec.x, 0.0, input_vec.y)
		var mag := minf(dir.length(), 1.0)
		dir = dir.normalized()
		move_dir = dir
		global_position += dir * spd * mag * delta
		var target_ang := atan2(-dir.x, -dir.z)
		facing_angle = lerp_angle(facing_angle, target_ang, clampf(delta * 13.0, 0.0, 1.0))
		_walk_phase += delta * (9.5 + mag * 5.0)
	else:
		move_dir = Vector3.ZERO
		_walk_phase += delta * 2.2

	if _visual_root:
		_visual_root.rotation.y = facing_angle
		if moving:
			var hop := absf(sin(_walk_phase)) * 0.22
			_visual_root.position.y = hop
			_visual_root.rotation.z = sin(_walk_phase) * 0.08
			_visual_root.rotation.x = 0.14
			_boot_l.rotation_degrees.x = 75.0 + sin(_walk_phase) * 34.0
			_boot_r.rotation_degrees.x = 75.0 - sin(_walk_phase) * 34.0
		else:
			_visual_root.position.y = sin(_walk_phase) * 0.05
			_visual_root.rotation.z = lerpf(_visual_root.rotation.z, 0.0, delta * 8.0)
			_visual_root.rotation.x = lerpf(_visual_root.rotation.x, 0.0, delta * 8.0)
			_boot_l.rotation_degrees.x = 75.0
			_boot_r.rotation_degrees.x = 75.0

	if _cape_pivot:
		_cape_pivot.rotation.x = lerpf(_cape_pivot.rotation.x, 0.42 if moving else 0.08, delta * 8.0)

	if _hat_pivot:
		_hat_pivot.rotation.x = lerpf(_hat_pivot.rotation.x, 0.16 if moving else 0.03, delta * 7.0)
		_hat_pivot.rotation.z = sin(_walk_phase * 0.5) * (0.06 if moving else 0.02)

	if _crystal_mesh:
		_crystal_mesh.rotate_y(delta * (3.6 + _cast_bounce * 9.0))
		_crystal_mesh.position.y = 0.92 + sin(_walk_phase * 1.4) * 0.06
	if _crystal_ring:
		_crystal_ring.rotate_z(delta * 2.8)
		_crystal_ring.rotate_y(delta * 1.9)
	if _staff_pivot:
		if _cast_bounce > 0.0:
			_cast_bounce = maxf(0.0, _cast_bounce - delta * 4.5)
		_staff_pivot.rotation.x = -0.35 * _cast_bounce

	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.6, 5.2)
	var blink_scale := 0.15 if _blink_timer < 0.12 else 1.0
	if _eye_l and _eye_r:
		_eye_l.scale.y = blink_scale
		_eye_r.scale.y = blink_scale

	if _ground_circle:
		_ground_circle.rotate_y(delta * 0.55)

	if _shield_mesh and _shield_mesh.visible:
		_shield_mesh.rotate_y(delta * 1.2)
