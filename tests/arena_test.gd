extends SceneTree

var failures := 0
var directory := "user://arena-test-" + Crypto.new().generate_random_bytes(8).hex_encode()


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	print("%s: %s" % ["PASS" if condition else "FAIL", description])
	if not condition:
		failures += 1


func _run() -> void:
	var store := ArenaStore.new(directory)
	var layout := ArenaLayout.starter(true)
	_check(store.list_arenas().is_empty(), "A new arena library starts empty")
	var saved := store.save_arena("Woodland Test", layout)
	_check(not saved.is_empty(), "A layered arena can be saved")
	if saved.is_empty():
		quit(1)
		return
	var id: String = saved.id
	var reloaded := ArenaStore.new(directory)
	_check(reloaded.get_arena(id).payload == layout, "A fresh store restores geometry, layers, asset IDs and spawns")
	var invalid := layout.duplicate(true)
	invalid.elements[1].y = 580
	_check(ArenaLayout.validate(invalid).contains("out of the platform"), "A spawn intersecting a platform is rejected")
	_check(store.save_arena("Unsafe", invalid, id).is_empty(), "An invalid edit cannot replace a good save")
	invalid.elements[1].y = 10
	_check(ArenaLayout.validate(invalid).contains("arena edge"), "A spawn without room inside the arena is rejected")
	invalid.elements[1].x = 700
	invalid.elements[1].y = 300
	_check(ArenaLayout.validate(invalid).contains("room to land"), "A spawn with no nearby floor is rejected")
	invalid = layout.duplicate(true)
	invalid.elements[1].x = invalid.elements[2].x
	_check(ArenaLayout.validate(invalid).contains("away from spawn"), "Overlapping spawns are rejected")
	invalid.elements.remove_at(1)
	_check(ArenaLayout.validate(invalid).contains("spawn points"), "A saved arena needs room for all eight fighters")
	var bad_id := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
	var bad_path := directory.path_join(bad_id + ".json")
	var corrupt := FileAccess.open(bad_path, FileAccess.WRITE)
	corrupt.store_string("{bad")
	corrupt.close()
	var missing := saved.duplicate(true)
	missing.id = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
	missing.payload.background = "missing_asset"
	var missing_path := directory.path_join(missing.id + ".json")
	var missing_json := JSON.stringify(missing)
	var missing_file := FileAccess.open(missing_path, FileAccess.WRITE)
	missing_file.store_string(missing_json)
	missing_file.close()
	_check(store.list_arenas().size() == 1 and store.skipped_count == 2, "Corrupt and missing-asset records leave healthy arenas selectable")
	_check(store.get_arena(missing.id).is_empty() and store.last_error.contains("background is missing"),
		"Missing assets produce a specific error")
	_check(FileAccess.get_file_as_string(bad_path) == "{bad" and FileAccess.get_file_as_string(missing_path) == missing_json,
		"Unreadable saves are kept byte-for-byte")
	var blocked := ArenaStore.new(bad_path)
	_check(blocked.save_arena("Blocked", layout).is_empty() and not blocked.last_error.is_empty(),
		"Unwritable storage returns an actionable error")
	await _play_flow(store, id)
	for filename in DirAccess.open(directory).get_files():
		DirAccess.remove_absolute(directory.path_join(filename))
	DirAccess.remove_absolute(directory)
	print("Arena checks complete: %d failure(s)." % failures)
	quit(0 if failures == 0 else 1)


func _play_flow(store: ArenaStore, id: String) -> void:
	var game = load("res://main.tscn").instantiate()
	game.arena_store = store
	root.add_child(game)
	await process_frame
	var builder: StageBuilder = game.stage_builder
	game.builder_button.pressed.emit()
	_check(builder.visible and paused, "Stage Builder opens from the match and pauses it")
	for index in builder.saved.item_count:
		if builder.saved.get_item_metadata(index) == id:
			builder.saved.select(index)
	builder._open_choice()
	_check(builder.record_id == id, "A saved arena reopens in the builder")
	builder._add(ArenaLayout.element("platform", Vector2(500, 360), Vector2(180, 24)))
	builder._move(Vector2(480, 340))
	builder.fields[2].value = 210
	builder._duplicate()
	builder._remove()
	builder._select(1)
	builder.fields[1].value = 590
	_check(not builder._save() and builder.status.text.contains("platform"), "Builder explains why a bad spawn cannot be saved")
	builder.fields[1].value = 526
	_check(builder._save() and store.get_arena(id).payload.elements.back().w == 210, "A corrected layout saves edits")
	builder.arena_chosen.emit(id)
	_check(game.setup_panel.visible and game.arena_selector.get_selected_metadata() == id,
		"Choosing the arena opens Match Setup with that arena selected")
	for index in game.setup_rows.size():
		var row: Dictionary = game.setup_rows[index]
		row.control.select(FighterSlotConfig.ControlType.HUMAN if index == 0 else FighterSlotConfig.ControlType.CPU)
		row.team.value = 1 + index % 2
	game.mode_selector.select(MatchManager.MatchMode.TEAM_BATTLE)
	var save_path := directory.path_join(id + ".json")
	var saved_json := FileAccess.get_file_as_string(save_path)
	var corrupt := FileAccess.open(save_path, FileAccess.WRITE)
	corrupt.store_string("{bad")
	corrupt.close()
	game._apply_setup()
	_check(game.setup_panel.visible and game.current_stage is ArenaStage
		and game.setup_message.text.contains("could not be opened"),
		"Start Match rechecks a selected file and keeps the running match intact if it becomes unreadable")
	var restore := FileAccess.open(save_path, FileAccess.WRITE)
	restore.store_string(saved_json)
	restore.close()
	game._apply_setup()
	_check(game.current_stage is CustomArena and game.fighters.size() == 8, "The saved arena starts an eight-fighter team match")
	var solids := 0
	for child in game.current_stage.get_children():
		if child is StaticBody2D:
			solids += 1
	_check(solids == 2, "Only platforms create collision bodies")
	for tick in 25:
		await physics_frame
	_check(game.fighters[0].is_on_floor(), "The human fighter lands on custom geometry")
	for index in [1, 3, 5, 7]:
		game.fighters[index].receive_environment_damage(1000)
	_check(game.reset_pending, "Defeating the opposing team completes the custom arena match")
	game.reset_round()
	_check(game.current_stage is CustomArena and game.fighters.size() == 8, "Restart keeps the custom arena")
	game.load_stage(1)
	_check(game.current_stage is FreewayStage, "The built-in Freeway remains playable")
