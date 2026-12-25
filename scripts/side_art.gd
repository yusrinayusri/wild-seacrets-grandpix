class_name SideArt
extends RefCounted
## Placeholder side-view drawings of the 8 animals. Swap these for the real
## Krita sprites later. Feet are at y = 0 and up is negative y, in body units.

const INK := Color("1c1a22")

static var u := 48.0             # pixels per body unit, set for every animal drawn
static var edge := 4.0           # outline width


static func draw_jumper(j: Jumper) -> void:
	u = j.unit
	edge = u * 0.075
	# Tilt around the middle of the body, not around the feet.
	var middle := Vector2(0, -1.0) * u
	var turn := Transform2D(j.tilt, middle - middle.rotated(j.tilt))
	j.draw_set_transform_matrix(Transform2D(0.0, Vector2(lerpf(1.0, 1.0 / j.squash, 0.45), j.squash), 0.0, Vector2.ZERO) * turn)
	match j.data["id"]:
		"agile_land": _leopard(j)
		"heavy_land": _tapir(j)
		"primate": _siamang(j)
		"crawling_bug": _beetle(j)
		"fish": _betta(j)
		"flyer": _hornbill(j)
		"glider": _colugo(j)
		"hopper": _frog(j)
	j.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ------------------------------------------------------------------ helpers

static func _airborne(j: Jumper) -> bool:
	return j.pose == Jumper.Pose.AIR or j.pose == Jumper.Pose.GLIDE


static func _oval(c: CanvasItem, at: Vector2, rx: float, ry: float, colour: Color, ink: bool = true, turn: float = 0.0) -> void:
	var points := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		points.append((at + Vector2(cos(a) * rx, sin(a) * ry).rotated(turn)) * u)
	c.draw_colored_polygon(points, colour)
	if ink:
		points.append(points[0])
		c.draw_polyline(points, INK, edge, true)


static func _shape(c: CanvasItem, units: Array, colour: Color, ink: bool = true) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in units:
		points.append(p * u)
	c.draw_colored_polygon(points, colour)
	if ink:
		points.append(points[0])
		c.draw_polyline(points, INK, edge, true)


static func _limb(c: CanvasItem, joints: Array, thick: float, colour: Color) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in joints:
		points.append(p * u)
	for p in points:
		Shapes.dot(c, p, thick * u * 0.5 + edge, INK)
	for i in range(1, points.size()):
		c.draw_line(points[i - 1], points[i], INK, thick * u + edge * 2.0, true)
	for i in range(1, points.size()):
		c.draw_line(points[i - 1], points[i], colour, thick * u, true)
	for p in points:
		Shapes.dot(c, p, thick * u * 0.5, colour)


static func _curve(c: CanvasItem, from: Vector2, bend: Vector2, to: Vector2, thick: float, colour: Color) -> void:
	var joints: Array = []
	for i in 9:
		var t := i / 8.0
		joints.append(from.lerp(bend, t).lerp(bend.lerp(to, t), t))
	_limb(c, joints, thick, colour)


static func _eye(c: CanvasItem, at: Vector2, size: float) -> void:
	Shapes.dot(c, at * u, size * u + edge * 0.5, INK)
	Shapes.dot(c, at * u, size * u, Color.WHITE)
	Shapes.dot(c, (at + Vector2(size * 0.3, 0)) * u, size * u * 0.6, INK)


