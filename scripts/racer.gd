class_name Racer
extends Node2D
## The body of one animal: forces, grip, height, stamina and lap timing.
## It only reads three controls (throttle, brake, steer) plus sprint, so the
## player and the AI drive exactly the same physics.
##
## Each 1/120 s step:
##   1. push      muscle push that fades with speed (Hill's muscle curve)
##   2. grip      side force that builds with slip angle, peaks, then slides,
##                sharing one friction circle with push and braking
##   3. air       drag against the real air speed, so head wind, tail wind,
##                side wind and slipstream all come out of the same formula
##   4. ground    rolling friction, puddle water, grass
##   5. height    hops, glides and rope swings use gravity
## Top speed is not a hard cap. It is where the push and the drag balance.

signal lap_completed(racer: Racer, lap_time: float)

enum Mode { GROUND, SWING, GLIDE }

const G := AnimalData.GRAVITY
const MUSCLE_CURVE := 1.0         # bend of the Hill curve
const POST_REACH := 5.0           # metres from a post where a glider can grab it
const ROPE_REACH := 3.5           # metres from a rope end where a primate can grab it
const ROPE_DROP := 2.2            # metres of height lost and regained per swing
const HOP_CONTACT := 0.10         # seconds of foot contact per hop
const GLIDE_SLOPE := 0.16         # metres lost per metre flown
const GLIDE_DRAG := 0.33          # share of normal drag with the body stretched flat
const GLIDE_SLIDE_ANGLE := 0.30   # wings let go later than feet
const LOST_DISTANCE := 20.0       # metres from the centre line before a rescue

var data: Dictionary
var track: RaceTrack
var weather: Weather
var player_controlled := false
var driver: DriverAI
var kind := ""

# Body state: metres, metres per second, radians.
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var heading := 0.0
var yaw_rate := 0.0
var height := 0.0
var climb := 0.0                 # vertical speed
var mode := Mode.GROUND
var stamina := 1.0

# Controls for this step.
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var sprint := false

# Track position and timing.
var track_index := 0
var offset := 0.0
var lateral := 0.0
var distance := 0.0              # metres raced, negative on the grid
var laps_to_run := 3
var lap := 0
var lap_start := -1.0
var last_lap := 0.0
var best_lap := INF
var lap_times: Array[float] = []
var penalty := 0.0
var finished := false
var finish_time := 0.0

# Read by the HUD, the drawing and the AI.
var slide := 0.0                 # 0 = gripping, 1 = fully sliding
var force_long := 0.0            # m/s^2 felt forwards
var force_side := 0.0            # m/s^2 felt sideways
var draft := 0.0                 # 0 to 1, slipstream strength
var stride := 0.0                # metres travelled on foot, for leg animation
var bend_lag := 0.0              # 1 in a corner, fades to 0 after it
var art_scale := 1.0             # drawing size, bigger on the pick screen

var _rope := {}
var _rope_s := 0.0
var _rope_speed := 0.0
var _rope_cooldown := 0.0
var _post_cooldown := 0.0
var _hop_timer := 0.0
var _hop_air_time := 0.0
var _cut_time := 0.0
var _lost_time := 0.0
var _last_tile := -1


func setup(animal: Dictionary, p_track: RaceTrack, p_weather: Weather, laps: int, grid_back: float, grid_lateral: float, seed_value: int) -> void:
	data = animal
	kind = data["move"]
	track = p_track
	weather = p_weather
	laps_to_run = laps
	distance = -grid_back
	offset = fposmod(-grid_back, track.length)
	track_index = track.index_at(offset)
	lateral = grid_lateral
	pos = track.point_at(offset, lateral)
	heading = track.tangents[track_index].angle()
	driver = DriverAI.new(self, seed_value)


func speed() -> float:
	return vel.length()


func off_track() -> bool:
	return absf(lateral) > track.width * 0.5 + 0.3


func airborne() -> bool:
	return mode != Mode.GROUND or height > 0.05


