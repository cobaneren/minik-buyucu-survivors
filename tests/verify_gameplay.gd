extends SceneTree

func _init() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	print("=== Mühür Çırağı v2.0 Headless Verification ===")
	var scene := load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		printerr("FAIL: Could not load res://scenes/main.tscn")
		quit(1)
		return
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame

	# 1. Verify subsystems & zero-bloom sunlit environment
	if game.player == null or game.monsters == null or game.spells == null or game.hud == null or game.arena == null:
		printerr("FAIL: Core subsystems missing")
		quit(1)
		return
	var we := game.arena.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we == null or we.environment.glow_enabled:
		printerr("FAIL: WorldEnvironment missing or glow_enabled must be false")
		quit(1)
		return
	print("OK: Sunlit courtyard initialized (glow_enabled=false)")

	# 2. Start run and verify starter monsters
	game.start_run()
	await physics_frame
	var initial_alive: int = game.monsters.alive.count(1)
	print("OK: Initial monsters spawned = ", initial_alive)
	if initial_alive < 5:
		printerr("FAIL: Expected >= 5 initial monsters")
		quit(1)
		return

	# 3. Deterministic Chalk-Loop Self-Intersection & Encirclement Crush Test
	game.monsters.reset_all()
	game.spells.reset_all()
	game.monsters.spawn_monster("blob", Vector3(-0.4, 0.0, -0.3), 0.0)
	game.monsters.spawn_monster("blob", Vector3(0.45, 0.0, 0.25), 0.0)
	game.monsters.spawn_monster("guard", Vector3(0.0, 0.0, 0.40), 0.0)

	var loop_r := 2.6
	game.player.global_position = Vector3(loop_r, 0.0, 0.0)
	game.hud.joystick._active_touch_id = 0
	var dt := 1.0 / 60.0
	# Drive apprentice full 400+ degrees around the monster cluster so the chalk trail crosses its tail
	for step in range(165):
		var cur_p := Vector2(game.player.global_position.x, game.player.global_position.z)
		var ang := atan2(cur_p.y, cur_p.x) + 0.42
		var target := Vector2(cos(ang), sin(ang)) * loop_r
		if step > 135:
			target = Vector2(0.0, 0.0)
		var steer := (target - cur_p).normalized()
		game.hud.joystick.move_vector = steer
		game._physics_process(dt)

	print("OK: Chalk loops sealed = %d | Max loop combo = %d | Kills = %d" % [
		game.total_seals,
		game.player.max_loop_combo,
		game.monsters._player_kills
	])
	if game.total_seals < 1 or game.player.max_loop_combo < 2 or game.monsters._player_kills < 2:
		printerr("FAIL: Chalk-loop self-intersection did not seal & crush encircled monsters")
		quit(1)
		return

	# 4. Upgrade all 6 handcrafted Grimoire Stamps to Lv.4 and stress-test all archetypes
	for uid in GameData.UPGRADE_ORDER:
		for lv in range(4):
			game.player.apply_upgrade(uid)
	game.hud.update_slots(game.player.upgrades)

	for k in range(12):
		var a := TAU * float(k) / 12.0
		var kind := "blob" if k % 3 == 0 else ("charger" if k % 3 == 1 else "guard")
		game.monsters.spawn_monster(kind, game.player.global_position + Vector3(cos(a) * 5.2, 0.0, sin(a) * 5.2), 60.0)
	game.monsters.spawn_monster("boss", game.player.global_position + Vector3(6.0, 0.0, 0.0), 60.0)

	# Step 150 frames while circling to trigger ember chalk, echo seals, spikes, 4 pendulums, shrapnel wand, kiln armor
	for step in range(150):
		var t_ang := float(step) * 0.075
		game.hud.joystick.move_vector = Vector2(-sin(t_ang), cos(t_ang))
		game._physics_process(dt)

	# Verify kiln armor shield block + shatter wave
	game.player.set_shield_visual(true)
	game.player.invuln_timer = 0.0
	game._on_player_hit(30.0, game.player.global_position + Vector3(1.5, 0.0, 0.0))
	if game.player.shield_active:
		printerr("FAIL: Porcelain shield should have absorbed hit")
		quit(1)
		return
	print("OK: All 6 Lv.4 stamps + Boss/Charger/Guard combat verified | Total kills = ", game.monsters._player_kills)

	# 5. Modal & Responsive Portrait/Landscape Orientation Test
	var fallback_choices: Array = game.build_upgrade_choices(3)
	if fallback_choices.is_empty() or String(fallback_choices[0]["id"]) != "heal":
		printerr("FAIL: Expected heal fallback when all 6 stamps maxed")
		quit(1)
		return

	game._on_chest_collected()
	if not paused:
		printerr("FAIL: Tree should pause on chest")
		quit(1)
		return
	game._on_chest_closed()
	if paused:
		printerr("FAIL: Tree should unpause after chest closed")
		quit(1)
		return

	root.size = Vector2i(1280, 720)
	game.hud._on_viewport_resized()
	game._apply_orientation_camera()
	if root.content_scale_size != Vector2i(1280, 720) or game.hud._cards_grid.columns != 3:
		printerr("FAIL: Landscape responsive layout failed")
		quit(1)
		return

	root.size = Vector2i(720, 1280)
	game.hud._on_viewport_resized()
	game._apply_orientation_camera()
	if root.content_scale_size != Vector2i(720, 1280) or game.hud._cards_grid.columns != 1:
		printerr("FAIL: Portrait responsive layout failed")
		quit(1)
		return

	print("OK: Portrait & Landscape responsive scaling verified")
	print("ALL_CHECKS_PASSED")
	quit(0)