## Hip to foot with a knee. offset shifts the leg in the stride; air is where
## the foot goes at take-off, measured from the hip. Later in the jump the legs
## tuck in, then reach forward for the landing.
static func _leg(j: Jumper, hip: Vector2, offset: float, air: Vector2, bend: float, thick: float, colour: Color, reach: float = 0.5) -> void:
	var foot := Vector2(hip.x, 0.0)
	if j.pose == Jumper.Pose.RUN:
		var a := j.stride + offset
		foot = Vector2(hip.x + cos(a) * reach, -maxf(0.0, sin(a)) * 0.42)
	elif _airborne(j):
		var length := absf(hip.y) * 0.95
		var tuck := Vector2(signf(bend) * -0.12, length * 0.55)
		var ready := Vector2(length * 0.75, length * 0.62)
		foot = hip + air.lerp(tuck, 1.0 - j.stretch()).lerp(ready, j.reach())
		bend *= 1.0 + 1.2 * (1.0 - j.stretch()) * (1.0 - j.reach())
	elif j.pose == Jumper.Pose.CROUCH:
		bend *= 2.4
	elif j.pose == Jumper.Pose.LAND:
		foot.x += 0.28
		bend *= 1.8
	foot.y -= thick * 0.5
	var knee := (hip + foot) * 0.5 + Vector2(bend, 0.0)
	_limb(j, [hip, knee, foot], thick, colour)


# ------------------------------------------------------------------ the 8 animals

static func _leopard(j: Jumper) -> void:
	var fur: Color = j.data["color"]
	var dark := fur.darkened(0.22)
	var wave := sin(j.stride) * 0.15
	_curve(j, Vector2(-1.05, -1.1), Vector2(-1.9, -0.7 + wave), Vector2(-2.35, -1.5 - wave), 0.17, dark)
	_leg(j, Vector2(0.75, -0.8), 0.7, Vector2(0.95, 0.15), 0.12, 0.2, dark, 0.65)
	_leg(j, Vector2(-0.75, -0.8), 3.6, Vector2(-0.95, 0.35), -0.14, 0.22, dark, 0.65)
	_oval(j, Vector2(0, -1.05), 1.2, 0.42, fur, true, -0.04)
	for spot: Vector2 in [Vector2(-0.8, -1.1), Vector2(-0.42, -1.25), Vector2(-0.35, -0.9), Vector2(0.05, -1.08), Vector2(0.45, -1.28), Vector2(0.5, -0.95)]:
		_oval(j, spot, 0.2, 0.13, fur.darkened(0.5), false)
		_oval(j, spot, 0.11, 0.06, fur.darkened(0.15), false)
	_leg(j, Vector2(0.85, -0.85), 0.0, Vector2(1.1, 0.0), 0.12, 0.23, fur, 0.65)
	_leg(j, Vector2(-0.8, -0.85), 3.0, Vector2(-1.05, 0.25), -0.14, 0.26, fur, 0.65)
	_oval(j, Vector2(1.18, -1.72), 0.14, 0.16, dark)
	_oval(j, Vector2(1.42, -1.38), 0.42, 0.37, fur)
	_oval(j, Vector2(1.75, -1.27), 0.2, 0.15, Color("f6e6c4"))
	Shapes.dot(j, Vector2(1.92, -1.32) * u, 0.06 * u, Color("a8584f"))
	_eye(j, Vector2(1.5, -1.48), 0.1)


static func _tapir(j: Jumper) -> void:
	var skin: Color = j.data["color"]
	var far := skin.darkened(0.3)
	_leg(j, Vector2(0.75, -0.7), 0.7, Vector2(0.55, 0.45), 0.08, 0.3, far, 0.4)
	_leg(j, Vector2(-0.7, -0.7), 3.6, Vector2(-0.6, 0.5), -0.1, 0.32, far, 0.4)
	_oval(j, Vector2(0, -1.12), 1.28, 0.62, skin)
	_shape(j, [Vector2(0.28, -1.7), Vector2(0.38, -1.12), Vector2(0.25, -0.54), Vector2(-0.4, -0.54), Vector2(-0.95, -0.75), Vector2(-1.18, -1.12), Vector2(-1.0, -1.48), Vector2(-0.45, -1.68)], Color("eceaf0"), false)
	_leg(j, Vector2(0.88, -0.75), 0.0, Vector2(0.75, 0.4), 0.08, 0.34, skin, 0.4)
	_leg(j, Vector2(-0.8, -0.75), 3.0, Vector2(-0.7, 0.45), -0.1, 0.36, skin, 0.4)
	_oval(j, Vector2(1.22, -1.85), 0.14, 0.18, Color("eceaf0"), true, 0.3)
	_oval(j, Vector2(1.42, -1.42), 0.5, 0.38, skin, true, 0.25)
	_curve(j, Vector2(1.75, -1.3), Vector2(2.08, -1.24), Vector2(2.05, -0.98), 0.2, skin.lightened(0.12))
	_eye(j, Vector2(1.5, -1.52), 0.09)


