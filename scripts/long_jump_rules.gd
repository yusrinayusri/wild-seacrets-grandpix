class_name LongJumpRules
extends RefCounted
## Every rule and number of the long jump, from the "Long Jump" slide and the
## proposal. Change the feel of the event here.
##
##   distance = reach of the group * run-up score * angle score

const MARK := 12.0               # the metre mark to aim for
const ATTEMPTS := 3              # jumps each, the best one counts

# Run-up: tap on the beat.
const RUNWAY := 36.0             # metres from the start to the take-off board
const TOP_SPEED := 10.0          # m/s, the same for everyone after the Shrink Gate
const START_SHARE := 0.2         # share of top speed while jogging off
const BEAT := 0.5                # seconds between beats
const PERFECT := 0.09            # seconds early or late that still count as perfect
const TAP_GAIN := 0.125          # share of top speed won by a perfect tap
const TAP_LOSS := 0.05           # share of the current speed lost by any other tap

# Take-off: the last steps are in slow motion, and that is when you aim.
const SLOW_FROM := 3.0           # metres before the board where it starts
const AIM_TIME := 6.0            # seconds of slow motion
const ANGLE_FREE := 5.0          # degrees off the best angle that still score 100%
const ANGLE_LOSS := 0.02         # share lost per degree after that (10% per 5 degrees)
const ANGLE_MIN := 5.0
const ANGLE_MAX := 85.0

## angle = best take-off angle, reach = metres with a perfect jump,
## glide = metres flown forward per metre of height lost (0 = no wings).
const GROUPS: Dictionary[String, Dictionary] = {
	"agile_land": {"angle": 35.0, "reach": 12.0, "glide": 0.0},
	"heavy_land": {"angle": 35.0, "reach": 8.4, "glide": 0.0},     # 70% of agile land
	"primate": {"angle": 35.0, "reach": 9.0, "glide": 0.0},        # 75% of agile land
	"crawling_bug": {"angle": 50.0, "reach": 12.0, "glide": 4.5},  # flying bug: opens its wings
	"fish": {"angle": 40.0, "reach": 12.0, "glide": 0.0},
	"flyer": {"angle": 20.0, "reach": 12.0, "glide": 8.0},
	"glider": {"angle": 50.0, "reach": 12.0, "glide": 4.5},
	"hopper": {"angle": 20.0, "reach": 13.0, "glide": 0.0},        # signature event
}

# How shaky the AI is, from a poor try (first number) to a great one (second).
const AI_TAP_ERROR: Array[float] = [0.13, 0.11]     # seconds
const AI_ANGLE_ERROR: Array[float] = [13.0, 11.0]    # degrees

# How the jump is shown. It does not change the distance.
const JUMP_SLOWER := 2.0         # times slower than real life
const JUMP_TIME_MIN := 2.2       # shortest and longest time in the air on screen,
const JUMP_TIME_MAX := 4.0       # in seconds

const GRAVITY := 9.81
const STEP := 1.0 / 120.0


## 0 to 1. Full marks close to the best angle, then 10% less per 5 degrees.
static func angle_score(id: String, angle: float) -> float:
	var off := absf(angle - float(GROUPS[id]["angle"]))
	return clampf(1.0 - maxf(off - ANGLE_FREE, 0.0) * ANGLE_LOSS, 0.0, 1.0)


static func distance(id: String, run_score: float, angle: float) -> float:
	return float(GROUPS[id]["reach"]) * run_score * angle_score(id, angle)


## The path through the air, one point per STEP, in metres from the board with
## y upwards. It is a real throw under gravity: the take-off speed is solved so
## that the landing matches the distance from the rules.
static func flight(id: String, metres: float, angle: float) -> PackedVector2Array:
	var glide: float = GROUPS[id]["glide"]
	var goal := maxf(metres, 0.3)
	var slow := 0.0
	var fast := 60.0
	for i in 40:
		var speed := (slow + fast) * 0.5
		var path := _throw(speed, angle, glide)
		if path[path.size() - 1].x < goal:
			slow = speed
		else:
			fast = speed
	return _throw(fast, angle, glide)


static func _throw(speed: float, angle: float, glide: float) -> PackedVector2Array:
	var vel := Vector2.from_angle(deg_to_rad(angle)) * speed
	var at := Vector2.ZERO
	var path := PackedVector2Array([at])
	while path.size() < 2000:
		vel.y -= GRAVITY * STEP
		if glide > 0.0:
			vel.y = maxf(vel.y, -vel.x / glide)    # wings hold the fall to a slope
		var next := at + vel * STEP
		if next.y <= 0.0:
			path.append(at.lerp(next, at.y / maxf(at.y - next.y, 0.0001)))
			break
		at = next
		path.append(at)
	return path


## An AI jump without showing it.
static func ai_jump(id: String, rng: RandomNumberGenerator) -> Dictionary:
	var skill := rng.randf()
	var run := RunUp.new()
	var next_tap := ai_tap_time(run, skill, rng)
	while run.at < -SLOW_FROM:
		run.advance(STEP)
		if run.time >= next_tap:
			run.tap()
			next_tap = ai_tap_time(run, skill, rng)
	var angle := ai_angle(id, skill, rng)
	return {"metres": distance(id, run.share, angle), "run": run.share, "angle": angle}


## When the AI will tap for the coming beat. Its timing is a little off.
static func ai_tap_time(run: RunUp, skill: float, rng: RandomNumberGenerator) -> float:
	return run.next_beat_time() + clampf(rng.randfn(0.0, lerpf(AI_TAP_ERROR[0], AI_TAP_ERROR[1], skill)), -0.2, 0.2)


static func ai_angle(id: String, skill: float, rng: RandomNumberGenerator) -> float:
	var error := clampf(rng.randfn(0.0, lerpf(AI_ANGLE_ERROR[0], AI_ANGLE_ERROR[1], skill)), -20.0, 20.0)
	return clampf(float(GROUPS[id]["angle"]) + error, ANGLE_MIN, ANGLE_MAX)


## The run-up: position, speed and how well each beat was hit.
class RunUp:
	var at := -RUNWAY            # metres, 0 is the take-off board
	var share := START_SHARE     # share of top speed, and the run-up score
	var time := 0.0
	var word := ""               # how the last tap went, for the screen
	var word_time := -9.0
	var perfect_taps := 0
	var _judged := 1             # beats 0 and 1 are the lead-in

	func advance(dt: float) -> void:
		time += dt
		at += share * TOP_SPEED * dt
		# Half a beat too late means the beat was missed.
		if time > (_judged + 1.5) * BEAT:
			_judged += 1
			_lose("Missed")

	func next_beat_time() -> float:
		return (_judged + 1) * BEAT

	func tap() -> void:
		var beat := roundi(time / BEAT)
		var off := time - beat * BEAT
		if beat <= 1:
			return               # still in the lead-in
		if beat <= _judged:
			_lose("Extra tap")
			return
		_judged = beat
		if absf(off) <= PERFECT:
			share = minf(share + TAP_GAIN, 1.0)
			perfect_taps += 1
			_say("Perfect")
		else:
			_lose("Too early" if off < 0.0 else "Too late")

	func _lose(why: String) -> void:
		share = maxf(share * (1.0 - TAP_LOSS), START_SHARE)
		_say(why)

	func _say(what: String) -> void:
		word = what
		word_time = time
