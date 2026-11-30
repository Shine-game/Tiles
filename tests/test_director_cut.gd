extends SceneTree

const Game = preload("res://scripts/game.gd")
const Rules = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")
const SAVE := "user://director-cut-test.json"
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

	game_scene.queue_free()
	await process_frame
	for path in [SAVE, SAVE + ".bak"]:
		DirAccess.remove_absolute(path)
	print("Director’s Cut: %d failures" % failures)
	quit(1 if failures else 0)
