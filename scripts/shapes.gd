class_name Shapes
extends RefCounted
## Smooth-edged drawing helpers. Godot's plain circles and polygons have jagged
## edges in the Compatibility renderer, so everything is drawn through these.


static func dot(on: CanvasItem, at: Vector2, radius: float, colour: Color) -> void:
	on.draw_circle(at, radius, colour, true, -1.0, true)


## For solid colours only: a see-through colour would show its edge twice.
static func polygon(on: CanvasItem, points: PackedVector2Array, colour: Color) -> void:
	on.draw_colored_polygon(points, colour)
	var edge := points.duplicate()
	edge.append(points[0])
	on.draw_polyline(edge, colour, 1.0, true)
