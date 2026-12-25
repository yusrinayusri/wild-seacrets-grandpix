extends RefCounted
## "Track Example" from the design deck (slide 15), traced from Ammar's drawing.
##
## Everything is in metres. Scale used: 1 pixel of the slide = 0.3 m, which
## makes the track 14 m wide and one lap about 1,015 m.
## The drawing does not say which way the race goes. This file assumes
## clockwise (up from the start line). Set "reversed" to true to flip it.

const DATA := {
	"name": "Track Example",
	"width": 14.0,
	"reversed": false,
	# Centre line, starting at the start/finish line.
	"points": [
		Vector2(-167.05, -22.29), Vector2(-165.97, -34.18), Vector2(-164.91, -46.07), Vector2(-160.64, -57.17), Vector2(-153.71, -66.88),
		Vector2(-144.51, -74.41), Vector2(-133.32, -78.51), Vector2(-121.49, -79.98), Vector2(-109.77, -78.10), Vector2(-99.43, -72.19),
		Vector2(-90.23, -64.57), Vector2(-80.93, -57.08), Vector2(-70.89, -50.62), Vector2(-60.07, -45.56), Vector2(-48.54, -42.55),
		Vector2(-36.62, -42.06), Vector2(-24.76, -43.42), Vector2(-13.16, -46.25), Vector2(-2.00, -50.48), Vector2(8.69, -55.81),
		Vector2(19.02, -61.82), Vector2(29.46, -67.63), Vector2(40.07, -73.12), Vector2(51.03, -77.85), Vector2(62.45, -81.36),
		Vector2(74.19, -83.53), Vector2(86.12, -84.15), Vector2(98.05, -83.60), Vector2(109.77, -81.37), Vector2(121.09, -77.57),
		Vector2(131.88, -72.45), Vector2(142.04, -66.18), Vector2(151.51, -58.90), Vector2(160.00, -50.51), Vector2(166.47, -40.50),
		Vector2(170.22, -29.19), Vector2(172.05, -17.39), Vector2(171.33, -5.50), Vector2(168.24, 6.02), Vector2(161.85, 16.03),
		Vector2(151.60, 21.81), Vector2(139.81, 20.95), Vector2(129.94, 14.46), Vector2(123.80, 4.26), Vector2(118.94, -6.65),
		Vector2(112.86, -16.91), Vector2(103.43, -24.02), Vector2(91.81, -26.57), Vector2(80.05, -25.09), Vector2(70.43, -18.22),
		Vector2(64.92, -7.72), Vector2(63.42, 4.09), Vector2(65.47, 15.81), Vector2(70.35, 26.71), Vector2(76.30, 37.06),
		Vector2(82.86, 47.05), Vector2(87.95, 57.81), Vector2(87.34, 69.52), Vector2(79.50, 78.32), Vector2(68.56, 82.95),
		Vector2(56.69, 84.16), Vector2(44.75, 84.26), Vector2(32.81, 83.76), Vector2(20.91, 82.70), Vector2(9.06, 81.23),
		Vector2(-2.68, 79.01), Vector2(-13.91, 74.98), Vector2(-24.14, 68.85), Vector2(-33.35, 61.25), Vector2(-42.33, 53.37),
		Vector2(-52.17, 46.60), Vector2(-63.07, 41.79), Vector2(-74.84, 39.96), Vector2(-86.49, 42.14), Vector2(-97.08, 47.65),
		Vector2(-107.82, 52.85), Vector2(-119.50, 55.13), Vector2(-131.41, 54.54), Vector2(-142.82, 51.13), Vector2(-152.66, 44.43),
		Vector2(-160.45, 35.40), Vector2(-165.72, 24.73), Vector2(-168.80, 13.19), Vector2(-170.27, 1.36), Vector2(-169.01, -10.50),
	],
	# Water puddles, as metres along the centre line. They cover the full width.
	"puddles": [
		{"from": 309.1, "to": 377.8},
		{"from": 710.9, "to": 770.6},
	],
	# Swing ropes: primates only. Each is a path from its entry to its exit.
	"ropes": [
		[
			Vector2(-83.10, -67.67), Vector2(-68.10, -66.15), Vector2(-52.80, -66.15), Vector2(-37.50, -66.75), Vector2(-22.20, -67.88),
			Vector2(-6.90, -70.13), Vector2(8.40, -73.37), Vector2(23.70, -76.47), Vector2(39.00, -80.38),
		],
		[
			Vector2(63.30, 29.08), Vector2(53.10, 36.77), Vector2(42.90, 44.28), Vector2(32.70, 50.57), Vector2(22.50, 56.57),
			Vector2(12.30, 61.13), Vector2(2.10, 64.10), Vector2(-8.10, 65.47), Vector2(-18.30, 64.53),
		],
	],
	# Posts for gliders.
	"posts": [
		Vector2(-142.72, -66.89), Vector2(-83.72, -51.15), Vector2(-12.47, -38.55), Vector2(53.32, -70.18), Vector2(166.06, -13.33),
		Vector2(59.79, 16.24), Vector2(-32.05, 53.74), Vector2(-97.18, 41.35), Vector2(-163.64, 5.39),
	],
	# The original drawing, shown under the track with the G key.
	"reference_image": "res://tracks/track_example_drawing.png",
	"reference_rect": Rect2(-189.0, -99.0, 381.0, 204.0),
}
