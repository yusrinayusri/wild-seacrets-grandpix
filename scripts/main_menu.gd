extends Page
## The first screen: choose the race or the long jump.

signal event_chosen(event: String)

const EVENTS: Array[Dictionary] = [
	{"id": "race", "name": "Race", "about": "Seen from above. Drive a lap against 7 animals."},
	{"id": "long_jump", "name": "Long jump", "about": "Seen from the side. Run, jump, and beat 12 metres."},
]
const CARD := Vector2(860, 620)

var _chosen := 0
var _track_line := PackedVector2Array()
var _runners: Array[Racer] = []
var _jumper: Jumper
var _path := PackedVector2Array()
var _time := 0.0


func _ready() -> void:
	super()
	for i in EVENTS.size():
		_buttons[EVENTS[i]["id"]] = Rect2(80 + i * (CARD.x + 40), 260, CARD.x, CARD.y)

	# A small copy of the real track for the race card.
	var track := RaceTrack.new()
	track.load_data(preload("res://tracks/track_example.gd").DATA)
	var area := track.bounds()
	for p in track.pts:
		_track_line.append((p - area.get_center()) * 1.85)
	track.free()
	for i in 3:
		var racer := Racer.new()
		racer.data = AnimalData.GROUPS[[0, 4, 1][i]]
		racer.kind = racer.data["move"]
		racer.art_scale = 0.85
		add_child(racer)
		racer.set_process(false)
		_runners.append(racer)

	# The frog on a perfect jump for the long jump card.
	_path = LongJumpRules.flight("hopper", 13.0, 20.0)
	_jumper = Jumper.new()
	_jumper.data = AnimalData.GROUPS[7]
	_jumper.unit = 34.0
	add_child(_jumper)


func open() -> void:
	show()


func _press(button: String, _double: bool) -> void:
	hide()
	event_chosen.emit(button)


func _key(code: Key, held: bool) -> bool:
	match code:
		KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D:
			_chosen = 1 - _chosen
		KEY_1, KEY_2:
			_press(EVENTS[code - KEY_1]["id"], false)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not held:
				_press(EVENTS[_chosen]["id"], false)
		KEY_ESCAPE:
			if not held:
				get_tree().quit()
		_:
			return false
	return true


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	for i in EVENTS.size():
		if _hover == EVENTS[i]["id"]:
			_chosen = i
	var n := _track_line.size()
	for i in _runners.size():
		var racer := _runners[i]
		var k := int(_time * 34.0 + 330.0 - i * 34.0) % n
		var next := (k + 3) % n
		racer.position = _corner() + _race_centre() + _track_line[k]
		racer.heading = (_track_line[next] - _track_line[k]).angle()
		racer.stride = _time * 14.0
		racer.distance = _time * 20.0
		racer.queue_redraw()
	var beat := fposmod(_time, 2.6)
	var step := clampi(int(beat * 0.55 / LongJumpRules.STEP), 0, _path.size() - 1)
	var landed := step == _path.size() - 1
	_jumper.position = _corner() + _pit_start() + Vector2(_path[step].x, -_path[step].y) * _metre()
	_jumper.pose = Jumper.Pose.LAND if landed else Jumper.Pose.AIR
	_jumper.flight = float(step) / _path.size()
	_jumper.queue_redraw()
	queue_redraw()


func _race_centre() -> Vector2:
	return _buttons["race"].position + Vector2(CARD.x * 0.5, 235)


func _pit_start() -> Vector2:
	return _buttons["long_jump"].position + Vector2(110, 380)


func _metre() -> float:
	return 47.0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("14231f"))
	draw_set_transform(_corner())
	_text(Vector2(80, 120), "Wild SEAcrets: Grand Prix", 64)
	_text(Vector2(82, 172), "Your favourite. No limits.", 28, GOLD)
	for i in EVENTS.size():
		var id: String = EVENTS[i]["id"]
		var at := _buttons[id].position
		_card(id, i == _chosen)
		if id == "race":
			_draw_track()
		else:
			_draw_pit()
		_text(at + Vector2(36, 530), EVENTS[i]["name"], 44, GOLD if i == _chosen else TEXT)
		_text(at + Vector2(36, 578), EVENTS[i]["about"], 24, SOFT)
	_text(Vector2(80, 960), "What do you want to play?  Click a card, or use the arrows and Enter.", 24)
	_text(Vector2(80, 1034), "F11: window    Esc: quit", 20, SOFT)
	draw_set_transform(Vector2.ZERO)


func _draw_track() -> void:
	var area := _buttons["race"]
	_rounded(Rect2(area.position + Vector2(20, 20), Vector2(CARD.x - 40, 440)), Color("4f8a45"))
	var line := PackedVector2Array()
	for k in range(0, _track_line.size(), 4):
		line.append(_race_centre() + _track_line[k])
	line.append(line[0])
	line.append(line[1])
	draw_polyline(line, RaceTrack.COL_TRACK_EDGE, 36.0, true)
	draw_polyline(line, RaceTrack.COL_TRACK, 31.0, true)


func _draw_pit() -> void:
	var area := _buttons["long_jump"]
	var box := Rect2(area.position + Vector2(20, 20), Vector2(CARD.x - 40, 440))
	_rounded(box, Color("5f9a4c"))
	var start := _pit_start()
	_rounded(Rect2(box.position, Vector2(box.size.x, 60)), Color("9fd3e6"))
	draw_rect(Rect2(box.position + Vector2(0, 30), Vector2(box.size.x, start.y - box.position.y - 30)), Color("9fd3e6"))
	draw_rect(Rect2(start, Vector2(14.6 * _metre(), 26)), RaceTrack.COL_TRACK)
	draw_rect(Rect2(start - Vector2(8, 0), Vector2(8, 26)), Color.WHITE)
	var arc := PackedVector2Array()
	for i in range(0, _path.size(), 4):
		arc.append(start + Vector2(_path[i].x, -_path[i].y - 1.0) * _metre())
	for i in range(0, arc.size() - 1, 2):
		draw_line(arc[i], arc[i + 1], Color(1, 1, 1, 0.8), 4.0, true)
	for m: int in [4, 8, 12]:
		var x := start.x + m * _metre()
		draw_line(Vector2(x, start.y), Vector2(x, start.y + 26), Color("5d5488"), 3.0)
		_text(Vector2(x - 40, start.y + 54), "%d m" % m, 20, TEXT, 80, HORIZONTAL_ALIGNMENT_CENTER)
