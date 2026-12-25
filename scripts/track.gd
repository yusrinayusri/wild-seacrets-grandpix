class_name RaceTrack
extends Node2D
## Turns a track file into geometry, and answers the questions the physics and
## the AI ask: how far along the lap is this point, how far from the centre,
## how sharp is the bend, is there a puddle, a rope or a post here.

const PX := 20.0                  # pixels per metre when drawing
const SAMPLE_STEP := 1.0          # metres between centre-line samples
const BEND_CURVATURE := 1.0 / 62.0  # tighter than a 62 m radius counts as a bend
const PUDDLE_SHORE := 6.0         # metres for a puddle to reach full depth

const COL_TRACK := Color("c6bde4")
const COL_TRACK_EDGE := Color("8f86b8")
const COL_GRASS_DARK := Color("4f8a45")
const COL_PUDDLE := Color("1f9fe0")
const COL_ROPE := Color("1f7a3a")
const COL_POST := Color("b87a57")

var track_name := ""
var width := 14.0
var length := 0.0

# One entry per sample along the centre line.
var pts := PackedVector2Array()
var tangents := PackedVector2Array()
var normals := PackedVector2Array()     # to the right of travel
var curvature := PackedFloat32Array()   # 1/m, positive = right-hand bend
var is_bend := PackedByteArray()
var puddle_depth := PackedFloat32Array()  # 0 = dry ground, 1 = deep
var line_lateral := PackedFloat32Array()  # racing line, metres right of centre
var line_curvature := PackedFloat32Array()

var step := 1.0                   # exact metres between samples
var ropes: Array[Dictionary] = []   # {pts, cum, length, from, to, entry_lateral}
var posts: Array[Dictionary] = []   # {pos, offset, lateral}

var _show_drawing := false
var _drawing: Texture2D
var _drawing_rect := Rect2()


func load_data(data: Dictionary) -> void:
	track_name = data["name"]
	width = data["width"]
	var reversed: bool = data.get("reversed", false)
	var control: Array = data["points"].duplicate()
	if reversed:
		control.reverse()
		control.push_front(control.pop_back())  # keep the start line first
	_bake_centre_line(control)
	_bake_puddles(data.get("puddles", []), reversed)
	_bake_racing_line()
	for path: Array in data.get("ropes", []):
		_add_rope(path, reversed)
	for p: Vector2 in data.get("posts", []):
		var where := project(p)
		posts.append({"pos": p, "offset": where["offset"], "lateral": where["lateral"]})
	_drawing_rect = data.get("reference_rect", Rect2())
	var image_path: String = data.get("reference_image", "")
	if image_path != "" and ResourceLoader.exists(image_path):
		_drawing = load(image_path)
	queue_redraw()


# ------------------------------------------------------------------ building

func _bake_centre_line(control: Array) -> void:
	var n := control.size()
	var raw := PackedVector2Array()
	for i in n:
		var p0: Vector2 = control[(i - 1 + n) % n]
		var p1: Vector2 = control[i]
		var p2: Vector2 = control[(i + 1) % n]
		var p3: Vector2 = control[(i + 2) % n]
		var steps := maxi(4, int(p1.distance_to(p2) / (SAMPLE_STEP * 0.25)))
		for s in steps:
			raw.append(_catmull(p0, p1, p2, p3, float(s) / steps))
	raw.append(raw[0])
	var raw_cum := _cumulative(raw)
	length = raw_cum[raw_cum.size() - 1]

	# Resample evenly, so one array step is always the same distance.
	var count := int(length / SAMPLE_STEP)
	step = length / count
	var j := 0
	for k in count:
		var d := k * step
		while j < raw.size() - 2 and raw_cum[j + 1] < d:
			j += 1
		var f := (d - raw_cum[j]) / maxf(raw_cum[j + 1] - raw_cum[j], 0.0001)
		pts.append(raw[j].lerp(raw[j + 1], f))
	for pass_number in 3:
		pts = _smoothed(pts, 4)    # irons out the wobble of a hand-drawn line
	for k in count:
		var t := (pts[(k + 2) % count] - pts[(k - 2 + count) % count]).normalized()
		tangents.append(t)
		normals.append(Vector2(-t.y, t.x))
	curvature = _curvature_of(pts, 5)
	for k in count:
		is_bend.append(1 if absf(curvature[k]) > BEND_CURVATURE else 0)


