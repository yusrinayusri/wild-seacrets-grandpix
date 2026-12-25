class_name Weather
extends RefCounted
## Sky, wind and the wetness of the track surface.
##
## The track is split into small tiles. Rain fills every tile. Sun and wind dry
## them, and tiles dry faster where animals keep running, so a dry line forms
## on the racing line after the rain.

const TILE_LENGTH := 6.0   # metres along the track
const LANES := 5           # tiles across the track
const PASS_DRYING := 0.012  # share of a tile's water swept away by one racer

const DRY := {"name": "Sunny (dry)", "rain": 0.0, "sun": 1.0, "wind": 0.0}
const RAIN := {"name": "Raining (wet)", "rain": 1.0, "sun": 0.0, "wind": 1.0}
const DRYING := {"name": "Drying track", "rain": 0.0, "sun": 0.35, "wind": 1.0}
const WINDY := {"name": "Windy", "rain": 0.0, "sun": 0.3, "wind": 9.0}

var phase := DRY
var rain := 0.0
var sun := 1.0
var wind := Vector2.ZERO        # m/s, with gusts
var wind_direction := 0.0       # radians, the way the wind blows towards
var plan: Array = []            # phases shared equally over the race
var tiles := PackedFloat32Array()

var _columns := 0
var _tile_step := 1.0
var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _gust_a := 0.0
var _gust_b := 0.0


func setup(track: RaceTrack, race_plan: Array, seed_value: int) -> void:
	plan = race_plan
	_rng.seed = seed_value
	wind_direction = _rng.randf_range(-PI, PI)
	_gust_a = _rng.randf_range(0.0, TAU)
	_gust_b = _rng.randf_range(0.0, TAU)
	_columns = maxi(1, int(track.length / TILE_LENGTH))
	_tile_step = track.length / _columns
	tiles.resize(_columns * LANES)
	_time = 0.0
	phase = plan[0]
	rain = phase["rain"]
	sun = phase["sun"]
	tiles.fill(1.0 if phase == RAIN or phase == DRYING else 0.0)
	_update_wind()


## race_share is how far the leader is through the race, 0 to 1.
func update(dt: float, race_share: float) -> void:
	_time += dt
	phase = plan[clampi(int(race_share * plan.size()), 0, plan.size() - 1)]
	# The sky changes over about 10 seconds, not in one frame.
	rain = move_toward(rain, phase["rain"], dt * 0.1)
	sun = move_toward(sun, phase["sun"], dt * 0.1)
	_update_wind()
	var fill := 0.05 * rain * dt
	var dry := (0.003 + 0.012 * sun + 0.0008 * wind.length()) * (1.0 - rain) * dt
	for i in tiles.size():
		tiles[i] = clampf(tiles[i] + fill - dry * (tiles[i] + 0.05), 0.0, 1.0)


func _update_wind() -> void:
	var gust := 1.0 + 0.25 * sin(_time * 0.7 + _gust_a) + 0.15 * sin(_time * 1.9 + _gust_b)
	var drift := 0.35 * sin(_time * 0.11 + _gust_b)
	wind = Vector2.from_angle(wind_direction + drift) * float(phase["wind"]) * gust


func next_phase_name(race_share: float) -> String:
	var i := int(race_share * plan.size())
	return plan[i + 1]["name"] if i + 1 < plan.size() else ""


func _tile(offset: float, lateral: float, track_width: float) -> int:
	var column := int(offset / _tile_step) % _columns
	var lane := clampi(int((lateral / track_width + 0.5) * LANES), 0, LANES - 1)
	return column * LANES + lane


func wetness_at(offset: float, lateral: float, track_width: float) -> float:
	return tiles[_tile(offset, lateral, track_width)]


## Called when a racer on the ground moves into a new tile.
func sweep(offset: float, lateral: float, track_width: float) -> void:
	if rain < 0.2:
		tiles[_tile(offset, lateral, track_width)] *= 1.0 - PASS_DRYING


func average_wetness() -> float:
	var total := 0.0
	for t in tiles:
		total += t
	return total / tiles.size()
