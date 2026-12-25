class_name AnimalData
extends RefCounted
## The speed table: one animal for each of the 8 animation groups.
##
## Everyone passes the Shrink Gate, so all racers have the same body size.
## Only the numbers below and the group's movement style make them different.
##
##   about        one line for the pick screen
##   move         movement style, handled in racer.gd:
##                run, swing (ropes), crawl, swim, fly, glide (posts), hop
##   top_speed    m/s on a dry straight. This is the main balancing number.
##   accel        push from a standing start, m/s^2
##   grip         friction coefficient on a dry track (1.0 = can corner at 1 g)
##   slide_angle  radians of side-slip before the grip breaks away
##   agility      fastest turning rate, rad/s
##   mass         kg after shrinking. Decides who wins a shove.
##   drag         air drag, a = drag * speed^2
##   stamina      seconds of flat-out effort in the tank
##   bend_exit    share of the push that is missing just after a corner
##   wet_grip     grip multiplier on a fully wet track
##   wet_speed    top speed multiplier on a fully wet track
##   sun_speed    top speed multiplier in full sun on a dry track
##   sun_only_straight   true = sun_speed only counts on straights
##   puddle_speed top speed multiplier inside a puddle
##   puddle_drag  how hard puddle water holds this animal back (0 = not at all)
##   wind         how much of the wind reaches this animal (0 to 1)
## Only for some groups:
##   rope_speed   m/s a primate swings up to on a rope
##   post_boost   m/s a glider gains from a post
##   glide_grip   how hard a glider can turn in the air, like grip
##   wind_in_glide   replaces "wind" while gliding

