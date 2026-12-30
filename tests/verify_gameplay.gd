extends SceneTree

func _init() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	print("=== Minik Büyücü Survivors Headless Verification ===")
	var scene := load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		printerr("FAIL: Could not load res://scenes/main.tscn")
		quit(1)
		return
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame

	# 1. Verify title screen & player rig
	if game.player == null or game.monsters == null or game.spells == null or game.hud == null:
		printerr("FAIL: Core subsystems missing")
		quit(1)
		return
	print("OK: Title diorama initialized with PlayerWizard, MonsterManager, SpellSystem, GameHUD")

	# 2. Start run and verify starter monsters spawn
	game.start_run()
	await physics_frame
	await physics_frame
	var initial_count: int = game.monsters.get_active_count()
	print("OK: Initial monsters spawned = ", initial_count)
	if initial_count <= 0:
		printerr("FAIL: No initial monsters spawned")
		quit(1)
		return

	# 3. Simulate movement + auto-casting star bolts
	game.hud.joystick.move_vector = Vector2(0.8, -0.4)
	game.hud.joystick._active_touch_id = 0
	for i in range(60):
		game._physics_process(1.0 / 60.0)
	var moved_dist: float = game.player.global_position.length()
	print("OK: Player moved distance = %.2f m" % moved_dist)
	if moved_dist < 1.0:
		printerr("FAIL: Player did not move with joystick")
		quit(1)
		return

	# 4. Unlock all 6 spells at Lv.5 + all 6 tomes + all 6 evolutions!
	for sid in GameData.SPELL_ORDER:
		game.player.spells[sid] = 5
	for tid in GameData.TOME_ORDER:
		game.player.apply_upgrade("tome", tid)
	var evo_list: Array = game.player.get_evolvable_spells()
	print("OK: Evolvable spells count = ", evo_list.size())
	if evo_list.size() != 6:
		printerr("FAIL: Expected 6 evolvable spells, got ", evo_list.size())
		quit(1)
		return
	for sid in evo_list:
		game.player.apply_upgrade("evolve", sid)

	# 5. Spawn dense monsters including a Boss, run 120 frames with all evolved spells active
	for k in range(18):
		var a := TAU * float(k) / 18.0
		game.monsters.spawn_monster("skeleton" if k % 3 == 0 else "wraith", game.player.global_position + Vector3(cos(a) * 5.0, 0, sin(a) * 5.0), 80.0)
	game.monsters.spawn_monster("boss", game.player.global_position + Vector3(6.5, 0, 0), 80.0)

	game.hud.joystick._active_touch_id = -1
	game.hud.joystick.move_vector = Vector2.ZERO
	for i in range(120):
		game._physics_process(1.0 / 60.0)

	print("OK: Active monsters after evolved barrage = ", game.monsters.get_active_count())
	print("OK: Kills = ", game.monsters._player_kills)
	print("OK: Per-spell damage = ", game.player.spell_damage)

	# 6. Test chest reward & game-over transition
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

	# 7. Test upgrade choice generation
	var choices: Array = game.build_upgrade_choices(3)
	print("OK: Built upgrade choices count = ", choices.size())

	# 8. Test Trail3D exists on player scarf
	var has_trail := game.player._scarf_trail is Trail3D
	print("OK: Godot 4.8 Trail3D scarf attached = ", has_trail)
	if not has_trail:
		printerr("FAIL: Missing Trail3D on player scarf")
		quit(1)
		return

	print("ALL_CHECKS_PASSED")
	quit(0)
