extends Node2D
## Draws the wet tiles as a dark sheen over the track.

var track: RaceTrack
var weather: Weather
var _timer := 0.0


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.4
		queue_redraw()


func _draw() -> void:
	if weather == null or weather.tiles.is_empty():
		return
	var columns := weather.tiles.size() / Weather.LANES
	var px := RaceTrack.PX
	for c in columns:
		var k0 := track.index_at(track.length * c / columns)
		var k1 := track.index_at(track.length * ((c + 1) % columns) / columns)
		for lane in Weather.LANES:
			var wet := weather.tiles[c * Weather.LANES + lane]
			if wet < 0.05:
				continue
			var a := (float(lane) / Weather.LANES - 0.5) * track.width
			var b := (float(lane + 1) / Weather.LANES - 0.5) * track.width
			draw_colored_polygon(PackedVector2Array([
				(track.pts[k0] + track.normals[k0] * a) * px, (track.pts[k0] + track.normals[k0] * b) * px,
				(track.pts[k1] + track.normals[k1] * b) * px, (track.pts[k1] + track.normals[k1] * a) * px,
			]), Color(0.16, 0.2, 0.42, 0.34 * wet))
