extends SceneTree

const Game = preload("res://scripts/game.gd")
const Rules = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")
const Session = preload("res://scripts/game_session.gd")
const SAVE := "user://director-cut-test.json"
const STAGE := "user://director-cut-test-stage.json"
const RECOVERY := "user://director-cut-test-recovery.json"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)

func tap(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)

func cell_center(scene, cell: Vector2i) -> Vector2:
	return scene.board_view.get_global_transform_with_canvas() * scene.board_view._point(Vector2(cell) + Vector2.ONE * 0.5)

func run() -> void:
	var game_scene = load("res://main.tscn").instantiate()
	Palette.select_theme("vines")
	game_scene.session_store.path = SAVE
	game_scene.director_store.path = STAGE
	root.add_child(game_scene)
	game_scene.session_enabled = true
	game_scene._autosave()
	var regular = game_scene.game
	var regular_save := FileAccess.get_file_as_string(SAVE)
	game_scene._show_menu("Settings")
	var board_rect: Rect2 = game_scene.board_view.get_rect()
	var layout: Array = game_scene._controls().map(func(control): return control.get_rect())
	game_scene.settings_options.back().pressed.emit()
	check(game_scene.game != regular and game_scene.game.director_cut and not game_scene.palette_menu.visible, "The Settings toggle opens an independent copy")
	check(game_scene.board_view.get_rect() == board_rect and game_scene._controls().map(func(control): return control.get_rect()) == layout, "Director’s Cut keeps the game layout")

	var old_offer: String = game_scene.game.queue[game_scene.game.index]
	game_scene.skip_button.pressed.emit()
	check(game_scene.game.queue[game_scene.game.index] != old_offer, "Skip changes the offered piece")
	var corner := Vector2i.ZERO
	tap(cell_center(game_scene, corner))
	check(game_scene.has_hover and game_scene.selected == corner and game_scene.floating_piece.valid, "A board tap positions a piece away from existing tiles")
	var first_cell: Vector2i = game_scene.cells[0]
	game_scene._place()
	game_scene.board_view.advance_growth(100.0)
	check(game_scene.game.board[first_cell.y][first_cell.x] != 0 and not game_scene.game.over, "Detached placement works in Director’s Cut")

	var staged_game = game_scene.game
	var staged_board: Array = staged_game.board.duplicate(true)
	game_scene._show_menu("Themes")
	for row: Button in game_scene.theme_options:
		if row.get_meta("theme_id") == "coral_reef":
			row.pressed.emit()
			break
	check(Palette.theme_id() == "coral_reef" and game_scene.board_view.board_frame.theme_id == "coral_reef", "The existing Themes button restyles the board")
	check(game_scene.game == staged_game and game_scene.game.board == staged_board and not game_scene.confirmation.visible, "Changing themes preserves the staged design")
	check(FileAccess.get_file_as_string(SAVE) == regular_save, "Director’s Cut preserves the regular autosave")
	game_scene._toggle_director_cut()
	check(game_scene.game == regular and not game_scene.game.director_cut and Palette.theme_id() == "vines", "Exiting returns to the original game and theme")
	game_scene._toggle_director_cut()
	check(game_scene.game == staged_game and game_scene.game.board == staged_board and Palette.theme_id() == "coral_reef", "Re-entering resumes the staged board and theme")

	var staging := Game.new(9, 123, Game.Difficulty.EASY, [], true)
	check(staging.offer_piece("T"), "All piece shapes are available regardless of difficulty")
	for i in range(5):
		check(staging.skip(), "Skip is unlimited")
		check(staging.offer_piece("Dot") and staging.place([Vector2i.ZERO], Vector2i(i, 0)).ok, "Director places detached tiles")
	for i in range(5):
		check(staging.undo(), "Undo can reach all five placements")
	for i in range(5):
		check(staging.offer_piece("Dot") and staging.place([Vector2i.ZERO], Vector2i(i, 0)).ok and staging.erase(Vector2i(i, 0)), "Erase is unlimited")
	check(staging.undo_left == 3 and staging.skip_left == 3 and staging.erase_left == 3, "Staging actions never spend jokers")

	# Record more placements than the regular save's three-undo limit.
	for x in range(1, 5):
		game_scene.game.offer_piece("Dot")
		check(game_scene.game.place([Vector2i.ZERO], Vector2i(x, 8)).ok, "Add a placement to the persisted undo history")
	game_scene.board_view.show_settled(game_scene.game.board)
	game_scene.cells = game_scene._offered_cells()
	game_scene._clear_selection()
	game_scene._refresh_and_save()
	var staged_anchor := Vector2i(3, 2)
	tap(cell_center(game_scene, staged_anchor))
	var saved_cells: Array = game_scene.cells.duplicate()
	var saved_board: Array = game_scene.game.board.duplicate(true)
	var saved_history: Array = game_scene.game.history.duplicate(true)
	check(game_scene.has_hover and game_scene.selected == staged_anchor, "The recording position includes a staged piece")
	check(FileAccess.get_file_as_string(SAVE) == regular_save, "Director’s Cut still saves separately")
	game_scene.queue_free()
	await process_frame

	game_scene = launch_saved_game()
	check(game_scene.game.director_cut and Palette.theme_id() == "coral_reef", "Reopening after active staging returns to Director’s Cut")
	check(game_scene.game.board == saved_board and game_scene.game.history == saved_history, "The staged board and full undo history survive reopening")
	check(game_scene.has_hover and game_scene.selected == staged_anchor and game_scene.cells == saved_cells, "Reopening restores the positioned offer for recording")
	game_scene._toggle_director_cut()
	check(not game_scene.game.director_cut and game_scene.game.board == regular.board, "Exiting Director’s Cut still restores the regular game after reopening")
	game_scene.queue_free()
	await process_frame

	game_scene = launch_saved_game()
	check(not game_scene.game.director_cut, "Reopening after exiting Director’s Cut starts in regular play")
	game_scene._toggle_director_cut()
	check(game_scene.game.director_cut and game_scene.game.board == saved_board and game_scene.selected == staged_anchor, "The saved stage is still available")
	test_recovery(game_scene.director_store.load_state())
	test_failed_close(game_scene)
	game_scene.queue_free()
	await process_frame
	for path in [SAVE, SAVE + ".bak", STAGE, STAGE + ".bak", STAGE + ".tmp", RECOVERY, RECOVERY + ".bak", RECOVERY + ".tmp"]:
		DirAccess.remove_absolute(path)
	print("Director’s Cut: %d failures" % failures)
	quit(1 if failures else 0)

