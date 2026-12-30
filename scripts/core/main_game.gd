extends Node3D

enum GameState { TITLE, PLAYING, LEVEL_UP, CHEST, PAUSED, GAME_OVER }

var state: GameState = GameState.TITLE
var elapsed_sec: float = 0.0
var rerolls_left: int = 1

var arena: ArenaBuilder
var vfx: VFXManager
var player: PlayerWizard
var monsters: MonsterManager
var spells: SpellSystem
var hud: GameHUD
var camera: Camera3D

var _halo_tex: GradientTexture2D
var _cam_offset := Vector3(0.0, 17.5, 13.5)
var _shake_trauma: float = 0.0
var _title_orbit: float = 0.0
var _title_spark_cd: float = 0.8
var _current_choices: Array = []

func _ready() -> void:
	_halo_tex = _create_soft_halo_texture()
	_setup_world()
	_setup_camera()
	_setup_hud()
	_connect_signals()
	get_viewport().size_changed.connect(_apply_orientation_camera)
	_apply_orientation_camera()
	state = GameState.TITLE
	hud.show_title()

func _apply_orientation_camera() -> void:
	var sz := get_viewport().get_visible_rect().size
	var is_land := sz.x > sz.y
	if is_land:
		_cam_offset = Vector3(0.0, 14.5, 11.2)
		if camera:
			camera.fov = 48.0
	else:
		_cam_offset = Vector3(0.0, 17.5, 13.5)
		if camera:
			camera.fov = 42.0