static func _siamang(j: Jumper) -> void:
	var fur: Color = j.data["color"]
	var far := fur.lightened(0.1)
	var near := fur.lightened(0.18)
	var swing := sin(j.stride) * 0.35
	# Siamangs run on two legs and hold their long arms up.
	var far_hand := Vector2(0.95, -2.2 + swing)
	var near_hand := Vector2(-0.95, -2.3 - swing)
	var elbow := Vector2(-0.6, -1.55)
	if _airborne(j):
		# Arms swing from high above the head down to the front.
		var down := 1.0 - j.stretch()
		far_hand = Vector2(0.75, -2.75).lerp(Vector2(1.4, -1.35), down)
		near_hand = Vector2(-0.15, -3.05).lerp(Vector2(1.45, -1.65), down)
		elbow = Vector2(-0.45, -2.25).lerp(Vector2(0.65, -1.6), down)
	elif j.pose == Jumper.Pose.CROUCH:
		far_hand = Vector2(-0.9, -0.8)
		near_hand = Vector2(-1.15, -0.95)
	_limb(j, [Vector2(0.1, -1.6), Vector2(0.7, -1.5), far_hand], 0.17, far)
	_leg(j, Vector2(0.0, -0.75), 3.14, Vector2(0.7, 0.25), 0.15, 0.22, far, 0.45)
	_oval(j, Vector2(0.0, -1.2), 0.48, 0.62, near)
	_leg(j, Vector2(-0.02, -0.75), 0.0, Vector2(0.95, 0.1), 0.15, 0.25, near, 0.45)
	_oval(j, Vector2(0.42, -1.72), 0.24, 0.22, Color("b89a90"))
	_oval(j, Vector2(0.2, -2.1), 0.42, 0.4, near)
	_oval(j, Vector2(0.38, -2.08), 0.24, 0.25, Color("7a635c"), false)
	_eye(j, Vector2(0.42, -2.17), 0.09)
	_limb(j, [Vector2(-0.1, -1.6), elbow, near_hand], 0.19, near)


static func _beetle(j: Jumper) -> void:
	var shell: Color = j.data["color"]
	for i in 3:
		var hip := Vector2(-0.55 + i * 0.5, -0.45)
		_leg(j, hip, i * 2.1 + 1.0, Vector2(-0.25 + i * 0.2, 0.45), -0.2 + i * 0.2, 0.09, INK.lightened(0.12), 0.25)
	if j.wings > 0.0:
		# The shell opens and the real wings come out.
		var beat := sin(j.stride * 5.0) * 0.3
		var wing: Array = []
		for p: Vector2 in [Vector2(0.2, -1.05), Vector2(-0.5, -2.2 + beat), Vector2(-1.7, -2.35 + beat), Vector2(-1.75, -1.75 + beat), Vector2(-0.6, -1.05)]:
			wing.append(Vector2(-0.3, -1.05).lerp(p, j.wings))
		_shape(j, wing, Color(0.85, 0.75, 0.55, 0.75))
	_curve(j, Vector2(0.75, -0.95), Vector2(1.35, -1.75), Vector2(1.95, -1.35), 0.12, shell.lightened(0.12))
	_oval(j, Vector2(-0.25, -0.78), 0.98, 0.52, shell.darkened(0.25))
	if j.wings > 0.0:
		var closed := [Vector2(0.45, -0.75), Vector2(0.3, -1.2), Vector2(-0.35, -1.36), Vector2(-1.1, -1.05), Vector2(-1.0, -0.75)]
		var open := [Vector2(0.4, -1.1), Vector2(0.15, -1.95), Vector2(-0.45, -2.15), Vector2(-0.85, -1.75), Vector2(-0.35, -1.15)]
		var lid: Array = []
		for i in 5:
			lid.append(closed[i].lerp(open[i], j.wings))
		_shape(j, lid, shell)
	else:
		_shape(j, [Vector2(0.45, -0.62), Vector2(0.4, -1.1), Vector2(0.0, -1.32), Vector2(-0.6, -1.3), Vector2(-1.05, -1.05), Vector2(-1.24, -0.68)], shell)
		_oval(j, Vector2(-0.45, -1.14), 0.35, 0.07, Color(1, 1, 1, 0.3), false, -0.05)
	_oval(j, Vector2(0.68, -0.8), 0.42, 0.44, shell.darkened(0.12))
	_curve(j, Vector2(0.98, -0.62), Vector2(1.6, -0.6), Vector2(1.75, -1.0), 0.12, shell.lightened(0.12))
	_eye(j, Vector2(0.92, -0.86), 0.08)
	for i in 3:
		var hip := Vector2(-0.6 + i * 0.55, -0.4)
		_leg(j, hip, i * 2.1, Vector2(-0.3 + i * 0.25, 0.42), -0.22 + i * 0.22, 0.11, INK.lightened(0.2), 0.25)


