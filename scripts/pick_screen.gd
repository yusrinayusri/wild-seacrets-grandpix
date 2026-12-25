extends Page
## The screen before each event: pick an animal, then start. For a race it also
## picks the weather. For the long jump it shows each animal's best angle.
## Works with the mouse, or with the arrows, 1-8, M and Enter.

signal start_pressed(event: String, group: int, type_index: int)
signal back_pressed

const CARD := Vector2(425, 336)
const GAP := 20.0
const COLUMNS := 4
const LEFT := 80.0

## What each bar shows, and which numbers in AnimalData it comes from.
const BARS: Array[Array] = [
	["Speed", ["top_speed"]],
	["Push", ["accel"]],
	["Turning", ["grip"]],
	["Weight", ["mass"]],
]
const JUMP_ABOUT := {
	"agile_land": "A strong, balanced jump",
	"heavy_land": "Heavy: 70% of the leopard's reach",
	"primate": "75% of the leopard's reach",
	"crawling_bug": "Jump steep, then opens its wings",
	"fish": "Jumps like a fish out of water",
	"flyer": "Jump low, then glide in",
	"glider": "Jump steep, then glide on its skin",
	"hopper": "Its best event: the longest reach",
}

var race_types: Array[Dictionary] = []

var _event := "race"
var _group := 0
var _type := 0
var _from_above: Array[Racer] = []
var _from_side: Array[Jumper] = []
var _time := 0.0


func _ready() -> void:
	super()
	for i in AnimalData.GROUPS.size():
		var at := Vector2(LEFT + (i % COLUMNS) * (CARD.x + GAP), 136 + (i / COLUMNS) * (CARD.y + GAP))
		_buttons["animal%d" % i] = Rect2(at, CARD)
		var racer := Racer.new()
		racer.data = AnimalData.GROUPS[i]
		racer.kind = racer.data["move"]
		racer.art_scale = 1.75 if racer.kind == "fly" else 2.1    # wings are wide
		add_child(racer)
		racer.set_process(false)    # it stands on its card, it does not race
		_from_above.append(racer)
		var jumper := Jumper.new()
		jumper.data = AnimalData.GROUPS[i]
		jumper.unit = 43.0
		add_child(jumper)
		_from_side.append(jumper)
	_buttons["watch"] = Rect2(1290, 890, 226, 92)
	_buttons["start"] = Rect2(1532, 890, 308, 92)


## The last animal stays selected.
func open(event: String) -> void:
	_event = event
	for i in race_types.size():
		var button := "type%d" % i
		if event == "race":
			_buttons[button] = Rect2(LEFT + i * 238.0, 890, 226, 92)
		else:
			_buttons.erase(button)
	for i in _from_above.size():
		_from_above[i].visible = event == "race"
		_from_side[i].visible = event == "long_jump"
	show()


# ------------------------------------------------------------------ choosing

func _press(button: String, double: bool) -> void:
	if button.begins_with("animal"):
		_group = int(button.trim_prefix("animal"))
		if double:
			_start(_group)
	elif button.begins_with("type"):
		_type = int(button.trim_prefix("type"))
	elif button == "start":
		_start(_group)
	elif button == "watch":
		_start(-1)


func _start(group: int) -> void:
	hide()
	start_pressed.emit(_event, group, _type)


