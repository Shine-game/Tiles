extends "res://scripts/menu_confirmation.gd"

var fields: Array[LineEdit] = []
var updating := false

func _init() -> void:
	super()
	dialog_text = "Enter your code"
	ok_button_text = "Redeem"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for i in range(8):
		var field := LineEdit.new()
		field.alignment = HORIZONTAL_ALIGNMENT_CENTER
		field.custom_minimum_size = Vector2(28, 52)
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		field.add_theme_font_size_override("font_size", 24)
		field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER if i >= 4 else LineEdit.KEYBOARD_TYPE_DEFAULT
		field.add_theme_constant_override("minimum_character_width", 1)
		field.focus_entered.connect(field.select_all)
		field.max_length = 8 # Permit pasting a complete code into any box.
		field.text_changed.connect(_input_changed.bind(i))
		field.gui_input.connect(_navigate.bind(i))
		field.text_submitted.connect(func(_value: String): ok_button.pressed.emit())
		row.add_child(field)
		fields.append(field)
	set_extra_content(row)

func begin() -> void:
	updating = true
	for field: LineEdit in fields: field.text = ""
	updating = false
	dialog_text = "Enter your code"
	open()
	fields[0].grab_focus.call_deferred()

func code() -> String:
	var result := ""
	for field: LineEdit in fields: result += field.text
	return result

func show_error(message: String) -> void:
	dialog_text = message
	open()
	fields[0].grab_focus.call_deferred()

func _input_changed(value: String, index: int) -> void:
	if updating: return
	updating = true
	var clean := ""
	for character: String in value.to_upper():
		if character in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789": clean += character
	fields[index].text = ""
	for i in range(mini(clean.length(), fields.size() - index)):
		fields[index+i].text = clean[i]
	updating = false
	if not clean.is_empty():
		var next := mini(index + clean.length(), fields.size() - 1)
		fields[next].grab_focus()
		fields[next].caret_column = fields[next].text.length()

func _navigate(event: InputEvent, index: int) -> void:
	if not event is InputEventKey or not event.pressed: return
	if event.keycode == KEY_BACKSPACE and fields[index].text.is_empty() and index > 0:
		fields[index-1].text = ""
		fields[index-1].grab_focus()
		fields[index].accept_event()
	elif event.keycode in [KEY_LEFT, KEY_RIGHT]:
		var next := clampi(index + (-1 if event.keycode == KEY_LEFT else 1), 0, 7)
		fields[next].grab_focus()
		fields[index].accept_event()

func layout(view: Vector2, pad: float, requested_clearance: float, anchor_bottom: float = -1.0) -> void:
	for field: LineEdit in fields:
		var face := InterfaceTheme.button_style("normal")
		face.shadow_size = 0
		face.set_content_margin_all(2)
		face.border_color = Interface.shade()
		field.add_theme_stylebox_override("normal", face)
		var focus := face.duplicate()
		focus.border_color = Interface.text()
		field.add_theme_stylebox_override("focus", focus)
	super(view, pad, minf(requested_clearance, 12.0), anchor_bottom)