static func _betta(j: Jumper) -> void:
	var skin: Color = j.data["color"]
	var fin := Color("e0476b")
	var wave := sin(j.stride * (1.3 if not _airborne(j) else 3.0)) * (0.2 if not _airborne(j) else 0.32)
	var hop := absf(sin(j.stride)) * 0.18 if j.pose == Jumper.Pose.RUN else 0.0
	var y := -1.05 - hop
	# The Aqua Suit: a bubble of water around the whole fish.
	_oval(j, Vector2(-0.1, y), 1.75, 0.98 - hop * 0.4, Color(0.55, 0.85, 1.0, 0.4))
	_shape(j, [Vector2(-0.6, y), Vector2(-1.1, y - 0.62 + wave), Vector2(-1.62, y - 0.42 + wave), Vector2(-1.45, y + 0.05 + wave), Vector2(-1.6, y + 0.5 + wave), Vector2(-1.05, y + 0.6 + wave)], fin)
	_shape(j, [Vector2(0.35, y - 0.3), Vector2(-0.1, y - 0.82), Vector2(-0.75, y - 0.72 + wave * 0.5), Vector2(-0.5, y - 0.2)], fin.lightened(0.12))
	_shape(j, [Vector2(0.3, y + 0.28), Vector2(-0.2, y + 0.8), Vector2(-0.8, y + 0.7 - wave * 0.5), Vector2(-0.5, y + 0.2)], fin.lightened(0.12))
	_oval(j, Vector2(0.1, y), 0.88, 0.38, skin)
	_oval(j, Vector2(0.25, y + 0.1), 0.24, 0.13, fin.lightened(0.2), true, 0.5 + wave)
	_eye(j, Vector2(0.62, y - 0.08), 0.1)
	_oval(j, Vector2(0.75, y - 0.62), 0.32, 0.09, Color(1, 1, 1, 0.75), false, 0.5)


