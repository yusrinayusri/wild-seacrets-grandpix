class_name AnimalArt
extends RefCounted
## Placeholder top-down drawings of the 8 animals, made of simple shapes.
## Swap these for the real Krita sprites later: replace draw_racer() with an
## AnimatedSprite2D and keep the same facing (the animal looks along +x).

const INK := Color("1c1a22")

# Pixels per body unit, and outline width. Set again for every animal drawn.
static var unit := 20.0
static var outline := 2.4


static func draw_racer(r: Racer) -> void:
	unit = AnimalData.BODY_RADIUS * RaceTrack.PX * 1.15 * r.art_scale
	outline = unit * 0.12
	var lift := 1.0 + clampf(r.height, 0.0, 6.0) * 0.06
	var face := r.heading
	# Shadow slides away from the body as the animal gets higher.
	r.draw_set_transform(Vector2(0.25, 0.45) * r.height * RaceTrack.PX * r.art_scale + Vector2(0.2, 0.4) * unit, face, Vector2(1.3, 0.75))
	Shapes.dot(r, Vector2.ZERO, unit, Color(0, 0, 0, 0.25))
	if r.player_controlled:
		r.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		r.draw_arc(Vector2.ZERO, unit * 2.0, 0, TAU, 64, Color(1, 1, 1, 0.9), unit * 0.16, true)
	_draw_ground_effects(r)
	# Lean into the turn: the body gets a little narrower.
	var lean := 1.0 - clampf(absf(r.force_side) / 30.0, 0.0, 0.25)
	r.draw_set_transform(Vector2.ZERO, face, Vector2(lift, lift * lean))
	var step := sin(r.stride * 1.6)
	match r.data["id"]:
		"agile_land": _leopard(r, step)
		"heavy_land": _tapir(r, step)
		"primate": _siamang(r, step)
		"crawling_bug": _beetle(r, step)
		"fish": _betta(r)
		"flyer": _hornbill(r)
		"glider": _colugo(r, step)
		"hopper": _frog(r)
	r.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_ground_effects(r: Racer) -> void:
	if r.airborne() or r.speed() < 4.0:
		return
	var back := -Vector2.from_angle(r.heading) * unit * 1.5
	r.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var t := r.stride * 2.0
	if r.water_depth() > 0.1:
		for i in 6:
			var p := back + Vector2.from_angle(t + i * 1.7) * unit * (0.6 + 0.12 * i)
			Shapes.dot(r, p, unit * (0.3 - i * 0.03), Color(0.85, 0.95, 1.0, 0.8))
	elif r.slide > 0.1 or r.off_track():
		for i in 4:
			var p := back + Vector2.from_angle(t + i * 2.1) * unit * (0.4 + 0.2 * i)
			Shapes.dot(r, p, unit * (0.4 + i * 0.1), Color(0.9, 0.85, 0.7, 0.3))


# ------------------------------------------------------------------ shape helpers, in body units

static func _oval(c: CanvasItem, at: Vector2, rx: float, ry: float, colour: Color, ink: bool = true, turn: float = 0.0) -> void:
	var points := PackedVector2Array()
	for i in 36:
		var a := TAU * i / 36.0
		points.append((at + Vector2(cos(a) * rx, sin(a) * ry).rotated(turn)) * unit)
	if not ink:
		if colour.a < 1.0:
			c.draw_colored_polygon(points, colour)
		else:
			Shapes.polygon(c, points, colour)
		return
	c.draw_colored_polygon(points, colour)
	points.append(points[0])
	c.draw_polyline(points, INK, outline, true)


static func _shape(c: CanvasItem, units: Array, colour: Color) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in units:
		points.append(p * unit)
	c.draw_colored_polygon(points, colour)
	points.append(points[0])
	c.draw_polyline(points, INK, outline, true)


static func _limb(c: CanvasItem, from: Vector2, to: Vector2, thick: float, colour: Color) -> void:
	c.draw_line(from * unit, to * unit, INK, thick * unit + outline * 2.0, true)
	c.draw_line(from * unit, to * unit, colour, thick * unit, true)
	Shapes.dot(c, to * unit, thick * unit * 0.5 + outline, INK)
	Shapes.dot(c, to * unit, thick * unit * 0.5, colour)