func _key(code: Key, held: bool) -> bool:
	var count := AnimalData.GROUPS.size()
	match code:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
			_group = code - KEY_1
		KEY_LEFT, KEY_A:
			_group = posmod(_group - 1, count)
		KEY_RIGHT, KEY_D:
			_group = posmod(_group + 1, count)
		KEY_UP, KEY_W, KEY_DOWN, KEY_S:
			_group = posmod(_group + COLUMNS, count)
		KEY_M:
			_type = (_type + 1) % race_types.size()
		KEY_0:
			if not held:
				_start(-1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not held:
				_start(_group)
		KEY_ESCAPE:
			if not held:
				hide()
				back_pressed.emit()
		_:
			return false
	return true


# ------------------------------------------------------------------ drawing

func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	for i in _from_above.size():
		var card := _corner() + _buttons["animal%d" % i].position
		if _event == "race":
			_pose_from_above(_from_above[i], card, i == _group, delta)
		else:
			_pose_from_side(_from_side[i], card, i == _group, delta)
	queue_redraw()


## The chosen animal moves on its card, the others stand still.
func _pose_from_above(racer: Racer, card: Vector2, chosen: bool, delta: float) -> void:
	racer.position = card + Vector2(132, 158)
	racer.mode = Racer.Mode.GLIDE if chosen and racer.kind == "glide" else Racer.Mode.GROUND
	racer.height = 0.0
	if chosen:
		racer.stride += delta * 6.0
		racer.distance += delta * 14.0
		if racer.kind == "hop":
			racer.height = maxf(0.0, sin(_time * 6.0)) * 0.35
	racer.queue_redraw()


func _pose_from_side(jumper: Jumper, card: Vector2, chosen: bool, delta: float) -> void:
	jumper.position = card + Vector2(132, 216)
	jumper.pose = Jumper.Pose.RUN if chosen else Jumper.Pose.STAND
	if chosen:
		jumper.stride += delta * 10.0
	jumper.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("14231f"))
	draw_set_transform(_corner())
	_text(Vector2(LEFT, 92), "Pick your animal", 54)
	_text(Vector2(1240, 92), "Race" if _event == "race" else "Long jump", 34, GOLD, 600, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in AnimalData.GROUPS.size():
		_draw_card(i)
	var keys := "Arrows or 1-8: animal    Enter: start    F11: window    Esc: back"
	if _event == "race":
		for i in race_types.size():
			_small_button("type%d" % i, race_types[i]["name"], "%d laps" % race_types[i]["laps"], i == _type)
		_start_button("Start race")
		keys = "Arrows or 1-8: animal    M: weather    Enter: start    F11: window    Esc: back"
	else:
		_text(Vector2(LEFT, 916), "Tap Space on the beat to run faster.", 23)
		_text(Vector2(LEFT, 948), "In slow motion, move the mouse to the yellow line, then click to jump.", 23)
		_text(Vector2(LEFT, 980), "No mouse? Hold Up to aim, then press Space. Your best of 3 jumps counts.", 23, SOFT)
		_start_button("Start jumping")
	_small_button("watch", "Watch the AI", "Press 0", false)
	_text(Vector2(LEFT, 1044), keys, 20, SOFT)
	draw_set_transform(Vector2.ZERO)


func _draw_card(i: int) -> void:
	var animal := AnimalData.GROUPS[i]
	var at := _buttons["animal%d" % i].position
	var chosen := i == _group
	_card("animal%d" % i, chosen)
	_text(at + Vector2(20, 44), animal["name"], 27, GOLD if chosen else TEXT)
	_text(at + Vector2(CARD.x - 60, 44), str(i + 1), 24, SOFT, 40, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(at + Vector2(20, 276), animal["group"], 20, SOFT)
	if _event == "race":
		# A patch of track for the animal to stand on.
		_rounded(Rect2(at + Vector2(18, 78), Vector2(228, 160)), RaceTrack.COL_TRACK if chosen else RaceTrack.COL_TRACK.darkened(0.25))
		_draw_bars(animal, at, chosen)
		_text(at + Vector2(20, 308), animal["about"], 20)
	else:
		_rounded(Rect2(at + Vector2(18, 70), Vector2(228, 168)), Color("9fd3e6") if chosen else Color("6f97a5"))
		draw_rect(Rect2(at + Vector2(18, 214), Vector2(228, 12)), Color("5f9a4c") if chosen else Color("4a7340"))
		_draw_jump_numbers(animal, at, chosen)
		_text(at + Vector2(20, 308), JUMP_ABOUT[animal["id"]], 20)


func _draw_bars(animal: Dictionary, at: Vector2, chosen: bool) -> void:
	for b in BARS.size():
		var y := 96.0 + b * 38.0
		_text(at + Vector2(262, y), BARS[b][0], 17, SOFT)
		var bar := Rect2(at + Vector2(262, y + 6), Vector2(143, 9))
		draw_rect(bar, Color(1, 1, 1, 0.1))
		bar.size.x *= _score(animal, BARS[b][1])
		draw_rect(bar, GOLD if chosen else SOFT)


func _draw_jump_numbers(animal: Dictionary, at: Vector2, chosen: bool) -> void:
	var rules := LongJumpRules.GROUPS[animal["id"]]
	var strong := GOLD if chosen else TEXT
	_text(at + Vector2(262, 96), "Longest jump", 17, SOFT)
	_text(at + Vector2(262, 132), "%s m" % String.num(rules["reach"], 1).trim_suffix(".0"), 32, strong)
	_text(at + Vector2(262, 172), "Best angle", 17, SOFT)
	_text(at + Vector2(262, 208), "%d°" % rules["angle"], 32, strong)
	var corner := at + Vector2(350, 212)
	draw_line(corner, corner + Vector2(50, 0), SOFT, 2.0, true)
	draw_line(corner, corner + Vector2.from_angle(-deg_to_rad(rules["angle"])) * 50.0, strong, 4.0, true)


## 0.2 for the lowest of the 8 animals, 1.0 for the highest.
func _score(animal: Dictionary, keys: Array) -> float:
	var value := _product(animal, keys)
	var low := value
	var high := value
	for other in AnimalData.GROUPS:
		low = minf(low, _product(other, keys))
		high = maxf(high, _product(other, keys))
	return remap(value, low, high, 0.2, 1.0) if high > low else 1.0


func _product(animal: Dictionary, keys: Array) -> float:
	var total := 1.0
	for key: String in keys:
		total *= float(animal[key])
	return total