func _create_soft_halo_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	grad.add_point(0.32, Color(1.0, 1.0, 1.0, 0.55))
	grad.set_color(grad.get_point_count() - 1, Color(1.0, 1.0, 1.0, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	return tex

func _setup_world() -> void:
	arena = ArenaBuilder.new()
	arena.name = "ArenaBuilder"
	add_child(arena)
	arena.setup(_halo_tex)

	vfx = VFXManager.new()
	vfx.name = "VFXManager"
	add_child(vfx)
	vfx.setup(_halo_tex)

	player = PlayerWizard.new()
	player.name = "PlayerWizard"
	add_child(player)
	player.setup(_halo_tex)

	monsters = MonsterManager.new()
	monsters.name = "MonsterManager"
	add_child(monsters)
	monsters.setup(vfx, _halo_tex)

	spells = SpellSystem.new()
	spells.name = "SpellSystem"
	add_child(spells)
	spells.setup(player, monsters, vfx, _halo_tex, Callable(self, "add_shake"))

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "MainCamera"
	camera.fov = 42.0
	camera.near = 0.5
	camera.far = 140.0
	camera.current = true
	add_child(camera)
	camera.global_position = Vector3(0.0, 5.8, 7.6)
	camera.look_at(Vector3(0.0, 1.05, 0.0), Vector3.UP)

func _setup_hud() -> void:
	hud = GameHUD.new()
	hud.name = "GameHUD"
	add_child(hud)

func _connect_signals() -> void:
	hud.start_requested.connect(start_run)
	hud.restart_requested.connect(start_run)
	hud.upgrade_chosen.connect(_on_upgrade_chosen)
	hud.reroll_requested.connect(_on_reroll_requested)
	hud.chest_closed.connect(_on_chest_closed)
	hud.pause_toggled.connect(_on_pause_toggled)
	hud.mute_toggled.connect(_on_mute_toggled)

	player.level_up_ready.connect(_on_level_up_ready)
	player.player_died.connect(_on_player_died)
	monsters.boss_spawned.connect(_on_boss_spawned)
	monsters.boss_hp_changed.connect(_on_boss_hp_changed)
	monsters.boss_defeated.connect(_on_boss_defeated)

func add_shake(amount: float) -> void:
	_shake_trauma = minf(1.0, _shake_trauma + amount)

func start_run() -> void:
	get_tree().paused = false
	elapsed_sec = 0.0
	rerolls_left = 1
	_shake_trauma = 0.0
	vfx.reset_all()
	monsters.reset_all()
	player.reset_run()
	spells.reset_all()
	arena.update_around(Vector3.ZERO)
	# Spawn a lively opening ring of cute slimes/shrooms so action pops immediately!
	for i in range(6):
		var ang := TAU * float(i) / 6.0
		monsters.spawn_monster("slime" if i % 2 == 0 else "shroom", Vector3(cos(ang) * 9.8, 0.0, sin(ang) * 9.8), 0.0)
	state = GameState.PLAYING
	hud.show_playing()
	hud.update_slots(player.spells, player.evolved, player.tomes)
	hud.update_stats(elapsed_sec, 0, player.hp, player.max_hp, player.xp, player.xp_needed, player.level)
	SoundManager.start_music()

func _physics_process(delta: float) -> void:
	if state == GameState.TITLE:
		_title_orbit += delta * 0.42
		player.update_wizard(delta, Vector2.ZERO, false)
		var cam_pos := Vector3(sin(_title_orbit) * 6.8, 4.9, cos(_title_orbit) * 7.2)
		camera.global_position = camera.global_position.lerp(cam_pos, clampf(delta * 4.0, 0.0, 1.0))
		camera.look_at(Vector3(0.0, 1.15, 0.0), Vector3.UP)
		_title_spark_cd -= delta
		if _title_spark_cd <= 0.0:
			_title_spark_cd = 0.65
			vfx.spawn_sparks(Vector3(0.55, 1.55, -0.2), Color(0.45, 0.96, 1.0), 4, 2.5, 0.65)
		vfx.update_all(delta, Vector3.ZERO, 0.0, Callable(), Callable(), Callable(), Callable())
		return

	if state != GameState.PLAYING:
		return

	elapsed_sec += delta
	var move_in := hud.joystick.get_combined_input()
	player.update_wizard(delta, move_in, true)
	arena.update_around(player.global_position)

	monsters.update_director(delta, elapsed_sec, player.global_position)
	monsters.update_monsters(
		delta,
		player.global_position,
		0.52,
		Callable(self, "_on_player_hit"),
		Callable(self, "_on_boss_slam")
	)
	spells.update_spells(delta)
	vfx.update_all(
		delta,
		player.global_position,
		player.get_magnet_radius(),
		Callable(self, "_on_xp_collected"),
		Callable(self, "_on_heal_collected"),
		Callable(self, "_on_magnet_collected"),
		Callable(self, "_on_chest_collected")
	)

	# Smooth isometric-3D camera follow + trauma shake
	var target_cam := player.global_position + _cam_offset
	camera.global_position = camera.global_position.lerp(target_cam, 1.0 - exp(-8.5 * delta))
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.2)
		var mag := _shake_trauma * _shake_trauma * 0.72
		camera.global_position += Vector3(randf_range(-mag, mag), randf_range(-mag, mag) * 0.5, randf_range(-mag, mag))
	camera.look_at(player.global_position + Vector3(0.0, 0.65, 0.0), Vector3.UP)

	hud.update_stats(elapsed_sec, monsters._player_kills, player.hp, player.max_hp, player.xp, player.xp_needed, player.level)

func _on_player_hit(dmg: float, source_pos: Vector3) -> void:
	var blocked := player.take_damage(dmg)
	if blocked:
		vfx.spawn_popup_text(player.global_position, "KALKAN!", Color(1.0, 0.88, 0.35))
		vfx.spawn_ring(player.global_position + Vector3(0, 0.4, 0), 0.5, 4.2, Color(1.0, 0.88, 0.35), 0.35)
		add_shake(0.28)
		if bool(player.evolved.get("star_aura", false)):
			spells.trigger_solar_shield_burst()
	elif player.invuln_timer > 0.5:
		vfx.spawn_sparks(player.global_position + Vector3(0, 0.9, 0), Color(1.0, 0.32, 0.36), 8, 5.2, 0.85)
		add_shake(0.42)
		var away := player.global_position - source_pos
		away.y = 0.0
		if away.length_squared() > 0.01:
			vfx.spawn_ring(player.global_position + Vector3(0, 0.15, 0), 0.3, 2.0, Color(1.0, 0.32, 0.36), 0.25)

func _on_boss_slam(pos: Vector3, radius: float, dmg: float) -> void:
	vfx.spawn_explosion(pos + Vector3(0, 0.5, 0), radius, Color(1.0, 0.24, 0.38), 0.52, true)
	add_shake(0.65)
	SoundManager.play_fireball()
	if Vector2(player.global_position.x - pos.x, player.global_position.z - pos.z).length() <= radius:
		_on_player_hit(dmg, pos)

func _on_xp_collected(value: int) -> void:
	SoundManager.play_xp()
	player.gain_xp(float(value))

func _on_heal_collected(amount: float) -> void:
	player.heal(amount)
	vfx.spawn_popup_text(player.global_position, "+%d CAN" % int(amount), Color(0.42, 1.0, 0.62))
	SoundManager.play_shield_block()

func _on_magnet_collected() -> void:
	vfx.trigger_global_magnet()
	vfx.spawn_popup_text(player.global_position, "MIKNATIS!", Color(1.0, 0.88, 0.28))
	vfx.spawn_ring(player.global_position + Vector3(0, 0.15, 0), 0.5, 11.0, Color(1.0, 0.88, 0.28), 0.55)
	SoundManager.play_chest()

func _on_boss_spawned(boss_name: String, max_hp: float) -> void:
	hud.show_boss_bar(boss_name, max_hp)
	add_shake(0.45)

func _on_boss_hp_changed(hp: float, max_hp: float) -> void:
	hud.update_boss_bar(hp, max_hp)

func _on_boss_defeated(_pos: Vector3) -> void:
	hud.hide_boss_bar()
	add_shake(0.75)

func _on_level_up_ready(_new_level: int) -> void:
	if state != GameState.PLAYING:
		return
	state = GameState.LEVEL_UP
	get_tree().paused = true
	SoundManager.play_level_up()
	_current_choices = build_upgrade_choices(3)
	hud.show_level_up(_current_choices, rerolls_left)

func build_upgrade_choices(count: int) -> Array:
	var pool: Array = []
	var evos := player.get_evolvable_spells()
	for sid in evos:
		var def: Dictionary = GameData.SPELL_DEFS[sid]
		pool.append({
			"kind": "evolve",
			"id": sid,
			"title": def["evo_name"],
			"badge": "EVRİM!",
			"desc": def["evo_desc"],
			"icon": sid,
			"color": Color(1.0, 0.84, 0.25),
			"priority": 100
		})

	var spell_opts: Array = []
	for sid in GameData.SPELL_ORDER:
		var cur_lv := int(player.spells.get(sid, 0))
		if cur_lv < 5:
			var def: Dictionary = GameData.SPELL_DEFS[sid]
			var next_lv := cur_lv + 1
			var levels_arr: Array = def["levels"]
			var badge := "YENİ BÜYÜ" if cur_lv == 0 else ("SV. %d -> %d" % [cur_lv, next_lv])
			var desc: String = levels_arr[clampi(next_lv - 1, 0, levels_arr.size() - 1)]
			var prio := 2 if cur_lv > 0 else 1
			spell_opts.append({
				"kind": "spell",
				"id": sid,
				"title": def["name"],
				"badge": badge,
				"desc": desc,
				"icon": sid,
				"color": def["color"],
				"priority": prio
			})

	var tome_opts: Array = []
	for tid in GameData.TOME_ORDER:
		var cur_lv := int(player.tomes.get(tid, 0))
		if cur_lv < 5:
			var tdef: Dictionary = GameData.TOME_DEFS[tid]
			var badge := "YENİ TILSIM" if cur_lv == 0 else ("SV. %d -> %d" % [cur_lv, cur_lv + 1])
			tome_opts.append({
				"kind": "tome",
				"id": tid,
				"title": tdef["name"],
				"badge": badge,
				"desc": tdef["stat"],
				"icon": tid,
				"color": tdef["color"],
				"priority": 0
			})

	spell_opts.shuffle()
	tome_opts.shuffle()

	var chosen: Array = []
	for e in pool:
		if chosen.size() < count:
			chosen.append(e)

	# Mix spells & tomes so every level-up feels exciting!
	var combined: Array = []
	combined.append_array(spell_opts)
	combined.append_array(tome_opts)
	combined.shuffle()

	# Try to guarantee at least one spell choice if available
	if chosen.is_empty() and not spell_opts.is_empty():
		chosen.append(spell_opts[0])

	for item in combined:
		if chosen.size() >= count:
			break
		var dup := false
		for ex in chosen:
			if ex["kind"] == item["kind"] and ex["id"] == item["id"]:
				dup = true
				break
		if not dup:
			chosen.append(item)

	if chosen.is_empty():
		chosen.append({
			"kind": "heal",
			"id": "heal",
			"title": "Şifa İksiri",
			"badge": "ANLIK",
			"desc": "Canını 45 yeniler!",
			"icon": "heal",
			"color": Color(0.32, 0.96, 0.56),
			"priority": 0
		})
	return chosen

func _on_upgrade_chosen(kind: String, id: String) -> void:
	if kind == "heal":
		player.heal(45.0)
	else:
		player.apply_upgrade(kind, id)
		if kind == "evolve":
			var edef: Dictionary = GameData.SPELL_DEFS[id]
			vfx.spawn_explosion(player.global_position + Vector3(0, 1.0, 0), 5.8, Color(1.0, 0.85, 0.25), 0.55, true)
			vfx.spawn_popup_text(player.global_position, "EVRİM: " + String(edef["evo_name"]), Color(1.0, 0.88, 0.28))
			add_shake(0.55)
	hud.update_slots(player.spells, player.evolved, player.tomes)
	get_tree().paused = false
	state = GameState.PLAYING

func _on_reroll_requested() -> void:
	if rerolls_left <= 0:
		return
	rerolls_left -= 1
	_current_choices = build_upgrade_choices(3)
	hud.show_level_up(_current_choices, rerolls_left)

func _on_chest_collected() -> void:
	state = GameState.CHEST
	get_tree().paused = true
	SoundManager.play_chest()
	var rewards: Array[String] = []
	var opts := build_upgrade_choices(3)
	var grant_n := mini(2, opts.size())
	for i in range(grant_n):
		var c: Dictionary = opts[i]
		if c["kind"] == "heal":
			player.heal(50.0)
			rewards.append("+50 Can Yenilendi!")
		else:
			player.apply_upgrade(c["kind"], c["id"])
			var tag := "EVRİM: " if c["kind"] == "evolve" else "+1 "
			rewards.append("%s%s" % [tag, c["title"]])
	player.heal(35.0)
	rewards.append("+35 Şifa Işığı")
	hud.update_slots(player.spells, player.evolved, player.tomes)
	hud.show_chest(rewards)

func _on_chest_closed() -> void:
	get_tree().paused = false
	state = GameState.PLAYING

func _on_pause_toggled(paused: bool) -> void:
	if state == GameState.PLAYING and paused:
		state = GameState.PAUSED
		get_tree().paused = true
		hud.set_pause_visible(true)
	elif state == GameState.PAUSED and not paused:
		hud.set_pause_visible(false)
		get_tree().paused = false
		state = GameState.PLAYING

func _on_mute_toggled() -> void:
	SoundManager.toggle_mute()
	hud.update_mute_icons()

func _on_player_died() -> void:
	state = GameState.GAME_OVER
	get_tree().paused = true
	var is_rec := GameData.record_run(elapsed_sec, monsters._player_kills, player.level)
	hud.show_gameover(elapsed_sec, monsters._player_kills, player.level, is_rec, player.spell_damage)