## 0 to 1, how much puddle water the animal is standing in.
func water_depth() -> float:
	if kind == "fly" or mode != Mode.GROUND or off_track():
		return 0.0
	# Rain fills the puddles, a hot dry track shrinks them.
	return track.puddle_depth[track_index] * lerpf(0.75, 1.0, wetness())


func wetness() -> float:
	return weather.wetness_at(offset, lateral, track.width)


func surface_name() -> String:
	if mode == Mode.SWING:
		return "swing rope"
	if mode == Mode.GLIDE:
		return "gliding"
	if kind == "fly":
		return "flying"
	if off_track():
		return "grass"
	if water_depth() > 0.1:
		return "puddle"
	return "wet track" if wetness() > 0.3 else "dry track"


# ------------------------------------------------------------------ grip and speed right now

## Friction coefficient at this spot in this weather.
func grip_now() -> float:
	var mu: float = data["grip"]
	if mode == Mode.GLIDE:
		mu = data["glide_grip"]
	if kind == "fly" or mode == Mode.GLIDE:
		# In the air "grip" is how hard the wings can bank. Rain makes wings heavy.
		return mu * lerpf(1.0, data["wet_grip"], weather.rain)
	mu *= lerpf(1.0, data["wet_grip"], wetness())
	if off_track():
		mu *= AnimalData.GRASS_GRIP
	elif kind != "swim":
		mu *= lerpf(1.0, AnimalData.PUDDLE_GRIP, water_depth())
	return mu


## The speed this animal settles at here, in still air.
func top_speed_now() -> float:
	var v: float = data["top_speed"]
	var wet := weather.rain if kind == "fly" else wetness()
	v *= lerpf(1.0, data["wet_speed"], wet)
	if not data["sun_only_straight"] or track.is_bend[track_index] == 0:
		v *= lerpf(1.0, data["sun_speed"], weather.sun * (1.0 - wet))
	v *= lerpf(1.0, data["puddle_speed"], water_depth())
	return v


## Hill's muscle curve: strong push when slow, less and less when fast. The
## curve is scaled so that push equals drag exactly at top_speed_now().
func _muscle_push(v: float) -> float:
	var top := top_speed_now()
	var strength: float = data["accel"]
	var resist: float = data["drag"] * top * top
	if kind != "fly":
		resist += AnimalData.ROLLING_RESISTANCE * G
	var r := minf(resist / strength, 0.9)
	var zero_push_speed := top * (1.0 + r * MUSCLE_CURVE) / (1.0 - r)
	var x := clampf(v / zero_push_speed, 0.0, 1.0)
	var push := strength * (1.0 - x) / (1.0 + MUSCLE_CURVE * x)
	push *= 1.0 - float(data["bend_exit"]) * bend_lag
	push *= lerpf(0.72, 1.0, smoothstep(0.0, 0.35, stamina))
	if sprint and stamina > 0.05:
		push *= AnimalData.SPRINT_PUSH
	return push


# ------------------------------------------------------------------ one physics step

func physics_step(dt: float, others: Array[Racer], now: float) -> void:
	_rope_cooldown -= dt
	_post_cooldown -= dt
	if finished:
		throttle = 0.35
		brake = 0.0
		sprint = false
		driver.steer_only()
	elif not player_controlled:
		driver.drive(dt, others)
	if mode == Mode.SWING:
		_swing(dt)
	else:
		if kind == "swing":
			_try_rope()
		elif kind == "glide":
			_try_post()
		_move(dt, others)
	_update_stamina(dt)
	_update_track_position(dt, now)


