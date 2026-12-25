class_name RaceEvent
extends Node2D
## Runs a race: builds the track and the 8 racers, steps the physics, handles
## contact between racers, the camera and the keys.

signal left                      # the player wants to go back and pick again

const TRACK_FILE := preload("res://tracks/track_example.gd")
const HUD := preload("res://scripts/hud.gd")
const SCENERY := preload("res://scripts/scenery.gd")
const SURFACE_VIEW := preload("res://scripts/surface_view.gd")
const DT := 1.0 / 120.0

# "plan" lists the weather. Each entry gets an equal share of the race.
const RACE_TYPES: Array[Dictionary] = [
	{"name": "Changing weather", "laps": 4, "plan": [Weather.DRY, Weather.RAIN, Weather.DRYING, Weather.WINDY]},
	{"name": "Full dry", "laps": 3, "plan": [Weather.DRY]},
	{"name": "Full wet", "laps": 3, "plan": [Weather.RAIN]},
	{"name": "Windy", "laps": 3, "plan": [Weather.WINDY]},
	{"name": "Long race", "laps": 20, "plan": [Weather.DRY, Weather.RAIN, Weather.DRYING, Weather.WINDY]},
]

var track: RaceTrack
var weather := Weather.new()
var racers: Array[Racer] = []
var race_type := RACE_TYPES[0]
var laps := 4
var race_time := 0.0
var countdown := 3.0
var time_scale := 1
var player_group := 0            # index in AnimalData.GROUPS, -1 = watch the AI
var follow_group := -1           # while watching: -1 = follow the leader
var close_up := true             # false = show the whole track
var focus: Racer                 # the racer the camera and the HUD follow

var _camera: Camera2D
var _surface: Node2D
var _seed := 0


func _ready() -> void:
	track = RaceTrack.new()
	track.load_data(TRACK_FILE.DATA)
	add_child(track)
	var scenery: Node2D = SCENERY.new()
	scenery.scatter(track)
	add_child(scenery)
	_surface = SURFACE_VIEW.new()
	_surface.track = track
	_surface.weather = weather
	add_child(_surface)
	_camera = Camera2D.new()
	add_child(_camera)
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud: Control = HUD.new()
	hud.race = self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_seed = randi() % 100000
	if get_tree().current_scene == self:
		begin(0, 0)    # this scene was run on its own with F6


## group is the player's animal, or -1 to watch the AI.
func begin(group: int, type_index: int) -> void:
	player_group = group
	race_type = RACE_TYPES[type_index]
	start_race()
	_camera.position = focus.pos * RaceTrack.PX


func start_race() -> void:
	for r in racers:
		r.queue_free()
	_seed += 1
	race_time = 0.0
	countdown = 3.0
	laps = race_type["laps"]
	weather.setup(track, race_type["plan"], _seed)
	racers = make_grid(track, weather, laps, _seed)
	for r in racers:
		add_child(r)
	follow_group = -1
	for r in racers:
		r.player_controlled = player_group >= 0 and r.data["id"] == AnimalData.GROUPS[player_group]["id"]
	_update_focus()