static func _hornbill(j: Jumper) -> void:
	var feather: Color = j.data["color"]
	# Big wing beats on the way up, then the wings are held still to glide.
	var beat := (1.0 - cos(j.stride * 2.2)) * 0.5
	var lift := lerpf(1.0, -0.5, beat) if j.pose == Jumper.Pose.AIR else lerpf(0.75, 0.68, beat)
	if absf(lift) < 0.15:
		lift = 0.15 if lift > 0.0 else -0.15    # a wing seen edge-on still has some height
	_shape(j, [Vector2(-0.7, -1.2), Vector2(-2.1, -1.15), Vector2(-2.15, -0.85), Vector2(-0.75, -0.85)], Color("f3efe6"))
	_shape(j, [Vector2(-1.65, -1.16), Vector2(-1.9, -1.15), Vector2(-1.93, -0.87), Vector2(-1.65, -0.86)], feather)
	if _airborne(j):
		_wing(j, Vector2(-0.1, -1.3), [Vector2(0.5, 0), Vector2(0.3, -1.3), Vector2(-0.3, -1.8), Vector2(-0.85, -1.4), Vector2(-0.6, 0)], lift, feather.lightened(0.14))
	_leg(j, Vector2(0.05, -0.65), 3.14, Vector2(-0.6, 0.15), 0.1, 0.09, Color("6b6250"), 0.35)
	_leg(j, Vector2(-0.05, -0.65), 0.0, Vector2(-0.7, 0.2), 0.1, 0.1, Color("8a7f68"), 0.35)
	_oval(j, Vector2(-0.1, -1.08), 0.88, 0.45, feather.lightened(0.05), true, -0.15)
	_oval(j, Vector2(-0.55, -0.82), 0.32, 0.2, Color("f3efe6"), false)
	_curve(j, Vector2(0.55, -1.25), Vector2(0.85, -1.5), Vector2(0.95, -1.75), 0.3, feather.lightened(0.05))
	_shape(j, [Vector2(1.15, -2.02), Vector2(1.8, -1.98), Vector2(2.35, -1.62), Vector2(1.7, -1.72), Vector2(1.15, -1.62)], Color("f7c948"))
	_shape(j, [Vector2(0.95, -2.05), Vector2(1.2, -2.35), Vector2(1.65, -2.42), Vector2(1.85, -2.2), Vector2(1.6, -2.04), Vector2(1.2, -2.0)], Color("e8642c"))
	_oval(j, Vector2(0.98, -1.85), 0.32, 0.3, feather.lightened(0.05))
	_eye(j, Vector2(1.06, -1.9), 0.09)
	if _airborne(j):
		_wing(j, Vector2(-0.1, -1.15), [Vector2(0.55, 0), Vector2(0.55, -1.35), Vector2(0.0, -2.05), Vector2(-0.7, -1.75), Vector2(-0.55, 0)], lift, feather)
	else:
		_oval(j, Vector2(-0.3, -1.12), 0.72, 0.3, feather.lightened(0.16), true, -0.08)


## A wing hinged at root. lift is 1 when raised and below 0 when pushed down.
static func _wing(c: CanvasItem, root: Vector2, points: Array, lift: float, colour: Color) -> void:
	var placed: Array = []
	for p: Vector2 in points:
		placed.append(root + Vector2(p.x, p.y * lift))
	_shape(c, placed, colour)


static func _colugo(j: Jumper) -> void:
	var fur: Color = j.data["color"]
	var skin := fur.lightened(0.22)
	if _airborne(j):
		# Arms and legs stretched out, with the skin spread between them.
		var flutter := sin(j.stride * 3.0) * 0.06
		var spread := j.wings * (1.0 - j.reach() * 0.45)
		var skin_edge: Array = []
		for p: Vector2 in [Vector2(1.5, -1.75), Vector2(0.4, -1.0 + flutter), Vector2(-0.6, -0.95 - flutter), Vector2(-1.75, -1.3), Vector2(-2.3, -1.55), Vector2(-1.2, -1.75), Vector2(0.5, -1.85)]:
			skin_edge.append(Vector2(p.x * 0.55, -1.55).lerp(p, lerpf(0.25, 1.0, spread)))
		_shape(j, skin_edge, skin)
		_limb(j, [Vector2(0.7, -1.55), Vector2(1.05, -1.05).lerp(Vector2(1.5, -1.75), spread)], 0.16, fur)
		_limb(j, [Vector2(-0.8, -1.5), Vector2(-0.95, -0.95).lerp(Vector2(-1.75, -1.32), spread)], 0.16, fur)
		_oval(j, Vector2(0, -1.58), 1.0, 0.27, fur)
	else:
		_curve(j, Vector2(-0.9, -0.8), Vector2(-1.5, -0.9), Vector2(-1.9, -0.55), 0.12, skin)
		_leg(j, Vector2(0.6, -0.65), 0.7, Vector2.ZERO, 0.1, 0.16, fur.darkened(0.25), 0.4)
		_leg(j, Vector2(-0.6, -0.65), 3.6, Vector2.ZERO, -0.12, 0.17, fur.darkened(0.25), 0.4)
		_shape(j, [Vector2(0.75, -0.85), Vector2(0.45, -0.3), Vector2(-0.4, -0.25), Vector2(-0.8, -0.8)], skin)
		_oval(j, Vector2(0, -0.92), 1.0, 0.4, fur)
		_leg(j, Vector2(0.72, -0.7), 0.0, Vector2.ZERO, 0.1, 0.18, fur, 0.4)
		_leg(j, Vector2(-0.72, -0.7), 3.0, Vector2.ZERO, -0.12, 0.2, fur, 0.4)
	var y := -1.62 if _airborne(j) else -1.15
	for spot: Vector2 in [Vector2(-0.5, 0.0), Vector2(-0.1, -0.1), Vector2(0.3, 0.02)]:
		_oval(j, spot + Vector2(0, y + 0.1), 0.1, 0.07, Color("e9dfce"), false)
	_oval(j, Vector2(0.95, y - 0.3), 0.13, 0.15, skin)
	_oval(j, Vector2(1.18, y - 0.04), 0.38, 0.32, fur.lightened(0.06))
	_eye(j, Vector2(1.3, y - 0.1), 0.14)


