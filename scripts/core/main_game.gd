extends Node3D

enum GameState { TITLE, PLAYING, LEVEL_UP, CHEST, PAUSED, GAME_OVER }

var state: GameState = GameState.TITLE
var elapsed_sec: float = 0.0
var rerolls_left: int = 1
var total_seals: int = 0

var arena: ArenaBuilder
var vfx: VFXManager
var player: PlayerWizard
var monsters: MonsterManager
var spells: SpellSystem
var hud: GameHUD
var camera: Camera3D

var _shadow_tex: GradientTexture2D
var _cam_offset := Vector3(0.0, 18.2, 14.0)
var _shake_trauma: float = 0.0
var _hitstop_timer: float = 0.0
var _title_orbit: float = 0.35
var _current_choices: Array = []

func _ready() -> void:
	_shadow_tex = _create_contact_shadow_texture()
	_setup_world()
	_setup_camera()
	_setup_hud()
	_connect_signals()
	get_tree().root.size_changed.connect(_apply_orientation_camera)
	_apply_orientation_camera()
	state = GameState.TITLE
	hud.show_title()

func _apply_orientation_camera() -> void:
	var win_sz := Vector2(get_tree().root.size)
	var is_land := win_sz.x > win_sz.y
	if is_land:
		_cam_offset = Vector3(0.0, 15.4, 11.6)
		if camera:
			camera.fov = 46.0
	else:
		_cam_offset = Vector3(0.0, 18.2, 14.0)
		if camera:
			camera.fov = 42.0

