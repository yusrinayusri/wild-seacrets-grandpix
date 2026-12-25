class_name Page
extends Control
## Base for the full-screen pages (main screen, pick screen). It keeps a
## 1920x1080 layout centred on the screen and handles the mouse on buttons.

const PAGE := Vector2(1920, 1080)
const BACK := Color(0.07, 0.13, 0.12, 0.93)
const CARD_BACK := Color("1c2b2a")
const CARD_HOVER := Color("26393a")
const TEXT := Color("f4f1ea")
const SOFT := Color("a9b8b2")
const GOLD := Color("ffd35c")
const DARK := Color("1c1a22")

var _font: Font
var _buttons: Dictionary[String, Rect2] = {}
var _hover := ""                 # name of the button under the mouse


func _ready() -> void:
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


## What a click on a button does. Each page fills this in.
func _press(_button: String, _double: bool) -> void:
	pass


## What a key does. Returns false if the page does not use that key.
func _key(_code: Key, _held: bool) -> bool:
	return false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		_hover = _button_at(event.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover != "" else Control.CURSOR_ARROW
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and _hover != "":
		_press(_hover, click.double_click)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if visible and key != null and key.pressed and _key(key.keycode, key.echo):
		get_viewport().set_input_as_handled()


func _button_at(point: Vector2) -> String:
	for button in _buttons:
		if _buttons[button].has_point(point - _corner()):
			return button
	return ""


# ------------------------------------------------------------------ drawing helpers

## Top left of the 1920x1080 layout on wider or taller screens.
func _corner() -> Vector2:
	return ((size - PAGE) * 0.5).max(Vector2.ZERO)


func _text(at: Vector2, words: String, text_size: int, colour: Color = TEXT, width: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(_font, at, words, align, width, text_size, colour)


func _rounded(area: Rect2, colour: Color, border: Color = Color.TRANSPARENT, thick: int = 0) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(14)
	style.border_color = border
	style.set_border_width_all(thick)
	style.anti_aliasing_size = 1.0
	draw_style_box(style, area)


func _card(button: String, chosen: bool) -> void:
	var back := CARD_HOVER if chosen or _hover == button else CARD_BACK
	_rounded(_buttons[button], back, GOLD if chosen else SOFT.darkened(0.5), 4 if chosen else 1)


func _small_button(button: String, title: String, note: String, chosen: bool) -> void:
	var area := _buttons[button]
	_card(button, chosen)
	_text(area.position + Vector2(0, 42), title, 21, GOLD if chosen else TEXT, area.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_text(area.position + Vector2(0, 70), note, 18, SOFT, area.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _start_button(title: String) -> void:
	var area := _buttons["start"]
	_rounded(area, GOLD.lightened(0.25) if _hover == "start" else GOLD)
	_text(area.position + Vector2(0, 44), title, 32, DARK, area.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_text(area.position + Vector2(0, 74), "Press Enter", 18, Color("5a4a1a"), area.size.x, HORIZONTAL_ALIGNMENT_CENTER)
