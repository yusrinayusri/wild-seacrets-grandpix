extends Control
## Everything drawn on top of the long jump: the score table, the beat bar,
## what to press now, the last jump and the final results.

const PANEL := Color(0.07, 0.08, 0.13, 0.82)
const TEXT := Color("f4f1ea")
const SOFT := Color("aeb0c4")
const GOLD := Color("ffd35c")
const GREEN := Color("5fd17a")
const RED := Color("f0705b")
const LANE_SPEED := 330.0        # pixels per second on the beat bar

var event: LongJumpEvent
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _text(at: Vector2, words: String, text_size: int, colour: Color = TEXT) -> void:
	draw_string(_font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, colour)


func _centred(x: float, y: float, words: String, text_size: int, colour: Color = TEXT) -> void:
	draw_string(_font, Vector2(x - 800, y), words, HORIZONTAL_ALIGNMENT_CENTER, 1600, text_size, colour)


func _right(x: float, y: float, words: String, text_size: int, colour: Color = TEXT) -> void:
	draw_string(_font, Vector2(x - 400, y), words, HORIZONTAL_ALIGNMENT_RIGHT, 400, text_size, colour)


func _metres(value: float) -> String:
	return "Foul" if value < 0.0 else "%.2f" % value


func _draw() -> void:
	if event == null or event.active_id == "":
		return
	if event.phase != LongJumpEvent.Phase.RESULTS:
		_draw_table()
	match event.phase:
		LongJumpEvent.Phase.READY:
			_draw_prompt("%s is ready" % event.animal()["name"], "Get ready" if event.watching() else "Press Space to run, then tap Space on every beat")
		LongJumpEvent.Phase.RUN:
			_draw_beat_bar()
		LongJumpEvent.Phase.AIM:
			_draw_aim_help()
		LongJumpEvent.Phase.FLY:
			var box := _message_box(110)
			draw_rect(box, PANEL)
			_centred(box.get_center().x, box.position.y + 78, "%.1f m" % maxf(event.feet().x / LongJumpEvent.METRE, 0.0), 62)
		LongJumpEvent.Phase.LANDED:
			_draw_jump_result()
		LongJumpEvent.Phase.RESULTS:
			_draw_results()
	draw_rect(Rect2(0, size.y - 40, size.x, 40), PANEL)
	var keys := "Space: run and tap    Mouse, or Up and Down: aim    Click or Space: jump    R: start again    F11: window    Esc: pick an animal"
	if event.watching():
		keys = "T: speed x%d    R: start again    F11: window    Esc: pick an animal" % event.time_scale
	_text(Vector2(20, size.y - 13), keys, 17, SOFT)


func _draw_table() -> void:
	var order := event.ranking()
	draw_rect(Rect2(17, 17, 590, 74 + 32 * order.size()), PANEL)
	_text(Vector2(34, 48), "Long jump", 22, GOLD)
	if not event.watching():
		_right(590, 48, "Jump %d of %d" % [mini(event.attempt + 1, event.attempts), event.attempts], 20)
	if event.attempts > 1:
		for a in event.attempts:
			_right(345 + a * 66, 76, "Jump %d" % (a + 1), 14, SOFT)
	_right(590, 76, "Best", 14, SOFT)
	for i in order.size():
		var id := order[i]
		var animal := AnimalData.get_group(id)
		var y := 104.0 + i * 32.0
		var mine := id == event.active_id
		if mine:
			draw_rect(Rect2(22, y - 22, 580, 31), Color(1, 1, 1, 0.12))
		_right(54, y, str(i + 1), 18, SOFT)
		Shapes.dot(self, Vector2(70, y - 6), 8.0, TEXT)
		Shapes.dot(self, Vector2(70, y - 6), 6.5, animal["color"])
		_text(Vector2(86, y), animal["name"], 18, GOLD if mine and not event.watching() else TEXT)
		var jumps: Array = event.marks[id]
		if event.attempts > 1:
			for a in jumps.size():
				_right(345 + a * 66, y, _metres(jumps[a]), 16, SOFT)
		_right(590, y, "%.2f m" % event.best_of(id) if event.best_of(id) > 0.0 else "-", 18, TEXT)


## Messages sit in the sky, to the right of the table, so they never cover the pit.
func _message_box(height: float) -> Rect2:
	return Rect2(size.x * 0.5 - 310, 36, 840, height)


func _draw_prompt(title: String, note: String) -> void:
	var box := _message_box(122)
	draw_rect(box, PANEL)
	_centred(box.get_center().x, box.position.y + 52, title, 32, GOLD)
	_centred(box.get_center().x, box.position.y + 93, note, 23)


