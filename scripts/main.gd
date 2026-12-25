extends Node
## Moves between the screens: main screen, pick screen, then the event.
##
##   main screen -> pick screen -> race or long jump -> pick screen -> ...
##
## To test the race balance without a window:
##   godot --headless --path . -- --sim

const MAIN_MENU := preload("res://scripts/main_menu.gd")
const PICK_SCREEN := preload("res://scripts/pick_screen.gd")
const RACE := preload("res://scenes/race.tscn")
const LONG_JUMP := preload("res://scenes/long_jump.tscn")
const TRACK_FILE := preload("res://tracks/track_example.gd")

var event_node: Node             # the race or long jump being played, if any
var menu: Page
var pick_screen: Page


func _ready() -> void:
	if "--sim" in OS.get_cmdline_user_args():
		var track := RaceTrack.new()
		track.load_data(TRACK_FILE.DATA)
		BalanceSim.new().run(track)
		track.free()
		get_tree().quit()
		return
	var layer := CanvasLayer.new()
	add_child(layer)
	menu = MAIN_MENU.new()
	layer.add_child(menu)
	menu.event_chosen.connect(_open_pick_screen)
	pick_screen = PICK_SCREEN.new()
	pick_screen.race_types = RaceEvent.RACE_TYPES
	layer.add_child(pick_screen)
	pick_screen.start_pressed.connect(_start_event)
	pick_screen.back_pressed.connect(menu.open)
	menu.open()


func _open_pick_screen(event: String) -> void:
	if event_node != null:
		event_node.queue_free()
		event_node = null
	pick_screen.open(event)


## group is the chosen animal, or -1 to watch the AI.
func _start_event(event: String, group: int, type_index: int) -> void:
	event_node = RACE.instantiate() if event == "race" else LONG_JUMP.instantiate()
	add_child(event_node)
	event_node.left.connect(_open_pick_screen.bind(event))
	if event == "race":
		event_node.begin(group, type_index)
	else:
		event_node.begin(group)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_F11:
		return
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		get_window().size = Vector2i(1600, 900)
		get_window().move_to_center()
