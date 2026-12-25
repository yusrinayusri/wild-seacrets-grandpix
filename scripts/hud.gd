extends Control
## Everything drawn on top of the race: standings, map, weather, live physics
## numbers for one animal, countdown and results.

const UNIT := 1.2                # size of everything on the HUD
const PANEL := Color(0.07, 0.08, 0.13, 0.78)
const TEXT := Color("f4f1ea")
const SOFT := Color("aeb0c4")
const GOLD := Color("ffd35c")

var race: Node2D
var _font: Font
var _view := Vector2.ZERO        # screen size in units
var _map_box := Rect2()
var _map_area := Rect2()


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


# Drawing helpers. The layout below is written in units; UNIT makes everything
# bigger or smaller at once, and the text stays sharp.

func _text(at: Vector2, words: String, text_size: int = 15, colour: Color = TEXT) -> void:
	draw_string(_font, at * UNIT, words, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(text_size * UNIT), colour)


func _text_right(right: float, y: float, words: String, text_size: int = 15, colour: Color = TEXT) -> void:
	var wide := _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(text_size * UNIT)).x
	_text(Vector2(right - wide / UNIT, y), words, text_size, colour)


func _box(area: Rect2, colour: Color = PANEL) -> void:
	draw_rect(Rect2(area.position * UNIT, area.size * UNIT), colour)


func _dot(at: Vector2, radius: float, colour: Color) -> void:
	Shapes.dot(self, at * UNIT, radius * UNIT, colour)


func _ring(at: Vector2, radius: float, colour: Color, thick: float) -> void:
	draw_arc(at * UNIT, radius * UNIT, 0, TAU, 64, colour, thick * UNIT, true)


func _line(from: Vector2, to: Vector2, colour: Color, thick: float) -> void:
	draw_line(from * UNIT, to * UNIT, colour, thick * UNIT, true)


func _path(points: PackedVector2Array, colour: Color, thick: float) -> void:
	draw_polyline(Transform2D.IDENTITY.scaled(Vector2(UNIT, UNIT)) * points, colour, thick * UNIT, true)


func _draw() -> void:
	if race == null or race.racers.is_empty():
		return
	_view = size / UNIT
	var order: Array[Racer] = race.standings()
	_draw_rain()
	_draw_standings(order)
	if race.close_up:
		_draw_map(order)
		_draw_weather(Vector2(_map_box.position.x, _map_box.end.y + 8.0))
	else:
		_draw_weather(Vector2(14, 84 + 26 * order.size()))
	_draw_physics(race.focus)
	var foot := _view.y - 14.0
	_box(Rect2(0, _view.y - 34, _view.x, 34), PANEL)
	_text(Vector2(16, foot), _help_line(), 14, SOFT)
	if race.countdown > 0.0:
		_text(Vector2(_view.x * 0.5 - 24, _view.y * 0.42), str(ceili(race.countdown)), 90, GOLD)
	if race.all_finished():
		_draw_results(order)


func _help_line() -> String:
	var speed_and_view := "T: speed x%d    C: camera    G: track drawing    F11: window    Esc: pick an animal" % race.time_scale
	if race.player_group < 0:
		return "1-8: follow an animal    0: follow the leader    " + speed_and_view
	return "Arrows or WASD: drive    Shift: sprint    R: restart    " + speed_and_view


func _draw_rain() -> void:
	var rain: float = race.weather.rain
	if rain <= 0.05:
		return
	_box(Rect2(Vector2.ZERO, _view), Color(0.1, 0.15, 0.35, 0.16 * rain))
	var t := Time.get_ticks_msec() * 0.001
	for i in int(130 * rain):
		var x := fposmod(i * 137.5 + t * 60.0, _view.x)
		var y := fposmod(i * 71.3 + t * (900.0 + (i % 7) * 40.0), _view.y)
		_line(Vector2(x, y), Vector2(x - 3, y + 20), Color(0.8, 0.9, 1.0, 0.35), 1.5)


func _draw_standings(order: Array[Racer]) -> void:
	var box := Rect2(14, 14, 430, 62 + 26 * order.size())
	_box(box)
	var leader := order[0]
	_text(Vector2(28, 38), race.race_type["name"], 17, GOLD)
	_text_right(430, 38, "Lap %d / %d" % [mini(leader.lap + 1, race.laps), race.laps], 17)
	_text(Vector2(68, 60), "Animal", 12, SOFT)
	_text_right(330, 60, "Gap", 12, SOFT)
	_text_right(430, 60, "Last lap", 12, SOFT)
	for i in order.size():
		var r := order[i]
		var y := 82.0 + i * 26.0
		if r == race.focus:
			_box(Rect2(18, y - 18, 422, 25), Color(1, 1, 1, 0.12))
		_text_right(46, y, str(i + 1), 15, SOFT)
		_dot(Vector2(57, y - 5), 6.0, r.data["color"])
		_ring(Vector2(57, y - 5), 6.0, TEXT, 1.0)
		_text(Vector2(68, y), r.data["name"], 15, GOLD if r.player_controlled else TEXT)
		var gap := ""
		if i == 0:
			gap = "%.1fs" % (r.finish_time if r.finished else race.race_time)
		elif r.finished:
			gap = "+%.1fs" % (r.finish_time - leader.finish_time)
		else:
			gap = "+%.0f m" % maxf(leader.distance - r.distance, 0.0)
		_text_right(330, y, gap, 14, SOFT)
		_text_right(430, y, "%.2f" % r.last_lap if r.last_lap > 0.0 else "-", 14, SOFT)