func _move(dt: float, others: Array[Racer]) -> void:
	var fwd := Vector2.from_angle(heading)
	var side := Vector2(-fwd.y, fwd.x)
	var v_long := vel.dot(fwd)
	var v_side := vel.dot(side)
	var spd := vel.length()
	var gliding := mode == Mode.GLIDE

	var contact := _vertical_motion(dt, spd)
	var mu := grip_now()
	var limit := mu * G * contact    # the friction circle, m/s^2

	# 1. Push and brake.
	var push := 0.0
	if gliding:
		# No legs in the air. Diving trades height for speed instead.
		push = G * clampf(-climb / maxf(spd, 5.0), -0.35, 0.35)
	elif contact > 0.0:
		push = _muscle_push(v_long) * throttle * contact
	if kind == "fly" and v_long > top_speed_now() * 1.02:
		push = 0.0   # the Speed Governor: a tail wind cannot push past the cap
	var braking := brake * limit * (0.6 if gliding else 0.9) * signf(v_long)
	var along := push - braking
	if not gliding:
		along = clampf(along, -limit, limit)

	# 2. Side grip from the slip angle, inside what the friction circle has left.
	var slip_angle := atan2(v_side, maxf(absf(v_long), 1.0))
	var x := slip_angle / (GLIDE_SLIDE_ANGLE if gliding else float(data["slide_angle"]))
	var shape := sin(1.5 * atan(1.732 * x))    # 1 at the peak, 0.7 in a full slide
	var used := clampf(along / maxf(limit, 0.01), -1.0, 1.0)
	var across := -limit * shape * sqrt(1.0 - 0.85 * used * used)
	across = clampf(across, -absf(v_side) / dt, absf(v_side) / dt)
	slide = clampf(absf(x) - 1.0, 0.0, 1.0) if spd > 3.0 else 0.0
	var acc := fwd * along + side * across

	# 3. Air: drag acts against the air speed, not the ground speed.
	draft = _slipstream(others, fwd)
	var exposure: float = data.get("wind_in_glide", data["wind"]) if gliding else data["wind"]
	var air := vel - weather.wind * exposure
	var drag: float = data["drag"] * (1.0 - 0.45 * draft) * (GLIDE_DRAG if gliding else 1.0)
	acc -= air * air.length() * drag
	if kind == "fly" and v_long > top_speed_now() * 1.02:
		acc -= fwd * (v_long - top_speed_now()) * 2.0

	# 4. Ground friction, puddle water and grass, only while touching the ground.
	if contact > 0.0 and kind != "fly" and not gliding and spd > 0.1:
		var ground := AnimalData.ROLLING_RESISTANCE * G * contact
		ground += float(data["puddle_drag"]) * water_depth() * spd * spd * contact
		if off_track():
			ground += (1.0 + AnimalData.GRASS_DRAG * spd * spd) * contact
		acc -= vel / spd * minf(ground, spd / dt)

	force_long = lerpf(force_long, acc.dot(fwd), 0.05)
	force_side = lerpf(force_side, across, 0.05)
	vel += acc * dt
	if throttle <= 0.0 and vel.dot(fwd) < 0.0:
		vel -= fwd * vel.dot(fwd)    # braking stops you, it does not reverse you

	_turn(dt, mu, spd, slip_angle, contact)
	pos += vel * dt
	if not airborne():
		stride += spd * dt


## Turning: limited by agility when slow and by grip when fast. Heavy animals
## take longer to start and stop turning.
func _turn(dt: float, mu: float, spd: float, slip_angle: float, contact: float) -> void:
	var wanted := steer * fastest_turn(mu, spd)
	if slide > 0.0:
		wanted += slip_angle * 5.0 * slide    # the body swings back in line with a slide
	var response := 16.0 * pow(40.0 / float(data["mass"]), 0.35)
	if contact <= 0.0:
		response *= 0.4
	yaw_rate = move_toward(yaw_rate, wanted, response * dt)
	heading = wrapf(heading + yaw_rate * dt, -PI, PI)


## The turning rate at full lock. A little more than the grip can hold at speed,
## so holding the key too long starts a slide.
func fastest_turn(mu: float, spd: float) -> float:
	return minf(float(data["agility"]), 1.2 * mu * G / maxf(spd, 1.0) + 0.2)


# ------------------------------------------------------------------ height: hops and glides