func launch_saved_game():
	Palette.select_theme("vines")
	var scene = load("res://main.tscn").instantiate()
	scene.session_enabled = true
	scene.session_store.path = SAVE
	scene.director_store.path = STAGE
	root.add_child(scene)
	return scene

func write_snapshot(path: String, snapshot: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(snapshot))
	file.close()

func test_recovery(snapshot: Dictionary) -> void:
	var store := Session.new(true)
	store.path = RECOVERY
	var old := snapshot.duplicate(true)
	old.erase("save_revision")
	old.selected = [1, 2]
	write_snapshot(RECOVERY, old)
	var newer := old.duplicate(true)
	newer.selected = [3, 2]
	write_snapshot(RECOVERY + ".tmp", newer)
	check(store.load_state().selected == [3.0, 2.0], "Resume the complete temporary snapshot left by a failed legacy file replacement")

	DirAccess.remove_absolute(RECOVERY)
	DirAccess.make_dir_absolute(RECOVERY)
	newer.selected = [5, 2]
	check(store.save_state(newer) and store.load_state().selected == [5.0, 2.0], "Save and reload the latest position when the primary path cannot be written")
	var broken := FileAccess.open(RECOVERY + ".bak", FileAccess.WRITE)
	broken.store_string("{")
	broken.close()
	check(store.load_state().selected == [3.0, 2.0], "An interrupted write preserves the previous complete snapshot")
	DirAccess.remove_absolute(RECOVERY)

func test_failed_close(scene) -> void:
	var blocked := "user://director-cut-test-blocked.json"
	var slots := [blocked, blocked + ".bak", blocked + ".tmp"]
	for slot: String in slots:
		DirAccess.make_dir_absolute(slot)
	scene.director_store.path = blocked
	scene.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(scene.store_dialog.visible and scene.game.director_cut, "The window stays open and explains a failed save")
	scene.director_store.path = STAGE
	for slot: String in slots:
		DirAccess.remove_absolute(slot)