## Two by two on the grid, in a random order.
static func make_grid(p_track: RaceTrack, p_weather: Weather, p_laps: int, seed_value: int, groups: Array = AnimalData.GROUPS) -> Array[Racer]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var order := range(groups.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: int = order[i]
		order[i] = order[j]
		order[j] = swap
	var grid: Array[Racer] = []
	for slot in order.size():
		var r := Racer.new()
		var back := 4.0 + slot * 3.0
		var side := -3.0 if slot % 2 == 0 else 3.0
		r.setup(groups[order[slot]], p_track, p_weather, p_laps, back, side, seed_value * 31 + slot)
		grid.append(r)
	return grid


## The player's animal, or while watching the leader or a chosen animal.
func _update_focus() -> void:
	var group := player_group if player_group >= 0 else follow_group
	focus = standings()[0]
	for r in racers:
		if group >= 0 and r.data["id"] == AnimalData.GROUPS[group]["id"]:
			focus = r


# ------------------------------------------------------------------ physics loop

func _physics_process(delta: float) -> void:
	if racers.is_empty():
		return
	if countdown > 0.0:
		countdown -= delta
		return
	_read_player_keys()
	for i in time_scale:
		race_time += DT
		step_race(racers, weather, race_share(), race_time, DT)


## One physics step for everybody. The balance test uses this same function.
static func step_race(all: Array[Racer], p_weather: Weather, share: float, now: float, dt: float) -> void:
	p_weather.update(dt, share)
	for r in all:
		r.physics_step(dt, all, now)
	_resolve_contacts(all)


## How far the leader is through the race, 0 to 1.
func race_share() -> float:
	return share_of(racers, laps * track.length)


static func share_of(all: Array[Racer], total: float) -> float:
	var best := 0.0
	for r in all:
		best = maxf(best, r.distance)
	return clampf(best / total, 0.0, 0.9999)


## Shoving: racers are discs with mass. The lighter one is moved more.
static func _resolve_contacts(all: Array[Racer]) -> void:
	var reach := AnimalData.BODY_RADIUS * 2.0
	for i in all.size():
		var a := all[i]
		if a.mode == Racer.Mode.SWING:
			continue
		for j in range(i + 1, all.size()):
			var b := all[j]
			if b.mode == Racer.Mode.SWING or absf(a.height - b.height) > 1.2:
				continue
			var apart := b.pos - a.pos
			var gap := apart.length()
			if gap >= reach or gap < 0.0001:
				continue
			var n := apart / gap
			var mass_a: float = a.data["mass"]
			var mass_b: float = b.data["mass"]
			var share_a := mass_b / (mass_a + mass_b)
			a.pos -= n * (reach - gap) * share_a
			b.pos += n * (reach - gap) * (1.0 - share_a)
			var closing := (b.vel - a.vel).dot(n)
			if closing >= 0.0:
				continue
			var impulse := -(1.0 + AnimalData.RESTITUTION) * closing / (1.0 / mass_a + 1.0 / mass_b)
			var t := Vector2(-n.y, n.x)
			var rub := clampf((b.vel - a.vel).dot(t), -1.0, 1.0) * impulse * AnimalData.CONTACT_FRICTION
			a.vel -= (n * impulse - t * rub) / mass_a
			b.vel += (n * impulse - t * rub) / mass_b


# ------------------------------------------------------------------ player and camera

func _read_player_keys() -> void:
	for r in racers:
		if not r.player_controlled:
			continue
		var left := Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)
		var right := Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)
		r.throttle = 1.0 if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W) else 0.0
		r.brake = 1.0 if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S) else 0.0
		# Ease the key into the turn so a tap is a small correction.
		r.steer = move_toward(r.steer, float(right) - float(left), 0.06)
		r.sprint = Input.is_key_pressed(KEY_SHIFT)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
			follow_group = key.keycode - KEY_1
		KEY_0:
			follow_group = -1
		KEY_ESCAPE:
			left.emit()
		KEY_ENTER, KEY_KP_ENTER:
			if all_finished():
				left.emit()
		KEY_T:
			time_scale = {1: 2, 2: 4, 4: 1}[time_scale]
		KEY_C:
			close_up = not close_up
		KEY_G:
			track.toggle_drawing()
			_surface.visible = not _surface.visible
		KEY_R:
			start_race()


func _process(delta: float) -> void:
	if racers.is_empty():
		return
	_update_focus()
	var smooth := 1.0 - exp(-6.0 * delta)
	var zoom := 1.1
	var goal := (focus.pos + focus.vel * 0.45) * RaceTrack.PX
	if not close_up:
		# Fit the whole track to the right of the standings.
		var area := track.bounds()
		var view := get_viewport_rect().size
		var room := Rect2(560, 10, view.x - 570, view.y - 280)
		zoom = minf(room.size.x / area.size.x, room.size.y / area.size.y) / RaceTrack.PX
		goal = area.get_center() * RaceTrack.PX - (room.get_center() - view * 0.5) / zoom
	for r in racers:
		r.scale = Vector2.ONE if close_up else Vector2(2.5, 2.5)
	_camera.zoom = _camera.zoom.lerp(Vector2(zoom, zoom), smooth)
	_camera.position = _camera.position.lerp(goal, smooth)


func all_finished() -> bool:
	return racers.all(func(r: Racer) -> bool: return r.finished)


## Finished racers by time, then everyone else by distance.
func standings() -> Array[Racer]:
	var order := racers.duplicate()
	order.sort_custom(func(a: Racer, b: Racer) -> bool:
		if a.finished and b.finished:
			return a.finish_time < b.finish_time
		if a.finished != b.finished:
			return a.finished
		return a.distance > b.distance)
	return order