## Moves the animal up and down. Returns how firmly it is in contact with what
## it pushes against: 1 = normal, 0 = nothing to push on.
func _vertical_motion(dt: float, spd: float) -> float:
	if kind == "fly":
		height = 1.0 + 0.12 * sin(distance * 0.35)
		return 1.0
	if mode == Mode.GLIDE:
		if climb > 0.0:
			climb -= G * dt                 # still rising from the post
		else:
			# Glide path: shallow, a bit flatter when braking to land.
			var sink := spd * GLIDE_SLOPE * (0.6 if brake > 0.0 else 1.0)
			climb = move_toward(climb, -sink, 6.0 * dt)
		height += climb * dt
		if height <= 0.0:
			height = 0.0
			climb = 0.0
			mode = Mode.GROUND
		return 1.0
	if kind != "hop":
		height = 0.0
		return 1.0

	# Hoppers. In the air there is no grip and no push. On landing the legs carry
	# more than body weight, so the average over a whole hop is still 1.
	if height > 0.0 or climb > 0.0:
		climb -= G * dt
		height += climb * dt
		if height > 0.0:
			return 0.0
		height = 0.0
		climb = 0.0
		_hop_timer = HOP_CONTACT
	_hop_timer -= dt
	var gain := (HOP_CONTACT + _hop_air_time) / HOP_CONTACT
	if _hop_timer <= 0.0 and spd > 2.0:
		# Long hops on straights, quick small hops when turning or braking.
		var turning := clampf(absf(steer) * 1.6 + brake, 0.0, 1.0)
		climb = lerpf(1.7, 0.35, turning)
		_hop_air_time = 2.0 * climb / G
	elif spd <= 2.0:
		_hop_air_time = 0.0
	return minf(gain, 4.0)


## Gliders: touching a post flings them up and forward, then they glide.
func _try_post() -> void:
	if _post_cooldown > 0.0 or finished or height > 3.0 or vel.length() < 6.0:
		return
	for post in track.posts:
		if absf(track.signed_gap(offset, post["offset"])) < 1.5 and pos.distance_to(post["pos"]) < POST_REACH:
			mode = Mode.GLIDE
			climb = 8.0
			height = maxf(height, 0.5)
			vel += Vector2.from_angle(heading) * float(data["post_boost"])
			_post_cooldown = 2.0
			return


## Primates: grab a rope by running past its entry.
func _try_rope() -> void:
	if _rope_cooldown > 0.0 or finished or vel.length() < 5.0:
		return
	for rope in track.ropes:
		if pos.distance_to(rope["pts"][0]) < ROPE_REACH:
			mode = Mode.SWING
			_rope = rope
			_rope_s = 0.0
			_rope_speed = vel.length()
			return


## Arm-over-arm swinging. Height is swapped for speed on the way down and back
## again on the way up, and the arms add a pull at the bottom of each swing.
func _swing(dt: float) -> void:
	var total: float = _rope["length"]
	var waves := TAU * track.rope_swings(_rope) / total
	var phase := _rope_s * waves
	var slope := -ROPE_DROP * 0.5 * waves * sin(phase)     # change of height per metre
	var pull := 5.0 * (1.0 - _rope_speed / float(data["rope_speed"])) * (1.0 - cos(phase))
	_rope_speed = maxf(4.0, _rope_speed + (-G * slope + pull) * dt)
	_rope_s += _rope_speed * dt
	height = 1.2 + ROPE_DROP * 0.5 * (1.0 + cos(phase))
	var old := pos
	pos = track.rope_point(_rope, _rope_s)
	if pos.distance_squared_to(old) > 0.000001:
		heading = lerp_angle(heading, (pos - old).angle(), 0.15)
	vel = Vector2.from_angle(heading) * _rope_speed
	yaw_rate = 0.0
	slide = 0.0
	force_long = -G * slope + pull
	force_side = 0.0
	if _rope_s >= total:
		# Swing round the last tree to face along the track. The sharper the
		# turn, the more speed is lost.
		var along := track.tangents[track.index_at(_rope["to"])].angle()
		var turn := absf(wrapf(along - heading, -PI, PI))
		heading = along
		vel = Vector2.from_angle(along) * _rope_speed * maxf(cos(turn * 0.8), 0.3)
		mode = Mode.GROUND
		height = 0.0
		_rope_cooldown = 3.0