func _bake_puddles(list: Array, reversed: bool) -> void:
	puddle_depth.resize(pts.size())
	for p: Dictionary in list:
		var from: float = p["from"]
		var to: float = p["to"]
		if reversed:
			var swap := from
			from = length - to
			to = length - swap
		for k in pts.size():
			var inside := minf(k * step - from, to - k * step)
			if inside > 0.0:
				puddle_depth[k] = maxf(puddle_depth[k], clampf(inside / PUDDLE_SHORE, 0.0, 1.0))


## Finds the smoothest path that stays on the track: the racing line. Each pass
## pulls every point towards a smooth curve through its neighbours, so the path
## straightens until it touches the inside of each bend. It starts with few
## points, which settle fast, and then adds detail.
func _bake_racing_line() -> void:
	var total := pts.size()
	var limit := width * 0.5 - AnimalData.BODY_RADIUS - 0.8
	line_lateral.resize(total)
	line_lateral.fill(0.0)
	for skip: int in [24, 12, 6]:
		var n := total / skip
		var near := PackedInt32Array()   # centre-line sample under each point
		var lat := PackedFloat32Array()
		var pos := PackedVector2Array()
		for i in n:
			var k := i * total / n
			near.append(k)
			lat.append(line_lateral[k])
			pos.append(pts[k] + normals[k] * lat[i])
		for iteration in 500:
			for i in n:
				var a := pos[(i - 2 + n) % n]
				var b := pos[(i - 1 + n) % n]
				var c := pos[(i + 1) % n]
				var d := pos[(i + 2) % n]
				var smoothest := (b + c) * (2.0 / 3.0) - (a + d) / 6.0
				var k := near[i]
				lat[i] = clampf(lerpf(lat[i], (smoothest - pts[k]).dot(normals[k]), 0.8), -limit, limit)
				pos[i] = pts[k] + normals[k] * lat[i]
		for k in total:
			var f := float(k) * n / total
			var i := int(f)
			line_lateral[k] = clampf(cubic_interpolate(lat[i % n], lat[(i + 1) % n], lat[(i - 1 + n) % n], lat[(i + 2) % n], f - i), -limit, limit)
	var line := PackedVector2Array()
	for k in total:
		line.append(pts[k] + normals[k] * line_lateral[k])
	line_curvature = _curvature_of(line, 6)


func _add_rope(path: Array, reversed: bool) -> void:
	var control := path.duplicate()
	if reversed:
		control.reverse()
	var line := PackedVector2Array()
	for i in control.size() - 1:
		var p0: Vector2 = control[maxi(i - 1, 0)]
		var p1: Vector2 = control[i]
		var p2: Vector2 = control[i + 1]
		var p3: Vector2 = control[mini(i + 2, control.size() - 1)]
		for s in 12:
			line.append(_catmull(p0, p1, p2, p3, s / 12.0))
	line.append(control[control.size() - 1])
	var cum := _cumulative(line)
	var entry := project(line[0])
	var exit := project(line[line.size() - 1])
	ropes.append({
		"pts": line, "cum": cum, "length": cum[cum.size() - 1],
		"from": entry["offset"], "to": exit["offset"], "entry_lateral": entry["lateral"],
	})


static func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	return p1.cubic_interpolate(p2, p0, p3, t)


static func _smoothed(line: PackedVector2Array, reach: int) -> PackedVector2Array:
	var n := line.size()
	var out := PackedVector2Array()
	for k in n:
		var total := Vector2.ZERO
		for o in range(-reach, reach + 1):
			total += line[(k + o + n) % n]
		out.append(total / (2.0 * reach + 1.0))
	return out