static func _frog(j: Jumper) -> void:
	var skin: Color = j.data["color"]
	var far := skin.darkened(0.28)
	# Runs in small hops: the legs open and close together.
	var open := 0.0
	var lift := 0.0
	if j.pose == Jumper.Pose.RUN:
		open = maxf(0.0, sin(j.stride))
		lift = open * 0.35
	elif _airborne(j):
		# Legs shoot out straight, fold in the middle, and are under it to land.
		open = lerpf(0.35, 1.0, j.stretch()) * (1.0 - j.reach() * 0.75)
	for side: float in [1.0, 0.0]:
		var tone := far if side > 0.5 else skin.darkened(0.12)
		var shift := Vector2(0.12, -0.05) * side
		var hip := Vector2(-0.65, -0.6 - lift) + shift
		var knee := Vector2(lerpf(0.05, -1.25, open), lerpf(-0.85, -0.5 - lift, open)) + shift
		var ankle := Vector2(lerpf(-0.85, -1.85, open), lerpf(-0.2, -0.32 - lift, open)) + shift
		var toe := Vector2(lerpf(-0.15, -2.35, open), lerpf(-0.08, -0.5 - lift, open)) + shift
		_limb(j, [hip, knee, ankle, toe], 0.2, tone)
		if side > 0.5:
			_limb(j, [Vector2(0.55, -0.6 - lift) + shift, Vector2(lerpf(0.65, 1.25, open), lerpf(-0.08, -0.35 - lift, open)) + shift], 0.15, tone)
	_oval(j, Vector2(-0.05, -0.78 - lift), 0.98, 0.5, skin, true, -0.22)
	_oval(j, Vector2(0.15, -0.6 - lift), 0.65, 0.27, skin.lightened(0.25), false, -0.2)
	_shape(j, [Vector2(0.35, -1.3 - lift), Vector2(0.85, -1.62 - lift), Vector2(0.98, -1.28 - lift), Vector2(1.55, -0.98 - lift), Vector2(1.05, -0.62 - lift), Vector2(0.4, -0.65 - lift)], skin.lightened(0.08))
	j.draw_line(Vector2(0.75, -0.85 - lift) * u, Vector2(1.42, -0.96 - lift) * u, INK, edge * 0.8, true)
	_eye(j, Vector2(0.82, -1.25 - lift), 0.13)
	_limb(j, [Vector2(0.5, -0.6 - lift), Vector2(lerpf(0.55, 1.2, open), lerpf(-0.08, -0.2 - lift, open))], 0.18, skin.darkened(0.05))