func _draw_map(order: Array[Racer]) -> void:
	var track: RaceTrack = race.track
	_map_area = track.bounds()
	var wide := 330.0
	var tall := wide * _map_area.size.y / _map_area.size.x
	_map_box = Rect2(_view.x - wide - 14, 14, wide, tall)
	_box(_map_box)
	var line := PackedVector2Array()
	for k in range(0, track.pts.size(), 6):
		line.append(_on_map(track.pts[k]))
	line.append(line[0])
	_path(line, RaceTrack.COL_TRACK, 6.0)
	for k in range(0, track.pts.size(), 6):
		if track.puddle_depth[k] > 0.3:
			_dot(_on_map(track.pts[k]), 3.4, RaceTrack.COL_PUDDLE)
	for rope in track.ropes:
		var path := PackedVector2Array()
		for p: Vector2 in rope["pts"]:
			path.append(_on_map(p))
		_path(path, RaceTrack.COL_ROPE.lightened(0.3), 2.0)
	for post in track.posts:
		_dot(_on_map(post["pos"]), 2.0, RaceTrack.COL_POST)
	for i in range(order.size() - 1, -1, -1):
		var at := _on_map(order[i].pos)
		_dot(at, 6.0 if order[i] == race.focus else 4.5, TEXT)
		_dot(at, 4.5 if order[i] == race.focus else 3.4, order[i].data["color"])


func _on_map(p: Vector2) -> Vector2:
	return _map_box.position + (p - _map_area.position) * _map_box.size.x / _map_area.size.x


func _draw_weather(at: Vector2) -> void:
	var weather: Weather = race.weather
	var top := at.y
	var right := at.x + 330.0
	_box(Rect2(at, Vector2(330, 62)))
	var x := at.x + 14.0
	_text(Vector2(x, top + 24), weather.phase["name"], 16, GOLD)
	var next: String = weather.next_phase_name(race.race_share())
	var line := "Track %d%% wet" % roundi(weather.average_wetness() * 100.0)
	if next != "":
		line += "    Next: " + next
	_text(Vector2(x, top + 48), line, 13, SOFT)
	var centre := Vector2(right - 34, top + 24)
	var force := weather.wind.length()
	if force > 0.5:
		var way := weather.wind.normalized()
		var arm := way * (6.0 + force * 1.3)
		_line(centre - arm, centre + arm, TEXT, 3.0)
		_line(centre + arm, centre + arm - way.rotated(0.6) * 9.0, TEXT, 3.0)
		_line(centre + arm, centre + arm - way.rotated(-0.6) * 9.0, TEXT, 3.0)
	_text_right(right - 12, top + 54, "wind %.0f m/s" % force, 11, SOFT)


func _draw_physics(r: Racer) -> void:
	if r == null:
		return
	var box := Rect2(_view.x - 344, _view.y - 214, 330, 170)
	_box(box)
	var x := box.position.x + 14.0
	var y := box.position.y + 24.0
	_text(Vector2(x, y), r.data["name"], 16, GOLD)
	_text_right(box.end.x - 14, y, r.data["group"], 13, SOFT)
	_text(Vector2(x, y + 44), "%.0f" % (r.speed() * 3.6), 38)
	_text(Vector2(x + 74, y + 44), "km/h", 13, SOFT)
	_text(Vector2(x, y + 68), "On: " + r.surface_name(), 13, SOFT)
	_text(Vector2(x, y + 86), "Grip %.2f    Slide %d%%" % [r.grip_now(), roundi(r.slide * 100.0)], 13, SOFT)
	_text(Vector2(x, y + 104), "Height %.1f m    Slipstream %d%%" % [r.height, roundi(r.draft * 100.0)], 13, SOFT)
	_text(Vector2(x, y + 130), "Stamina", 13, SOFT)
	var bar := Rect2(x + 60, y + 119, 236, 13)
	_box(bar, Color(1, 1, 1, 0.12))
	bar.size.x *= r.stamina
	_box(bar, Color("5fd17a") if r.stamina > 0.35 else Color("f08a4b"))
	# Friction circle: the dot shows push, braking and cornering force. At the
	# ring the animal is using all of its grip.
	var centre := Vector2(box.end.x - 58, y + 52)
	_ring(centre, 38.0, SOFT, 1.5)
	_line(centre - Vector2(38, 0), centre + Vector2(38, 0), Color(1, 1, 1, 0.15), 1.0)
	_line(centre - Vector2(0, 38), centre + Vector2(0, 38), Color(1, 1, 1, 0.15), 1.0)
	var limit := maxf(r.grip_now() * Racer.G, 0.1)
	var dot := Vector2(r.force_side, -r.force_long) / limit
	_dot(centre + dot.limit_length(1.0) * 38.0, 5.0, Color("f0584b") if r.slide > 0.1 else GOLD)


func _draw_results(order: Array[Racer]) -> void:
	var box := Rect2(_view.x * 0.5 - 260, _view.y * 0.5 - 170, 520, 96 + 30 * order.size())
	_box(box, Color(0.07, 0.08, 0.13, 0.94))
	_text(box.position + Vector2(24, 40), "Results", 26, GOLD)
	_text_right(box.end.x - 24, box.position.y + 38, "Enter: next race    R: same race again", 14, SOFT)
	for i in order.size():
		var r := order[i]
		var y := box.position.y + 78.0 + i * 30.0
		_text(Vector2(box.position.x + 24, y), "%d" % (i + 1), 18, SOFT)
		_text(Vector2(box.position.x + 56, y), r.data["name"], 18, GOLD if r.player_controlled else TEXT)
		_text_right(box.position.x + 380, y, "%.2f s" % r.finish_time, 17)
		_text_right(box.end.x - 24, y, "best %.2f" % r.best_lap, 14, SOFT)