# ------------------------------------------------------------------ slipstream and stamina

func _slipstream(others: Array[Racer], fwd: Vector2) -> float:
	var best := 0.0
	for o in others:
		if o == self:
			continue
		var to := o.pos - pos
		var gap := to.dot(fwd)
		if gap > 1.0 and gap < 14.0 and absf(to.cross(fwd)) < 1.0 + gap * 0.08:
			best = maxf(best, 1.0 - gap / 14.0)
	return best


## Below about 80% effort the animal recovers. Above it, the tank drains.
func _update_stamina(dt: float) -> void:
	var work := throttle * lerpf(0.55, 1.0, clampf(speed() / float(data["top_speed"]), 0.0, 1.0))
	if sprint:
		work *= 1.2
	if mode == Mode.GLIDE:
		work = 0.3
	elif mode == Mode.SWING:
		work = 0.6    # the arms work while the legs rest
	stamina = clampf(stamina + (0.65 - work * work) * dt / float(data["stamina"]), 0.0, 1.0)


# ------------------------------------------------------------------ where am I, laps, track limits

func _update_track_position(dt: float, now: float) -> void:
	var old_offset := offset
	if mode == Mode.SWING:
		# Progress on a rope runs evenly from its entry to its exit.
		var share := clampf(_rope_s / float(_rope["length"]), 0.0, 1.0)
		offset = fposmod(_rope["from"] + track.ahead(_rope["from"], _rope["to"]) * share, track.length)
		track_index = track.index_at(offset)
		lateral = _rope["entry_lateral"]
	else:
		var where := track.project(pos, track_index)
		track_index = where["index"]
		offset = where["offset"]
		lateral = where["lateral"]
	distance += track.signed_gap(old_offset, offset)

	if track.is_bend[track_index] == 1:
		bend_lag = 1.0
	else:
		bend_lag = maxf(0.0, bend_lag - dt / 2.5)

	if mode == Mode.GROUND:
		_check_track_limits(dt)
		var tile := int(offset / Weather.TILE_LENGTH)
		if tile != _last_tile and kind != "fly" and not off_track():
			weather.sweep(offset, lateral, track.width)
		_last_tile = tile

	if lap_start < 0.0 and distance >= 0.0:
		lap_start = now    # the clock for lap 1 starts at the line
	if not finished and distance >= (lap + 1) * track.length:
		_complete_lap(now)


func _complete_lap(now: float) -> void:
	last_lap = now - lap_start
	lap_start = now
	lap += 1
	best_lap = minf(best_lap, last_lap)
	lap_times.append(last_lap)
	if lap >= laps_to_run:
		finished = true
		finish_time = now + penalty
	lap_completed.emit(self, last_lap)


## Cutting the inside of a bend costs 1.5 s. Getting lost brings you back.
func _check_track_limits(dt: float) -> void:
	var inside := lateral * track.curvature[track_index] > 0.0
	if _rope_cooldown > 0.0:
		_cut_time = 0.0    # just let go of a rope, still running back to the track
	elif off_track() and inside and track.is_bend[track_index] == 1 and absf(lateral) > track.width * 0.5 + 1.5:
		if _cut_time >= 0.0:
			_cut_time += dt
			if _cut_time > 0.4:
				penalty += 1.5
				_cut_time = -1.0    # one penalty per cut
	elif not off_track():
		_cut_time = 0.0

	if absf(lateral) > LOST_DISTANCE:
		_lost_time += dt
		if _lost_time > 1.0:
			_lost_time = 0.0
			lateral = 0.0
			pos = track.point_at(offset, 0.0)
			vel = Vector2.ZERO
			heading = track.tangents[track_index].angle()
	else:
		_lost_time = 0.0


# ------------------------------------------------------------------ drawing

func _process(_delta: float) -> void:
	position = pos * RaceTrack.PX
	z_index = 2 if airborne() else 1
	queue_redraw()


func _draw() -> void:
	AnimalArt.draw_racer(self)
