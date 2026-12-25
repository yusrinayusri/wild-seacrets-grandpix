extends Node2D
## Simple trees and bushes around the track, always in the same places.
## They are decoration only and do not touch the physics.

const LEAVES: Array[Color] = [Color("3f7d3a"), Color("4c9143"), Color("2f6b3c"), Color("6aa84f")]
const FLOWERS: Array[Color] = [Color("f2c14e"), Color("e76f8a"), Color("f4f1ea")]

var track: RaceTrack
var _plants: Array[Dictionary] = []


func scatter(p_track: RaceTrack) -> void:
	track = p_track
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var area := track.bounds().grow(30.0)
	for i in 900:
		var at := area.position + Vector2(rng.randf() * area.size.x, rng.randf() * area.size.y)
		var kind := rng.randi_range(0, 9)
		var size := rng.randf_range(2.2, 4.2) if kind < 5 else rng.randf_range(0.5, 1.3)
		if _is_free(at, size):
			_plants.append({"at": at, "kind": kind, "size": size, "turn": rng.randf() * TAU, "tint": rng.randi()})
	queue_redraw()


func _is_free(at: Vector2, size: float) -> bool:
	for k in range(0, track.pts.size(), 4):
		if at.distance_to(track.pts[k]) < track.width * 0.5 + 6.0 + size:
			return false
	for rope in track.ropes:
		for p: Vector2 in rope["pts"]:
			if at.distance_to(p) < 5.0 + size:
				return false
	for plant in _plants:
		if at.distance_to(plant["at"]) < (size + plant["size"]) * 0.9:
			return false
	return true


func _draw() -> void:
	var u := RaceTrack.PX * 0.1
	for plant in _plants:
		var at: Vector2 = plant["at"] * RaceTrack.PX
		var r: float = plant["size"] * RaceTrack.PX
		var leaf := LEAVES[plant["tint"] % LEAVES.size()]
		if plant["kind"] < 2:
			_palm(at, r, plant["turn"], leaf)
		elif plant["kind"] < 5:
			Shapes.dot(self, at + Vector2(5, 9) * u, r, Color(0, 0, 0, 0.18))
			Shapes.dot(self, at, r, leaf.darkened(0.35))
			Shapes.dot(self, at, r - 3.0 * u, leaf)
			for i in 5:
				var spot := at + Vector2.from_angle(plant["turn"] + i * 1.26) * r * 0.5
				Shapes.dot(self, spot, r * 0.3, leaf.lightened(0.1))
		elif plant["kind"] < 8:
			for i in 3:
				var tip := at + Vector2.from_angle(-PI * 0.5 + (i - 1) * 0.5) * r * 1.2
				draw_line(at, tip, leaf.darkened(0.15), 3.0 * u, true)
		else:
			var petal := FLOWERS[plant["tint"] % FLOWERS.size()]
			for i in 5:
				Shapes.dot(self, at + Vector2.from_angle(i * TAU / 5.0) * 4.0 * u, 3.2 * u, petal)
			Shapes.dot(self, at, 2.6 * u, Color("d98a2b"))


func _palm(at: Vector2, r: float, turn: float, leaf: Color) -> void:
	for i in 8:
		var way := Vector2.from_angle(turn + i * TAU / 8.0)
		var side := way.orthogonal() * r * 0.17
		var frond := PackedVector2Array([at, at + way * r * 0.55 + side, at + way * r * 1.25, at + way * r * 0.55 - side])
		var shadow := PackedVector2Array()
		for p in frond:
			shadow.append(p + Vector2(0.6, 1.0) * RaceTrack.PX)
		draw_colored_polygon(shadow, Color(0, 0, 0, 0.16))
		Shapes.polygon(self, frond, leaf.darkened(0.1 if i % 2 == 0 else 0.25))
	Shapes.dot(self, at, r * 0.16, Color("7a5a3a"))