## Beats slide in from the right. Tap when one is inside the green box.
func _draw_beat_bar() -> void:
	var run := event.run
	var box := Rect2(size.x * 0.5 - 480, size.y - 206, 960, 142)
	draw_rect(box, PANEL)
	var y := box.position.y + 92.0
	var hit := box.position.x + 240.0
	draw_line(Vector2(box.position.x + 24, y), Vector2(box.end.x - 24, y), SOFT.darkened(0.4), 4.0, true)
	var half := LongJumpRules.PERFECT * LANE_SPEED
	var since := run.time - run.word_time
	var flash := clampf(1.0 - since * 4.0, 0.0, 1.0)
	var perfect := run.word == "Perfect"
	draw_rect(Rect2(hit - half, y - 38, half * 2.0, 76), Color(GREEN, 0.3 + 0.5 * flash * float(perfect)))
	draw_line(Vector2(hit, y - 38), Vector2(hit, y + 38), GREEN, 3.0, true)
	var beat := maxi(2, int(run.time / LongJumpRules.BEAT) - 1)
	for i in 8:
		var x := hit + ((beat + i) * LongJumpRules.BEAT - run.time) * LANE_SPEED
		if x > box.position.x + 40.0 and x < box.end.x - 40.0:
			Shapes.dot(self, Vector2(x, y), 21.0, TEXT)
			Shapes.dot(self, Vector2(x, y), 16.0, Color("4a7fd6"))
	_text(box.position + Vector2(24, 36), "Speed", 18, SOFT)
	var bar := Rect2(box.position + Vector2(90, 21), Vector2(300, 17))
	draw_rect(bar, Color(1, 1, 1, 0.12))
	bar.size.x *= run.share
	draw_rect(bar, GOLD if run.share > 0.95 else GREEN)
	_text(box.position + Vector2(404, 37), "%d%%" % roundi(run.share * 100.0), 19)
	_right(box.end.x - 24, box.position.y + 37, "Jump in %.0f m" % maxf(-run.at - LongJumpRules.SLOW_FROM, 0.0), 19, SOFT)
	if run.word != "" and since < 0.45:
		var at := Vector2(box.position.x, box.position.y - 22)
		draw_string_outline(_font, at, run.word, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 46, 12, Color("1c1a22"))
		draw_string(_font, at, run.word, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 46, GREEN if perfect else RED)


func _draw_aim_help() -> void:
	_draw_slow_motion()
	var note := "Move the mouse until the white line is on the yellow line, then click."
	var title := "Choose your angle!"
	if LongJumpRules.angle_score(event.active_id, event.angle) >= 1.0:
		title = "Good angle!"
		note = "Click or press Space to jump."
	_draw_prompt(title, "" if event.watching() else note)
	var box := _message_box(122)
	draw_rect(Rect2(box.position.x + 20, box.end.y - 14, 800.0 * clampf(event.aim_left / LongJumpRules.AIM_TIME, 0.0, 1.0), 7), GOLD)


## Dark film bars and a label, so nobody misses that time has slowed down.
func _draw_slow_motion() -> void:
	var tall := 74.0 * clampf((LongJumpRules.AIM_TIME - event.aim_left) * 5.0, 0.0, 1.0)
	draw_rect(Rect2(0, size.y - 40 - tall, size.x, tall), Color(0.03, 0.03, 0.06, 0.9))
	if tall > 70.0:
		_centred(size.x * 0.5, size.y - 64, "SLOW MOTION   %.1f" % maxf(event.aim_left, 0.0), 32, GOLD)


func _draw_jump_result() -> void:
	var jump := event.last_jump
	var box := _message_box(186)
	var x := box.get_center().x
	var y := box.position.y
	draw_rect(box, PANEL)
	if jump["foul"]:
		_centred(x, y + 80, "Foul", 66, RED)
		_centred(x, y + 124, "No angle was chosen in time.", 22)
	else:
		_centred(x, y + 80, "%.2f m" % jump["metres"], 66, GOLD if jump["metres"] >= LongJumpRules.MARK else TEXT)
		var rules := LongJumpRules.GROUPS[event.active_id]
		var score := LongJumpRules.angle_score(event.active_id, jump["angle"])
		_centred(x, y + 124, "Run-up %d%%      Angle %d° (best %d°) %d%%" % [roundi(jump["run"] * 100.0), roundi(jump["angle"]), rules["angle"], roundi(score * 100.0)], 22)
	if not event.watching():
		var last := event.attempt + 1 >= event.attempts
		_centred(x, y + 162, "Press Space to see the results" if last else "Press Space for the next jump", 19, SOFT)


func _draw_results() -> void:
	var order := event.ranking()
	var box := Rect2(size.x * 0.5 - 380, size.y * 0.5 - 330, 760, 164 + 44 * order.size())
	draw_rect(box, Color(0.07, 0.08, 0.13, 0.95))
	_text(box.position + Vector2(36, 58), "Long jump results", 34, GOLD)
	for i in order.size():
		var id := order[i]
		var animal := AnimalData.get_group(id)
		var y := box.position.y + 108.0 + i * 44.0
		_text(Vector2(box.position.x + 36, y), str(i + 1), 24, SOFT)
		var mine := id == event.active_id and not event.watching()
		_text(Vector2(box.position.x + 80, y), animal["name"], 24, GOLD if mine else TEXT)
		_right(box.end.x - 36, y, "%.2f m" % event.best_of(id) if event.best_of(id) > 0.0 else "No mark", 24)
	_centred(size.x * 0.5, box.end.y - 28, "Enter: pick again    R: start again", 20, SOFT)
