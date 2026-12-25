class_name Jumper
extends Node2D
## One animal seen from the side. It only holds a pose; the long jump moves it.
## The node sits at the animal's feet and the animal looks to the right.

enum Pose { STAND, RUN, CROUCH, AIR, GLIDE, LAND }

var data: Dictionary
var pose := Pose.STAND
var stride := 0.0                # radians, one full leg cycle per turn
var flight := 0.0                # 0 at take-off, 1 at landing: moves the legs in the air
var wings := 0.0                 # 0 folded, 1 open
var squash := 1.0                # below 1 is flat and wide, above 1 is tall and thin
var tilt := 0.0                  # radians, nose up is negative
var unit := 48.0                 # pixels per body unit


## How stretched out the body is: long at take-off, tucked in the middle.
func stretch() -> float:
	return 1.0 - smoothstep(0.18, 0.5, flight)


## How far the feet reach forward for the landing.
func reach() -> float:
	return smoothstep(0.62, 0.92, flight)


func _draw() -> void:
	SideArt.draw_jumper(self)
