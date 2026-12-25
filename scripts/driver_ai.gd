class_name DriverAI
extends RefCounted
## Drives one racer with the same controls a player has. It follows the racing
## line, brakes for the bends it can see coming, picks a side to overtake, and
## uses ropes and posts when its animal can.

const THINK_TIME := 1.0 / 30.0
const LOOK_FAR := 110.0          # metres it plans its braking over
const DEFENDED_GAP := 2.6        # sideways room it wants when passing

var me: Racer
var skill := 1.0
var _rng := RandomNumberGenerator.new()
var _think := 0.0
var _wander := 0.0
var _wander_goal := 0.0
var _wander_time := 0.0
var _dodge := 0.0
var _dodge_goal := 0.0


func _init(racer: Racer, seed_value: int) -> void:
	me = racer
	_rng.seed = seed_value
	skill = _rng.randf_range(0.965, 1.0)
	_think = _rng.randf() * THINK_TIME


func drive(dt: float, others: Array[Racer]) -> void:
	_think -= dt
	if _think > 0.0:
		return
	_think += THINK_TIME
	_wander_time -= THINK_TIME
	if _wander_time <= 0.0:
		_wander_time = _rng.randf_range(0.8, 2.0)
		_wander_goal = _rng.randf_range(-0.6, 0.6)
	_wander = lerpf(_wander, _wander_goal, 0.05)
	_plan_dodge(others)
	_steer()
	_choose_speed()


func steer_only() -> void:
	_steer()


# ------------------------------------------------------------------ steering

func _steer() -> void:
	var spd := me.speed()
	var look := 5.0 + spd * 0.45
	var at := me.offset + look
	var target := me.track.point_at(at, _lateral_goal(at))
	var to := target - me.pos
	var facing := me.vel.angle() if spd > 3.0 else me.heading
	var angle := wrapf(to.angle() - facing, -PI, PI)
	# The arc through the target, turned into a turning rate.
	var turn := 2.0 * sin(clampf(angle, -1.4, 1.4)) / maxf(to.length(), 1.0) * maxf(spd, 3.0)
	# Point the nose into the bend a little, so the grip has a slip angle to use.
	var lead := wrapf(me.heading - facing, -PI, PI)
	turn += clampf(turn * 0.05 - lead * 0.6, -0.5, 0.5)
	me.steer = clampf(turn / me.fastest_turn(me.grip_now(), spd), -1.0, 1.0)


func _lateral_goal(at: float) -> float:
	var track := me.track
	var room := track.width * 0.5 - AnimalData.BODY_RADIUS - 0.4
	var goal := track.line_lateral[track.index_at(at)] + _dodge + _wander
	if me.kind == "swing":
		for rope in track.ropes:
			var gap := track.ahead(me.offset, rope["from"])
			if gap < 45.0:
				var entry: float = rope["entry_lateral"]
				goal = lerpf(goal, clampf(entry, -room - 0.8, room + 0.8), smoothstep(45.0, 18.0, gap))
	elif me.kind == "glide":
		for post in track.posts:
			var gap := track.ahead(me.offset, post["offset"])
			if gap < 40.0:
				var reach: float = signf(post["lateral"]) * maxf(absf(post["lateral"]) - 3.0, 0.0)
				goal = lerpf(goal, reach, smoothstep(40.0, 15.0, gap))
	return clampf(goal, -room - 0.8, room + 0.8)


## If someone slower is in the way, move to the side with more room.
func _plan_dodge(others: Array[Racer]) -> void:
	_dodge_goal = 0.0
	var nearest := 14.0
	for o in others:
		if o == me or o.mode == Racer.Mode.SWING:
			continue
		var gap := me.track.signed_gap(me.offset, o.offset)
		if gap < -1.5 or gap > nearest:
			continue
		var beside := o.lateral - me.lateral
		if absf(beside) > DEFENDED_GAP + 0.4 or (gap > 3.0 and o.speed() > me.speed() + 0.5):
			continue
		nearest = maxf(gap, 0.5)
		var line := me.track.line_lateral[me.track.index_at(o.offset)]
		var pass_left := o.lateral - DEFENDED_GAP
		var pass_right := o.lateral + DEFENDED_GAP
		var room := me.track.width * 0.5 - 1.2
		var choice := pass_left if absf(pass_left - me.lateral) < absf(pass_right - me.lateral) else pass_right
		if choice < -room:
			choice = pass_right
		elif choice > room:
			choice = pass_left
		_dodge_goal = choice - line
	_dodge = lerpf(_dodge, _dodge_goal, 0.12)


# ------------------------------------------------------------------ speed

## The fastest speed right now that still leaves room to brake for every bend
## ahead: v^2 = v_bend^2 + 2 * braking * distance.
func _choose_speed() -> void:
	var track := me.track
	var spd := me.speed()
	var grip := me.grip_now() * Racer.G * 0.9 * skill
	var braking := grip * (0.5 if me.mode == Racer.Mode.GLIDE else 0.7)
	var goal := 99.0
	var d := 0.0
	while d < LOOK_FAR:
		var k := track.index_at(me.offset + d)
		var bend := absf(track.line_curvature[k])
		if bend > 0.004:
			goal = minf(goal, sqrt(grip / bend + 2.0 * braking * maxf(d - 2.0, 0.0)))
		d += 4.0
	var gap := goal - spd
	if gap > 0.0:
		me.throttle = clampf(gap * 0.8 + 0.3, 0.0, 1.0)
		me.brake = 0.0
	else:
		me.throttle = 0.0
		me.brake = clampf(-gap * 0.5, 0.0, 1.0)
	# Hold a pace it can keep up, sprint on clear straights and on the last lap.
	var last_lap := me.lap >= me.laps_to_run - 1
	if not last_lap:
		me.throttle = minf(me.throttle, lerpf(0.8, 1.0, smoothstep(0.3, 0.5, me.stamina)))
	var enough := me.stamina > (0.25 if last_lap else 0.6)
	me.sprint = enough and me.throttle > 0.95 and goal > spd + 4.0