func _create_contact_shadow_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	grad.add_point(0.55, Color(1.0, 1.0, 1.0, 0.58))
	grad.set_color(grad.get_point_count() - 1, Color(1.0, 1.0, 1.0, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 96
	tex.height = 96
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	return tex

func _setup_world() -> void:
	arena = ArenaBuilder.new()
	arena.name = "ArenaBuilder"
	add_child(arena)
	arena.setup(_shadow_tex)

	vfx = VFXManager.new()
	vfx.name = "VFXManager"
	add_child(vfx)
	vfx.setup(_shadow_tex)

	player = PlayerWizard.new()
	player.name = "PlayerWizard"
	add_child(player)
	player.setup(_shadow_tex)

	monsters = MonsterManager.new()
	monsters.name = "MonsterManager"
	add_child(monsters)
	monsters.setup(vfx, _shadow_tex)

	spells = SpellSystem.new()
	spells.name = "SpellSystem"
	add_child(spells)
	spells.setup(
		player,
		monsters,
		vfx,
		Callable(self, "add_shake"),
		Callable(self, "trigger_hitstop")
	)

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "MainCamera"
	camera.fov = 42.0
	camera.near = 0.5
	camera.far = 140.0
	camera.current = true
	add_child(camera)
	camera.global_position = Vector3(2.8, 6.4, 8.6)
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
	spells.loop_sealed.connect(_on_loop_sealed)
	monsters.boss_spawned.connect(_on_boss_spawned)
	monsters.boss_hp_changed.connect(_on_boss_hp_changed)
	monsters.boss_defeated.connect(_on_boss_defeated)

func add_shake(amount: float) -> void:
	_shake_trauma = minf(1.0, _shake_trauma + amount)

func trigger_hitstop(duration: float) -> void:
	_hitstop_timer = maxf(_hitstop_timer, duration)

func _on_loop_sealed(_caught_count: int, _center_pos: Vector3) -> void:
	total_seals += 1
	hud.dismiss_hint()

func start_run() -> void:
	get_tree().paused = false
	elapsed_sec = 0.0
	rerolls_left = 1
	total_seals = 0
	_shake_trauma = 0.0
	_hitstop_timer = 0.0
	vfx.reset_all()
	monsters.reset_all()
	player.reset_run()
	spells.reset_all()
	arena.update_around(Vector3.ZERO)

	# Opening courtyard pack positioned so the player can immediately draw their first Chalk Loop
	for i in range(5):
		var ang := TAU * float(i) / 5.0
		monsters.spawn_monster("blob", Vector3(cos(ang) * 9.0, 0.0, sin(ang) * 9.0), 0.0)

	state = GameState.PLAYING
	hud.show_playing()
	hud.update_slots(player.upgrades)
	hud.update_stats(elapsed_sec, 0, 0, 0, player.hp, player.max_hp, player.xp, player.xp_needed, player.level)
	SoundManager.start_music()

func _physics_process(delta: float) -> void:
	if state == GameState.TITLE:
		_title_orbit += delta * 0.28
		player.update_wizard(delta, Vector2.ZERO, false, null)
		var cam_pos := Vector3(sin(_title_orbit) * 8.2, 6.2, cos(_title_orbit) * 8.6)
		camera.global_position = camera.global_position.lerp(cam_pos, clampf(delta * 4.0, 0.0, 1.0))
		camera.look_at(Vector3(0.0, 1.05, 0.0), Vector3.UP)
		vfx.update_all(delta, Vector3.ZERO, 0.0, Callable(), Callable(), Callable())
		return

	if state != GameState.PLAYING:
		return

	# Tactile impact freeze-frame (hitstop) on Chalk-Loop snaps while camera punch still registers
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		_update_camera(delta)
		return

	elapsed_sec += delta
	var move_in := hud.joystick.get_combined_input()
	player.update_wizard(delta, move_in, true, vfx)
	arena.update_around(player.global_position)

	monsters.update_director(delta, elapsed_sec, player.global_position)
	monsters.update_monsters(
		delta,
		player.global_position,
		0.50,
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
		Callable(self, "_on_chest_collected")
	)

	_update_camera(delta)
	hud.update_stats(
		elapsed_sec,
		monsters._player_kills,
		total_seals,
		player.max_loop_combo,
		player.hp,
		player.max_hp,
		player.xp,
		player.xp_needed,
		player.level
	)

func _update_camera(delta: float) -> void:
	var target_cam := player.global_position + _cam_offset
	camera.global_position = camera.global_position.lerp(target_cam, 1.0 - exp(-9.5 * delta))
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.4)
		var mag := _shake_trauma * _shake_trauma * 0.65
		camera.global_position += Vector3(
			randf_range(-mag, mag),
			randf_range(-mag, mag) * 0.4,
			randf_range(-mag, mag)
		)
	camera.look_at(player.global_position + Vector3(0.0, 0.55, 0.0), Vector3.UP)

func _on_player_hit(dmg: float, _source_pos: Vector3) -> void:
	var blocked := player.take_damage(dmg)
	if blocked:
		vfx.spawn_popup_text(player.global_position, "SIRLI KALKAN!", Color(0.96, 0.92, 0.82))
		vfx.spawn_ring(player.global_position + Vector3(0, 0.35, 0), 0.4, 3.8, Color(0.95, 0.92, 0.84), 0.32)
		add_shake(0.28)
		spells.trigger_armor_shatter_wave()
	elif player.invuln_timer > 0.45:
		vfx.spawn_sparks(player.global_position + Vector3(0, 0.85, 0), Color(0.84, 0.28, 0.18), 7, 5.0, 0.85)
		vfx.spawn_ring(player.global_position + Vector3(0, 0.12, 0), 0.3, 2.1, Color(0.84, 0.28, 0.18), 0.24)
		add_shake(0.40)

func _on_boss_slam(pos: Vector3, radius: float, dmg: float) -> void:
	vfx.spawn_ring(pos + Vector3(0, 0.10, 0), 0.5, radius, Color(0.84, 0.26, 0.18), 0.44)
	vfx.spawn_sparks(pos + Vector3(0, 0.45, 0), Color(0.14, 0.16, 0.20), 14, 7.2, 1.2)
	add_shake(0.62)
	SoundManager.play_boss_warning()
	if Vector2(player.global_position.x - pos.x, player.global_position.z - pos.z).length() <= radius:
		_on_player_hit(dmg, pos)

func _on_xp_collected(value: int) -> void:
	SoundManager.play_xp()
	player.gain_xp(float(value))

func _on_heal_collected(amount: float) -> void:
	player.heal(amount)
	vfx.spawn_popup_text(player.global_position, "+%d CAN" % int(amount), Color(0.26, 0.62, 0.38))
	SoundManager.play_shield_block()

func _on_boss_spawned(boss_name: String, max_hp: float) -> void:
	hud.show_boss_bar(boss_name, max_hp)
	add_shake(0.42)

func _on_boss_hp_changed(hp: float, max_hp: float) -> void:
	hud.update_boss_bar(hp, max_hp)

func _on_boss_defeated(_pos: Vector3) -> void:
	hud.hide_boss_bar()
	add_shake(0.70)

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
	for uid in GameData.UPGRADE_ORDER:
		var cur_lv := player.get_upgrade_level(uid)
		var def: Dictionary = GameData.UPGRADE_DEFS[uid]
		var max_lv := int(def["max_lv"])
		if cur_lv < max_lv:
			var next_lv := cur_lv + 1
			var levels_arr: Array = def["levels"]
			var badge := "YENİ DAMGA" if cur_lv == 0 else ("SV. %d -> %d" % [cur_lv, next_lv])
			var desc: String = levels_arr[clampi(next_lv - 1, 0, levels_arr.size() - 1)]
			pool.append({
				"id": uid,
				"title": def["name"],
				"tag": def["tag"],
				"badge": badge,
				"desc": desc,
				"color": def["color"]
			})

	pool.shuffle()
	var chosen: Array = []
	for i in range(mini(count, pool.size())):
		chosen.append(pool[i])

	if chosen.is_empty():
		chosen.append({
			"id": "heal",
			"title": "Sıcak Kil Merhemi",
			"tag": "ONARIM",
			"badge": "ANLIK",
			"desc": "Canını 45 yeniler.",
			"color": Color(0.26, 0.50, 0.33)
		})
	return chosen

func _on_upgrade_chosen(id: String) -> void:
	if id == "heal":
		player.heal(45.0)
	else:
		player.apply_upgrade(id)
		vfx.spawn_ring(player.global_position + Vector3(0, 0.12, 0), 0.35, 3.2, Color(0.88, 0.64, 0.20), 0.34)
	hud.update_slots(player.upgrades)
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
		var uid: String = c["id"]
		if uid == "heal":
			player.heal(50.0)
			rewards.append("+50 Can Onarıldı")
		else:
			player.apply_upgrade(uid)
			var new_lv := player.get_upgrade_level(uid)
			rewards.append("%s -> Sv. %d" % [String(c["title"]), new_lv])
	player.heal(35.0)
	rewards.append("+35 Sıcak Kil Şifası")
	hud.update_slots(player.upgrades)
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
	var is_rec := GameData.record_run(elapsed_sec, monsters._player_kills, player.max_loop_combo)
	hud.show_gameover(
		elapsed_sec,
		monsters._player_kills,
		total_seals,
		player.max_loop_combo,
		player.level,
		is_rec,
		player.upgrades
	)