const GROUPS: Array[Dictionary] = [
	{
		"id": "agile_land", "name": "Clouded Leopard", "group": "Agile land", "move": "run",
		"about": "Fast on straights, slow out of corners",
		"color": Color("e0a94a"),
		"top_speed": 26.0, "accel": 9.5, "grip": 1.18, "slide_angle": 0.15, "agility": 3.0,
		"mass": 40.0, "drag": 0.0042, "stamina": 13.0, "bend_exit": 0.30,
		"wet_grip": 0.86, "wet_speed": 0.98, "sun_speed": 1.0, "sun_only_straight": false,
		"puddle_speed": 0.90, "puddle_drag": 0.0060, "wind": 0.25,
	},
	{
		"id": "heavy_land", "name": "Malayan Tapir", "group": "Heavy land", "move": "run",
		"about": "Fastest on straights, wins every shove",
		"color": Color("3b3b42"),
		"top_speed": 27.5, "accel": 8.0, "grip": 1.10, "slide_angle": 0.13, "agility": 2.3,
		"mass": 95.0, "drag": 0.0038, "stamina": 18.0, "bend_exit": 0.40,
		"wet_grip": 0.89, "wet_speed": 0.98, "sun_speed": 1.0, "sun_only_straight": false,
		"puddle_speed": 0.92, "puddle_drag": 0.0045, "wind": 0.15,
	},
	{
		"id": "primate", "name": "Siamang", "group": "Primates", "move": "swing",
		"about": "Slow on foot, takes the rope shortcuts",
		"color": Color("2b2422"),
		"top_speed": 19.4, "accel": 7.2, "grip": 1.05, "slide_angle": 0.16, "agility": 3.0,
		"mass": 30.0, "drag": 0.0045, "stamina": 18.0, "bend_exit": 0.0,
		"wet_grip": 0.82, "wet_speed": 0.98, "sun_speed": 1.0, "sun_only_straight": false,
		"puddle_speed": 0.90, "puddle_drag": 0.0060, "wind": 0.25,
		"rope_speed": 25.0,
	},
	{
		"id": "crawling_bug", "name": "Atlas Beetle", "group": "Crawling bugs", "move": "crawl",
		"about": "Best push and best turning",
		"color": Color("4d5a32"),
		"top_speed": 22.5, "accel": 11.5, "grip": 1.25, "slide_angle": 0.22, "agility": 3.8,
		"mass": 25.0, "drag": 0.0046, "stamina": 13.0, "bend_exit": -0.15,
		"wet_grip": 0.89, "wet_speed": 0.98, "sun_speed": 1.02, "sun_only_straight": true,
		"puddle_speed": 0.90, "puddle_drag": 0.0060, "wind": 0.20,
	},
	{
		"id": "fish", "name": "Betta (Aqua Suit)", "group": "Fishes", "move": "swim",
		"about": "Fast in puddles, best in rain",
		"color": Color("3d6be0"),
		"top_speed": 23.6, "accel": 9.0, "grip": 1.05, "slide_angle": 0.17, "agility": 3.0,
		"mass": 28.0, "drag": 0.0044, "stamina": 14.0, "bend_exit": 0.0,
		"wet_grip": 0.90, "wet_speed": 1.0, "sun_speed": 0.98, "sun_only_straight": false,
		"puddle_speed": 1.35, "puddle_drag": 0.0, "wind": 0.25,
	},
	{
		"id": "flyer", "name": "Rhinoceros Hornbill", "group": "Flying", "move": "fly",
		"about": "Ignores puddles, but wind pushes it",
		"color": Color("26262b"),
		"top_speed": 24.0, "accel": 8.5, "grip": 1.08, "slide_angle": 0.20, "agility": 2.7,
		"mass": 26.0, "drag": 0.0040, "stamina": 17.0, "bend_exit": 0.0,
		"wet_grip": 0.93, "wet_speed": 0.97, "sun_speed": 1.0, "sun_only_straight": false,
		"puddle_speed": 1.0, "puddle_drag": 0.0, "wind": 0.85,
	},
	{
		"id": "glider", "name": "Colugo", "group": "Gliders", "move": "glide",
		"about": "Slow on foot, flies from post to post",
		"color": Color("8d7a66"),
		"top_speed": 22.6, "accel": 8.6, "grip": 1.15, "slide_angle": 0.17, "agility": 2.8,
		"mass": 22.0, "drag": 0.0046, "stamina": 15.0, "bend_exit": 0.0,
		"wet_grip": 0.94, "wet_speed": 0.97, "sun_speed": 1.0, "sun_only_straight": false,
		"puddle_speed": 0.90, "puddle_drag": 0.0060, "wind": 0.25,
		"wind_in_glide": 0.85, "post_boost": 6.0, "glide_grip": 1.8,
	},
	{
		"id": "hopper", "name": "Malayan Horned Frog", "group": "Hoppers", "move": "hop",
		"about": "Moves in jumps, no grip in the air",
		"color": Color("a87b45"),
		"top_speed": 23.5, "accel": 9.0, "grip": 1.05, "slide_angle": 0.17, "agility": 3.0,
		"mass": 20.0, "drag": 0.0044, "stamina": 14.0, "bend_exit": 0.0,
		"wet_grip": 0.90, "wet_speed": 0.98, "sun_speed": 1.0, "sun_only_straight": false,
		"puddle_speed": 0.95, "puddle_drag": 0.0060, "wind": 0.25,
	},
]

# Physical constants shared by every racer.
const GRAVITY := 9.81
const BODY_RADIUS := 0.9           # metres, the same for everyone
const ROLLING_RESISTANCE := 0.03   # ground friction while moving, share of weight
const GRASS_GRIP := 0.62           # grip multiplier off the track
const GRASS_DRAG := 0.018          # extra drag off the track, a = drag * speed^2
const PUDDLE_GRIP := 0.88          # grip multiplier in deep puddle water
const RESTITUTION := 0.25          # bounce when two racers touch
const CONTACT_FRICTION := 0.15     # sideways rub when two racers touch
const SPRINT_PUSH := 1.15          # extra push while sprinting


static func get_group(id: String) -> Dictionary:
	for animal in GROUPS:
		if animal["id"] == id:
			return animal
	return {}
