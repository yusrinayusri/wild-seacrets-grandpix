extends Node2D
## The long jump scenery: kampung background, runway, board, sand pit, metre
## marks, the watching animals, the flags, the splash of sand and the aim dial.

const SKY_TOP := Color("7cc4e4")
const SKY_LOW := Color("d9f0ea")
const GRASS := Color("6aa84f")
const RUNWAY := Color("c9825a")
const SAND := Color("c6bde4")     # lilac, as in the drawing
const SAND_DARK := Color("9c90c8")
const INK := Color("1c1a22")
const GOLD := Color("ffd35c")
const PIT := 15.0                 # metres of sand

var event: LongJumpEvent

var _layers: Array[Node2D] = []   # far to near
var _front: Node2D
var _crowd: Array[Jumper] = []
var _grains: Array[Dictionary] = []
var _trail := PackedVector2Array()
var _shadow: Node2D
var _cheer := 0.0
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	var sky := CanvasLayer.new()
	sky.layer = -10
	add_child(sky)
	var backdrop := Control.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.draw.connect(_draw_sky.bind(backdrop))
	for painter: Callable in [_draw_hills, _draw_kampung, _draw_ground]:
		var layer := Node2D.new()
		layer.draw.connect(painter.bind(layer))
		add_child(layer)
		_layers.append(layer)
	for i in AnimalData.GROUPS.size():
		var fan := Jumper.new()
		fan.data = AnimalData.GROUPS[i]
		fan.unit = 27.0
		fan.position = Vector2((1.6 + i * 1.75) * LongJumpEvent.METRE, -20)
		add_child(fan)
		_crowd.append(fan)
	_shadow = Node2D.new()
	_shadow.draw.connect(_draw_shadow)
	add_child(_shadow)
	_front = Node2D.new()
	_front.z_index = 6
	_front.draw.connect(_draw_front)
	add_child(_front)


## Redraws the flags and hides the jumping animal from the crowd.
func refresh() -> void:
	for fan in _crowd:
		fan.visible = fan.data["id"] != event.active_id
	_layers[2].queue_redraw()


## Far layers move slower than the camera, which gives depth.
func follow(camera_x: float) -> void:
	_layers[0].position.x = camera_x * 0.88
	_layers[1].position.x = camera_x * 0.6


func splash(metres: float) -> void:
	_cheer = 1.6
	for i in 44:
		var way := Vector2.from_angle(randf_range(-PI * 0.95, -PI * 0.05))
		_grains.append({"at": Vector2(metres * LongJumpEvent.METRE + randf_range(-40, 60), 0), "vel": way * randf_range(120, 460), "size": randf_range(3, 8), "life": 1.0, "colour": SAND_DARK.lightened(0.15)})


## Little clouds from the runway, kicked up behind the feet.
func dust(x: float, count: int) -> void:
	for i in count:
		_grains.append({"at": Vector2(x + randf_range(-30, 10), randf_range(-4, 4)), "vel": Vector2(randf_range(-170, -20), randf_range(-190, -40)), "size": randf_range(3, 7), "life": 0.8, "colour": RUNWAY.lightened(0.3)})


func start_trail() -> void:
	_trail.clear()


func _process(real_delta: float) -> void:
	var delta := real_delta * event.world_speed()
	if event.phase == LongJumpEvent.Phase.FLY:
		_trail.append(event.feet() + Vector2(0, -44))
	elif event.phase == LongJumpEvent.Phase.READY:
		_trail.clear()
	_shadow.queue_redraw()
	for grain in _grains:
		grain["vel"].y += 1100.0 * delta
		grain["at"] += grain["vel"] * delta
		grain["life"] -= delta * 1.5
	_grains = _grains.filter(func(g: Dictionary) -> bool: return g["life"] > 0.0 and g["at"].y < 40.0)
	_cheer = maxf(0.0, _cheer - delta)
	for i in _crowd.size():
		_crowd[i].position.y = -20.0 - absf(sin(_cheer * 9.0 + i)) * 26.0 * minf(_cheer, 1.0)
		_crowd[i].queue_redraw()
	_front.queue_redraw()


# ------------------------------------------------------------------ background

func _draw_sky(on: Control) -> void:
	var s := on.size
	on.draw_polygon([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)], [SKY_TOP, SKY_TOP, SKY_LOW, SKY_LOW])
	Shapes.dot(on, Vector2(s.x * 0.8, 190), 80, Color("fff1b8"))
	for cloud: Vector3 in [Vector3(0.16, 210, 1.0), Vector3(0.46, 120, 0.8), Vector3(0.64, 300, 1.2), Vector3(0.94, 380, 0.9)]:
		var at := Vector2(cloud.x * s.x, cloud.y)
		for puff: Vector3 in [Vector3(-60, 8, 34), Vector3(-18, -10, 48), Vector3(34, -2, 42), Vector3(76, 12, 28)]:
			Shapes.dot(on, at + Vector2(puff.x, puff.y) * cloud.z, puff.z * cloud.z, Color.WHITE)