static func _cumulative(line: PackedVector2Array) -> PackedFloat32Array:
	var cum := PackedFloat32Array([0.0])
	for i in line.size() - 1:
		cum.append(cum[i] + line[i].distance_to(line[i + 1]))
	return cum


## Signed curvature of a closed line, measured across `reach` samples each way.
static func _curvature_of(line: PackedVector2Array, reach: int) -> PackedFloat32Array:
	var n := line.size()
	var out := PackedFloat32Array()
	for k in n:
		var a := line[(k - reach + n) % n]
		var b := line[k]
		var c := line[(k + reach) % n]
		var ab := b - a
		var bc := c - b
		var ca := a - c
		# Circle through three points: k = 4 * area / (product of the sides).
		out.append(2.0 * ab.cross(bc) / maxf(ab.length() * bc.length() * ca.length(), 0.0001))
	return out


# ------------------------------------------------------------------ questions

func index_at(offset: float) -> int:
	return int(fposmod(offset, length) / step) % pts.size()


func point_at(offset: float, lateral: float = 0.0) -> Vector2:
	var k := index_at(offset)
	var along := fposmod(offset, length) - k * step
	return pts[k] + tangents[k] * along + normals[k] * lateral


## Nearest centre-line position to a point. With a hint (the last known
## sample) it only walks to the neighbours, which is fast and cannot jump
## across the infield. Returns {index, offset, lateral}.
func project(pos: Vector2, hint: int = -1) -> Dictionary:
	var n := pts.size()
	var best := maxi(hint, 0)
	var best_d := pos.distance_squared_to(pts[best])
	if hint < 0:
		for k in n:
			var d := pos.distance_squared_to(pts[k])
			if d < best_d:
				best_d = d
				best = k
	else:
		for direction: int in [1, -1]:
			while true:
				var k := (best + direction + n) % n
				var d := pos.distance_squared_to(pts[k])
				if d >= best_d:
					break
				best_d = d
				best = k
	var rel := pos - pts[best]
	return {
		"index": best,
		"offset": fposmod(best * step + rel.dot(tangents[best]), length),
		"lateral": rel.dot(normals[best]),
	}


## Metres from one lap position forward to another, always 0 to one lap.
func ahead(from: float, to: float) -> float:
	return fposmod(to - from, length)


## Shortest signed distance between two lap positions.
func signed_gap(from: float, to: float) -> float:
	return wrapf(to - from, -length * 0.5, length * 0.5)


func rope_point(rope: Dictionary, s: float) -> Vector2:
	var line: PackedVector2Array = rope["pts"]
	var cum: PackedFloat32Array = rope["cum"]
	var i := clampi(cum.bsearch(s) - 1, 0, line.size() - 2)
	var f := (s - cum[i]) / maxf(cum[i + 1] - cum[i], 0.0001)
	return line[i].lerp(line[i + 1], clampf(f, 0.0, 1.0))


func bounds() -> Rect2:
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return r.grow(width)


# ------------------------------------------------------------------ drawing

func toggle_drawing() -> void:
	_show_drawing = not _show_drawing
	queue_redraw()


func _draw() -> void:
	if pts.is_empty():
		return
	if _show_drawing and _drawing != null:
		draw_texture_rect(_drawing, Rect2(_drawing_rect.position * PX, _drawing_rect.size * PX), false)
		_draw_start_line()
		return
	var n := pts.size()
	var line := PackedVector2Array()
	for k in range(0, n, 2):
		line.append(pts[k] * PX)
	line.append(line[0])
	line.append(line[1])
	draw_polyline(line, COL_GRASS_DARK, (width + 7.0) * PX, true)
	draw_polyline(line, COL_TRACK_EDGE, (width + 1.0) * PX, true)
	draw_polyline(line, COL_TRACK, width * PX, true)
	_draw_kerbs()
	_draw_puddles()
	_draw_start_line()
	for post in posts:
		var p: Vector2 = post["pos"] * PX
		Shapes.dot(self, p + Vector2(0.4, 0.7) * PX, 1.5 * PX, Color(0, 0, 0, 0.25))
		Shapes.dot(self, p, 1.5 * PX, COL_POST.darkened(0.35))
		Shapes.dot(self, p, 1.2 * PX, COL_POST)
		for ring: float in [0.4, 0.8]:
			draw_arc(p, ring * PX, 0, TAU, 40, COL_POST.darkened(0.25), 0.12 * PX, true)
	for rope in ropes:
		_draw_rope(rope)