static func _eyes(c: CanvasItem, x: float, y: float, size: float) -> void:
	for side: float in [-1.0, 1.0]:
		Shapes.dot(c, Vector2(x, y * side) * unit, size * unit, Color.WHITE)
		Shapes.dot(c, Vector2(x + size * 0.35, y * side) * unit, size * unit * 0.55, INK)


static func _four_legs(c: CanvasItem, step: float, reach: float, front: float, back: float, wide: float, thick: float, colour: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var swing := step * reach * side
		_limb(c, Vector2(front, wide * 0.6 * side), Vector2(front + 0.25 + swing, wide * side), thick, colour)
		_limb(c, Vector2(back, wide * 0.6 * side), Vector2(back - 0.1 - swing, wide * side), thick, colour)


static func _tail(c: CanvasItem, from: float, size: float, thick: float, colour: Color, wave: float) -> void:
	var curve := PackedVector2Array()
	for i in 8:
		var f := i / 7.0
		curve.append(Vector2(from - size * f, sin(wave - f * 3.0) * 0.28 * f) * unit)
	c.draw_polyline(curve, INK, thick * unit + outline * 2.0, true)
	c.draw_polyline(curve, colour, thick * unit, true)


# ------------------------------------------------------------------ the 8 animals

static func _leopard(r: Racer, step: float) -> void:
	var fur: Color = r.data["color"]
	_tail(r, -1.0, 1.5, 0.2, fur.darkened(0.1), r.stride * 0.8)
	_four_legs(r, step, 0.45, 0.65, -0.7, 0.62, 0.24, fur)
	_oval(r, Vector2(-0.05, 0), 1.2, 0.52, fur)
	for spot: Vector2 in [Vector2(-0.8, 0.12), Vector2(-0.45, -0.22), Vector2(-0.3, 0.24), Vector2(0.05, -0.05), Vector2(0.35, 0.24), Vector2(0.4, -0.24)]:
		_oval(r, spot, 0.19, 0.13, fur.darkened(0.45), false)
		_oval(r, spot, 0.1, 0.06, fur.darkened(0.12), false)
	for side: float in [-1.0, 1.0]:
		_oval(r, Vector2(1.02, 0.36 * side), 0.15, 0.13, fur.darkened(0.3))
	_oval(r, Vector2(1.22, 0), 0.42, 0.4, fur)
	_oval(r, Vector2(1.5, 0), 0.16, 0.2, Color("f6e6c4"), false)
	_eyes(r, 1.3, 0.19, 0.09)


static func _tapir(r: Racer, step: float) -> void:
	var dark: Color = r.data["color"]
	_four_legs(r, step, 0.3, 0.7, -0.75, 0.72, 0.32, dark)
	_oval(r, Vector2(-0.05, 0), 1.3, 0.72, dark)
	_oval(r, Vector2(-0.4, 0), 0.72, 0.68, Color("eceaf0"), false)
	for side: float in [-1.0, 1.0]:
		_oval(r, Vector2(1.05, 0.36 * side), 0.17, 0.12, Color("eceaf0"))
	_oval(r, Vector2(1.3, 0), 0.45, 0.38, dark)
	_oval(r, Vector2(1.75, 0), 0.24, 0.15, dark.lightened(0.15))
	_eyes(r, 1.42, 0.2, 0.08)


static func _siamang(r: Racer, step: float) -> void:
	var fur: Color = r.data["color"]
	if r.mode == Racer.Mode.SWING:
		var reach := cos(r._rope_s * 0.21)
		_limb(r, Vector2(0.3, 0.4), Vector2(0.9 + reach * 0.9, 0.1), 0.2, fur)
		_limb(r, Vector2(0.3, -0.4), Vector2(0.9 - reach * 0.9, -0.1), 0.2, fur)
		_limb(r, Vector2(-0.6, 0.25), Vector2(-1.5, 0.3), 0.2, fur)
		_limb(r, Vector2(-0.6, -0.25), Vector2(-1.4, -0.3), 0.2, fur)
	else:
		_limb(r, Vector2(0.3, 0.45), Vector2(0.75 + step * 0.55, 1.05), 0.2, fur)
		_limb(r, Vector2(0.3, -0.45), Vector2(0.75 - step * 0.55, -1.05), 0.2, fur)
		_limb(r, Vector2(-0.5, 0.3), Vector2(-0.8 - step * 0.4, 0.65), 0.22, fur)
		_limb(r, Vector2(-0.5, -0.3), Vector2(-0.8 + step * 0.4, -0.65), 0.22, fur)
	_oval(r, Vector2(-0.1, 0), 0.85, 0.56, fur.lightened(0.08))
	_oval(r, Vector2(1.05, 0), 0.24, 0.3, Color("b89a90"))
	_oval(r, Vector2(0.78, 0), 0.42, 0.42, fur.lightened(0.05))
	_oval(r, Vector2(0.95, 0), 0.2, 0.28, Color("7a635c"), false)
	_eyes(r, 0.98, 0.15, 0.09)


static func _beetle(r: Racer, step: float) -> void:
	var shell: Color = r.data["color"]
	for side: float in [-1.0, 1.0]:
		var i := 0
		for x: float in [0.5, 0.0, -0.5]:
			var swing := step * 0.25 * side * (1.0 if i % 2 == 0 else -1.0)
			_limb(r, Vector2(x, 0.4 * side), Vector2(x * 1.7 + swing, 1.1 * side), 0.1, INK.lightened(0.15))
			i += 1
	for side: float in [-1.0, 1.0]:
		var horn := PackedVector2Array([Vector2(0.75, 0.38 * side) * unit, Vector2(1.35, 0.52 * side) * unit, Vector2(1.85, 0.26 * side) * unit])
		r.draw_polyline(horn, INK, unit * 0.5, true)
		r.draw_polyline(horn, shell.lightened(0.1), unit * 0.26, true)
	_limb(r, Vector2(0.9, 0), Vector2(1.75, 0), 0.12, shell.lightened(0.1))
	_oval(r, Vector2(-0.3, 0), 0.95, 0.7, shell)
	_oval(r, Vector2(0.62, 0), 0.42, 0.56, shell.darkened(0.25))
	r.draw_line(Vector2(0.25, 0) * unit, Vector2(-1.2, 0) * unit, INK, outline, true)
	_oval(r, Vector2(-0.35, -0.32), 0.45, 0.1, Color(1, 1, 1, 0.25), false)
	_eyes(r, 0.92, 0.3, 0.08)


static func _betta(r: Racer) -> void:
	var skin: Color = r.data["color"]
	var wave := sin(r.distance * 0.9) * 0.3
	var fin := Color("e0476b")
	_shape(r, [Vector2(-0.7, 0.12), Vector2(-1.4, 0.75 + wave), Vector2(-2.1, 0.45 + wave), Vector2(-1.8, wave), Vector2(-2.1, -0.45 + wave), Vector2(-1.4, -0.75 + wave), Vector2(-0.7, -0.12)], fin)
	for side: float in [-1.0, 1.0]:
		_shape(r, [Vector2(0.45, 0.35 * side), Vector2(0.1, (0.95 + wave * side * 0.5) * side), Vector2(-0.35, 0.8 * side), Vector2(-0.1, 0.35 * side)], fin.lightened(0.15))
	_oval(r, Vector2(0, 0), 1.0, 0.45, skin)
	_shape(r, [Vector2(0.4, 0.05), Vector2(-0.6, 0.12 + wave * 0.4), Vector2(-0.8, -0.05 + wave * 0.4), Vector2(0.4, -0.05)], fin)
	_eyes(r, 0.72, 0.24, 0.1)
	# The Aqua Suit helmet: a bubble of water.
	_oval(r, Vector2(0.65, 0), 0.68, 0.62, Color(0.6, 0.88, 1.0, 0.35))
	_oval(r, Vector2(0.85, -0.28), 0.16, 0.08, Color(1, 1, 1, 0.8), false, 0.5)


static func _hornbill(r: Racer) -> void:
	var feather: Color = r.data["color"]
	var flap := 0.8 + 0.25 * sin(r.distance * 0.5)
	_shape(r, [Vector2(-0.7, 0.2), Vector2(-1.75, 0.4), Vector2(-1.9, 0), Vector2(-1.75, -0.4), Vector2(-0.7, -0.2)], Color("f3efe6"))
	_shape(r, [Vector2(-1.35, 0.33), Vector2(-1.6, 0.37), Vector2(-1.65, 0), Vector2(-1.6, -0.37), Vector2(-1.35, -0.33), Vector2(-1.4, 0)], feather)
	for side: float in [-1.0, 1.0]:
		_shape(r, [Vector2(0.55, 0.25 * side), Vector2(0.5, 1.3 * flap * side), Vector2(0.1, 2.0 * flap * side), Vector2(-0.45, 1.7 * flap * side), Vector2(-0.6, 0.8 * flap * side), Vector2(-0.5, 0.25 * side)], feather)
	_oval(r, Vector2(0, 0), 0.85, 0.4, feather.lightened(0.06))
	_oval(r, Vector2(0.9, 0), 0.32, 0.29, feather)
	_shape(r, [Vector2(1.1, 0.17), Vector2(2.0, 0.03), Vector2(2.0, -0.03), Vector2(1.1, -0.17)], Color("f7c948"))
	_shape(r, [Vector2(0.9, 0.11), Vector2(1.45, 0.12), Vector2(1.62, 0), Vector2(1.45, -0.12), Vector2(0.9, -0.11)], Color("e8642c"))
	_eyes(r, 1.0, 0.22, 0.08)


static func _colugo(r: Racer, step: float) -> void:
	var fur: Color = r.data["color"]
	var spread := 1.35 if r.mode == Racer.Mode.GLIDE else 0.75
	var skin := fur.lightened(0.2)
	_shape(r, [
		Vector2(0.6, 0.2), Vector2(0.95, spread), Vector2(0.0, spread * 0.82), Vector2(-0.95, spread * 0.95),
		Vector2(-1.65, 0), Vector2(-0.95, -spread * 0.95), Vector2(0.0, -spread * 0.82), Vector2(0.95, -spread), Vector2(0.6, -0.2)], skin)
	if r.mode != Racer.Mode.GLIDE:
		_four_legs(r, step, 0.3, 0.55, -0.6, 0.72, 0.18, fur)
	_oval(r, Vector2(-0.15, 0), 0.9, 0.36, fur)
	for spot: Vector2 in [Vector2(-0.5, 0.1), Vector2(-0.1, -0.12), Vector2(0.2, 0.12)]:
		_oval(r, spot, 0.1, 0.07, Color("e9dfce"), false)
	_oval(r, Vector2(0.92, 0), 0.36, 0.3, fur.lightened(0.05))
	_eyes(r, 1.02, 0.2, 0.12)


static func _frog(r: Racer) -> void:
	var skin: Color = r.data["color"]
	var kick := clampf(r.height * 5.0, 0.0, 1.0)
	for side: float in [-1.0, 1.0]:
		var knee := Vector2(lerpf(-0.35, -1.0, kick), lerpf(0.95, 0.6, kick) * side)
		_limb(r, Vector2(-0.6, 0.35 * side), knee, 0.28, skin.darkened(0.15))
		_limb(r, knee, Vector2(lerpf(-0.95, -1.8, kick), lerpf(0.85, 0.5, kick) * side), 0.18, skin.darkened(0.15))
		_limb(r, Vector2(0.45, 0.45 * side), Vector2(lerpf(0.75, 1.1, kick), 0.8 * side), 0.18, skin.darkened(0.1))
	_oval(r, Vector2(-0.1, 0), 0.92, 0.66, skin)
	_shape(r, [Vector2(0.3, 0.6), Vector2(1.0, 0.72), Vector2(0.95, 0.35), Vector2(1.42, 0), Vector2(0.95, -0.35), Vector2(1.0, -0.72), Vector2(0.3, -0.6)], skin.lightened(0.1))
	r.draw_line(Vector2(0.4, 0) * unit, Vector2(-0.9, 0) * unit, skin.darkened(0.4), outline, true)
	_eyes(r, 0.88, 0.4, 0.1)