func _draw_hills(on: Node2D) -> void:
	for ridge in 2:
		var line := PackedVector2Array([Vector2(-3000, 200)])
		for i in 81:
			var x := -3000.0 + i * 75.0
			line.append(Vector2(x, -210.0 + ridge * 80.0 - sin(x * 0.0031 + ridge * 2.0) * 70.0 - sin(x * 0.0083 + ridge) * 26.0))
		line.append(Vector2(3000, 200))
		Shapes.polygon(on, line, [Color("8fc3a8"), Color("74b08a")][ridge])


func _draw_kampung(on: Node2D) -> void:
	on.draw_rect(Rect2(-5000, -70, 10000, 300), Color("83ba62"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 15:
		var x := -3300.0 + i * 460.0 + rng.randf_range(-70, 70)
		if i % 3 == 1:
			_draw_house(on, Vector2(x, -58))
		else:
			_draw_palm(on, Vector2(x, -52), rng.randf_range(220, 330), rng.randf_range(-40, 40))
			_draw_palm(on, Vector2(x + 95, -48), rng.randf_range(170, 240), rng.randf_range(-40, 40))


func _draw_palm(on: Node2D, foot: Vector2, tall: float, lean: float) -> void:
	var top := foot + Vector2(lean, -tall)
	on.draw_polyline(PackedVector2Array([foot, foot.lerp(top, 0.5) + Vector2(-lean * 0.25, 0), top]), Color("8a6a48"), 15.0, true)
	for i in 8:
		var a := -PI + i * PI / 7.0
		var mid := top + Vector2(cos(a) * 62.0, sin(a) * 42.0 - 8.0)
		var tip := top + Vector2(cos(a) * 112.0, sin(a) * 44.0 + 34.0)
		Shapes.polygon(on, PackedVector2Array([top, mid + Vector2(0, -9), tip, mid + Vector2(0, 11)]), Color("4c9143").darkened(0.08 * (i % 3)))
	for i in 3:
		Shapes.dot(on, top + Vector2(-9 + i * 9, 7), 7.0, Color("7a5a3a"))


## A wooden house on stilts.
func _draw_house(on: Node2D, foot: Vector2) -> void:
	for x: float in [-95.0, -32.0, 32.0, 95.0]:
		on.draw_line(foot + Vector2(x, 0), foot + Vector2(x, -52), Color("6b4a30"), 9.0, true)
	on.draw_rect(Rect2(foot + Vector2(-112, -148), Vector2(224, 98)), Color("b9814f"))
	for y: float in [-122.0, -98.0, -74.0]:
		on.draw_line(foot + Vector2(-112, y), foot + Vector2(112, y), Color("a06d40"), 2.5, true)
	for x: float in [-78.0, 40.0]:
		on.draw_rect(Rect2(foot + Vector2(x, -126), Vector2(38, 42)), Color("5a3b26"))
	on.draw_rect(Rect2(foot + Vector2(-18, -128), Vector2(36, 78)), Color("6b4a30"))
	Shapes.polygon(on, PackedVector2Array([foot + Vector2(-142, -142), foot + Vector2(-84, -226), foot + Vector2(84, -226), foot + Vector2(142, -142)]), Color("8f4a3a"))


# ------------------------------------------------------------------ runway and pit

func _draw_ground(on: Node2D) -> void:
	var m := LongJumpEvent.METRE
	on.draw_rect(Rect2(-70 * m, -24, 140 * m, 700), GRASS)
	on.draw_rect(Rect2(-70 * m, 74, 140 * m, 700), GRASS.darkened(0.12))
	# Runway, board and sand, seen slightly from above.
	on.draw_rect(Rect2(-(LongJumpRules.RUNWAY + 4.0) * m, -14, (LongJumpRules.RUNWAY + 4.0) * m, 62), RUNWAY)
	for x in range(-int(LongJumpRules.RUNWAY), 0, 4):
		on.draw_rect(Rect2(x * m, 15, 1.6 * m, 4), Color(1, 1, 1, 0.5))
	on.draw_rect(Rect2(0, -14, PIT * m, 62), SAND)
	on.draw_rect(Rect2(0, 48, PIT * m, 14), SAND_DARK)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 150:
		Shapes.dot(on, Vector2(rng.randf() * PIT * m, rng.randf_range(-8, 44)), rng.randf_range(1.5, 3.0), SAND_DARK)
	on.draw_rect(Rect2(-0.24 * m, -14, 0.24 * m, 62), Color.WHITE)
	for metre in range(1, int(PIT) + 1):
		var x := metre * m
		var goal := metre == int(LongJumpRules.MARK)
		on.draw_line(Vector2(x, -14), Vector2(x, 62), GOLD if goal else SAND_DARK, 7.0 if goal else 2.5, true)
		_label(on, Vector2(x, 100 if not goal else 104), "%d m" % metre, 30 if goal else 21, GOLD if goal else Color.WHITE)
	_draw_marks(on, m)


## One flag for each animal's best jump, in its own colour.
func _draw_marks(on: Node2D, m: float) -> void:
	for id in event.marks:
		var best := event.best_of(id)
		if best <= 0.0:
			continue
		var mine := id == event.active_id
		var foot := Vector2(best * m, 48)
		var tall := 74.0 if mine else 46.0
		on.draw_line(foot, foot - Vector2(0, tall), INK, 4.0, true)
		var colour: Color = AnimalData.get_group(id)["color"]
		var flag := PackedVector2Array([foot - Vector2(0, tall), foot + Vector2(34, -tall + 11), foot + Vector2(0, -tall + 23)])
		on.draw_colored_polygon(flag, colour)
		flag.append(flag[0])
		on.draw_polyline(flag, GOLD if mine and not event.watching() else INK, 3.0, true)


func _label(on: Node2D, at: Vector2, words: String, text_size: int, colour: Color) -> void:
	on.draw_string_outline(_font, at - Vector2(60, 0), words, HORIZONTAL_ALIGNMENT_CENTER, 120, text_size, 8, INK)
	on.draw_string(_font, at - Vector2(60, 0), words, HORIZONTAL_ALIGNMENT_CENTER, 120, text_size, colour)


# ------------------------------------------------------------------ in front of the animals

func _draw_front() -> void:
	for grain in _grains:
		Shapes.dot(_front, grain["at"], grain["size"], grain["colour"])
	if event.phase == LongJumpEvent.Phase.AIM:
		_draw_dial()


## A shadow on the ground shows how high the animal is.
func _draw_shadow() -> void:
	var at := event.feet()
	if event.phase == LongJumpEvent.Phase.AIM:
		# Dims everything behind the animal while time is slow.
		_shadow.draw_rect(Rect2(at - Vector2(4000, 3000), Vector2(8000, 6000)), Color(0.05, 0.08, 0.25, 0.3))
	var small := clampf(1.0 + at.y / 420.0, 0.35, 1.0)
	var points := PackedVector2Array()
	for i in 32:
		points.append(Vector2(at.x, 6) + Vector2.from_angle(TAU * i / 32.0) * Vector2(74, 11) * small)
	_shadow.draw_colored_polygon(points, Color(0.1, 0.08, 0.2, 0.32 * small))
	# Dots along the way it came, evenly spaced.
	var since := 0.0
	for i in range(1, _trail.size()):
		since += _trail[i].distance_to(_trail[i - 1])
		if since > 34.0:
			since = 0.0
			Shapes.dot(_shadow, _trail[i], 5.0, Color(1, 1, 1, 0.75))


## The aim dial: the yellow line is the best angle, the white one is yours.
func _draw_dial() -> void:
	var from := event.feet() + Vector2(0, -48)
	var best := deg_to_rad(LongJumpRules.GROUPS[event.active_id]["angle"])
	var free := deg_to_rad(LongJumpRules.ANGLE_FREE)
	var long := 330.0
	var wedge := PackedVector2Array([from])
	for i in 9:
		wedge.append(from + Vector2.from_angle(-best - free + free * 2.0 * i / 8.0) * long)
	_front.draw_colored_polygon(wedge, Color(1.0, 0.83, 0.36, 0.35))
	_front.draw_arc(from, long, -PI * 0.5, 0.0, 48, Color(1, 1, 1, 0.8), 4.0, true)
	for degrees in range(0, 91, 10):
		var way := Vector2.from_angle(-deg_to_rad(degrees))
		_front.draw_line(from + way * (long - 14.0), from + way * long, Color.WHITE, 3.0, true)
	var goal := Vector2.from_angle(-best)
	_front.draw_line(from, from + goal * (long + 20.0), INK, 11.0, true)
	_front.draw_line(from, from + goal * (long + 20.0), GOLD, 6.0, true)
	var mine := Vector2.from_angle(-deg_to_rad(event.angle))
	_front.draw_line(from, from + mine * (long - 26.0), INK, 13.0, true)
	_front.draw_line(from, from + mine * (long - 26.0), Color.WHITE, 8.0, true)
	Shapes.dot(_front, from + event.pointer, 13.0, INK)
	Shapes.dot(_front, from + event.pointer, 9.0, Color.WHITE)
	_label(_front, from + goal * (long + 62.0) + Vector2(0, 8), "%d°" % roundi(rad_to_deg(best)), 28, GOLD)
	_label(_front, from + mine * (long * 0.55) + Vector2(0, 40), "%d°" % roundi(event.angle), 26, Color.WHITE)