func _draw_kerbs() -> void:
	var n := pts.size()
	for k in range(0, n, 3):
		if is_bend[k] == 0:
			continue
		# Kerb on the inside of the bend only.
		var side := signf(curvature[k]) * (width * 0.5 + 0.1)
		var next := (k + 3) % n
		var colour := Color("d9534a") if (k / 3) % 2 == 0 else Color("f4f1ea")
		draw_line((pts[k] + normals[k] * side) * PX, (pts[next] + normals[next] * side) * PX, colour, 0.8 * PX, true)


func _draw_puddles() -> void:
	var n := pts.size()
	for k in n:
		var next := (k + 1) % n
		if puddle_depth[k] <= 0.0 and puddle_depth[next] <= 0.0:
			continue
		var half := _puddle_half_width(k)
		var half_next := _puddle_half_width(next)
		var quad := PackedVector2Array([
			(pts[k] - normals[k] * half) * PX, (pts[k] + normals[k] * half) * PX,
			(pts[next] + normals[next] * half_next) * PX, (pts[next] - normals[next] * half_next) * PX])
		draw_colored_polygon(quad, COL_PUDDLE.lerp(COL_PUDDLE.darkened(0.2), puddle_depth[k]))
		if k % 9 == 0 and puddle_depth[k] > 0.8:
			for lane: float in [-0.55, 0.05, 0.6]:
				var c := (pts[k] + normals[k] * lane * half) * PX
				draw_line(c - tangents[k] * 1.4 * PX, c + tangents[k] * 1.4 * PX, Color(1, 1, 1, 0.35), 0.3 * PX, true)


## Round ends, like the blue strokes in the drawing.
func _puddle_half_width(k: int) -> float:
	return (width * 0.5 + 0.4) * sqrt(1.0 - pow(1.0 - puddle_depth[k], 2.0))


func _draw_start_line() -> void:
	var cells := 14
	for row in 2:
		for c in cells:
			var lateral := (float(c) / cells - 0.5) * width
			var a := pts[0] + normals[0] * lateral + tangents[0] * (row - 1) * 1.0
			var b := normals[0] * width / cells
			var t := tangents[0] * 1.0
			var quad := PackedVector2Array([a * PX, (a + b) * PX, (a + b + t) * PX, (a + t) * PX])
			draw_colored_polygon(quad, Color.WHITE if (row + c) % 2 == 0 else Color("26262b"))


func _draw_rope(rope: Dictionary) -> void:
	var line := PackedVector2Array()
	for p: Vector2 in rope["pts"]:
		line.append(p * PX)
	var shadow := PackedVector2Array()
	for p in line:
		shadow.append(p + Vector2(0.5, 0.9) * PX)
	draw_polyline(shadow, Color(0, 0, 0, 0.18), 0.7 * PX, true)
	draw_polyline(line, COL_ROPE.darkened(0.3), 0.8 * PX, true)
	draw_polyline(line, COL_ROPE.lightened(0.15), 0.4 * PX, true)
	# Trees that hold the rope up, one at each hand-over point.
	var swings := rope_swings(rope)
	for i in swings + 1:
		var p := rope_point(rope, float(rope["length"]) * i / swings) * PX
		Shapes.dot(self, p, 0.9 * PX, COL_ROPE.darkened(0.45))
		Shapes.dot(self, p, 0.6 * PX, COL_ROPE.lightened(0.25))


## How many arm-over-arm swings fit on a rope.
func rope_swings(rope: Dictionary) -> int:
	return maxi(1, roundi(float(rope["length"]) / 15.0))
