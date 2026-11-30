extends SceneTree

const Palette = preload("res://scripts/palette.gd")
const Store = preload("res://scripts/theme_store.gd")
const Game = preload("res://scripts/game.gd")
const PATH := "user://christmas_redemption_test.json"
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize(): run.call_deferred()

func run():
	DirAccess.remove_absolute(PATH)
	Palette.select_theme("vines")
	var game = load("res://main.tscn").instantiate()
	game.session_enabled = false
	root.add_child(game)
	await process_frame
	check(game.game.difficulty == Game.Difficulty.EASY and game.difficulty == Game.Difficulty.EASY and game.game.board.size() == 9 and Palette.theme_id() == "vines", "Fresh game defaults are Easy, 9x9, Vines")
	game.theme_store.redemption_path = PATH
	game.theme_store.redeemed.clear()
	game._select_theme("christmas_joy")
	check(not game.buy_theme_button.visible and not game.redeem_theme_button.visible, "Purchase controls do not appear before the trial ends")
	game.game.lost = true
	game.game._refresh_over()
	game._refresh()
	check(game.buy_theme_button.visible and game.redeem_theme_button.visible, "Buy and Redeem share the existing finished-trial rule")
	check(game.redeem_theme_button.position.y > game.buy_theme_button.get_rect().end.y, "Redeem is directly below Buy")
	game.redeem_theme_button.pressed.emit()
	var dialog = game.redeem_dialog
	await process_frame
	check(dialog.visible and dialog.fields.size() == 8 and game.confirmation_blocker.visible, "Redemption opens eight independent boxes over an input blocker")
	for size in [Vector2(360,640),Vector2(540,825),Vector2(720,1100)]:
		dialog.layout(size, 10, 20)
		await process_frame
		check(Rect2(Vector2.ZERO,size).grow(0.1).encloses(dialog.get_rect()), "Redemption dialog fits the screen: %s %s"%[size,dialog.get_rect()])
		for field: LineEdit in dialog.fields:
			check(dialog.get_global_rect().grow(0.1).encloses(field.get_global_rect()), "Code boxes fit inside the dialog")
	dialog._input_changed("XMAS1234",0)
	dialog.get_ok_button().pressed.emit()
	check(dialog.visible and not game.theme_store.can_replay("christmas_joy"), "Other XMAS codes are rejected without closing the input")
	dialog._input_changed("xmas2627",0)
	check(dialog.code() == "XMAS2627", "Pasting fills all eight boxes and normalizes case")
	var erase := InputEventKey.new()
	erase.pressed = true
	erase.keycode = KEY_BACKSPACE
	dialog.fields[7].text = ""
	dialog._navigate(erase,7)
	check(dialog.fields[6].text.is_empty(), "Backspace from an empty box edits the preceding box")
	dialog._input_changed("xmas2627",0)
	dialog.get_ok_button().pressed.emit()
	check(not dialog.visible and game.theme_store.can_replay("christmas_joy"), "Only the exact code unlocks the theme")
	check(not game.buy_theme_button.visible and not game.redeem_theme_button.visible and not game.replay_button.disabled, "Unlock removes purchase controls and permits replay")
	game._show_menu("Themes")
	var first: Button
	for option: Button in game.theme_options:
		if first == null or option.position.y < first.position.y: first = option
	check(first.get_meta("theme_id") == "christmas_joy", "Unlocked Christmas is first in the theme selection")
	game.theme_store._purchases({"response_code":0,"purchases":[]},true)
	check(game.theme_store.can_replay("christmas_joy"), "An empty Google Play restore cannot remove a redeemed unlock")
	var restored := Store.new()
	restored.redemption_path = PATH
	root.add_child(restored)
	check(restored.can_replay("christmas_joy"), "Code unlock survives app restart without Google Play")
	check(not restored.redeem("vines","XMAS2627").ok, "The code cannot unlock another product")
	restored.queue_free()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(PATH)
	print("Christmas redemption: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
