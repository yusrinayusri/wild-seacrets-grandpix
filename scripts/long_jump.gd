class_name LongJumpEvent
extends Node2D
## Runs the long jump, seen from the side. The numbers and the scoring are in
## long_jump_rules.gd; this file is the flow, the controls and the camera.
##
##   READY -> RUN (tap on the beat) -> AIM (the last steps, in slow motion)
##   -> PUSH (onto the board and push off) -> FLY -> LANDED
##   and after the last jump -> RESULTS

signal left                      # the player wants to go back and pick again

enum Phase { READY, RUN, AIM, PUSH, FLY, LANDED, RESULTS }

const HUD := preload("res://scripts/long_jump_hud.gd")
const STAGE := preload("res://scripts/long_jump_stage.gd")
const METRE := 105.0             # pixels per metre
const POINTER_MIN := 130.0       # the aim pointer stays this far from the animal,
const POINTER_MAX := 330.0       # in pixels, so small hand movements stay small
const KEY_AIM_SPEED := 25.0      # degrees per second with Up and Down
const AIM_STOP := 0.35           # metres before the board where the slow steps end
const BRAKE := 0.07              # seconds, how quickly the slow motion sets in
const CROUCH_TIME := 0.2         # seconds on the board before the feet leave it
const FOUL := -1.0

var phase := Phase.READY
var player_group := 0            # index in AnimalData.GROUPS, -1 = watch the AI
var active_id := ""              # the animal jumping now
var attempts := LongJumpRules.ATTEMPTS
var attempt := 0
var marks: Dictionary[String, Array] = {}   # id -> metres of each jump, or FOUL
var run := LongJumpRules.RunUp.new()
var angle := LongJumpRules.ANGLE_MIN
var aim_left := 0.0
var aimed := false               # has the player moved the aim yet?
var pointer := Vector2(POINTER_MAX, 0)      # the mouse aim, in pixels from the animal
var flown := 0.0                 # 0 to 1, how much of the jump is done
var last_jump := {}              # {metres, run, angle, foul}
var time_scale := 1

var _jumper: Jumper
var _stage: Node2D
var _camera: Camera2D
var _speaker: AudioStreamPlayer
var _tick := Sounds.tone(880.0, 0.05, 0.35)
var _good := Sounds.tone(1320.0, 0.09, 0.45)
var _bad := Sounds.tone(220.0, 0.12, 0.4)
var _whoosh := Sounds.tone(300.0, 0.7, 0.35, 2.5)
var _slow_down := Sounds.tone(620.0, 0.8, 0.35, 0.25)
var _heart := Sounds.tone(75.0, 0.16, 0.9, 0.6)
var _thud := Sounds.tone(110.0, 0.25, 0.8, 0.5)
var _rng := RandomNumberGenerator.new()
var _path := PackedVector2Array()
var _path_step := 0.0            # points of the path for each second on screen
var _phase_time := 0.0
var _push_from := 0.0
var _last_beat := 0
var _ai_tap := 0.0
var _ai_angle := 0.0
var _ai_skill := 0.8


func _ready() -> void:
	_rng.randomize()
	_stage = STAGE.new()
	_stage.event = self
	add_child(_stage)
	_jumper = Jumper.new()
	_jumper.z_index = 5
	add_child(_jumper)
	_camera = Camera2D.new()
	add_child(_camera)
	_speaker = AudioStreamPlayer.new()
	_speaker.max_polyphony = 4
	add_child(_speaker)
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud: Control = HUD.new()
	hud.event = self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if get_tree().current_scene == self:
		begin(7)    # this scene was run on its own with F6


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## group is the player's animal, or -1 to watch every animal jump once.
func begin(group: int) -> void:
	player_group = group
	attempts = LongJumpRules.ATTEMPTS if group >= 0 else 1
	attempt = 0
	marks.clear()
	for animal in AnimalData.GROUPS:
		marks[animal["id"]] = []
	_prepare(AnimalData.GROUPS[maxi(group, 0)]["id"])
	_camera.position = _camera_goal()


func watching() -> bool:
	return player_group < 0


func animal() -> Dictionary:
	return AnimalData.get_group(active_id)


## Puts an animal at the start of the runway.
func _prepare(id: String) -> void:
	active_id = id
	run = LongJumpRules.RunUp.new()
	angle = LongJumpRules.ANGLE_MIN
	_last_beat = 0
	_ai_skill = _rng.randf()
	_ai_tap = LongJumpRules.ai_tap_time(run, _ai_skill, _rng)
	_ai_angle = LongJumpRules.ai_angle(id, _ai_skill, _rng)
	_jumper.data = animal()
	_jumper.tilt = 0.0
	_jumper.stride = 0.0
	_jumper.flight = 0.0
	_jumper.wings = 0.0
	_jumper.squash = 1.0
	flown = 0.0
	_jumper.pose = Jumper.Pose.STAND
	_jumper.position = Vector2(run.at * METRE, 0)
	_stage.refresh()
	_go(Phase.READY)


func _go(next: Phase) -> void:
	phase = next
	_phase_time = 0.0
	# The mouse is hidden only while it is needed for the flick.
	var needs_mouse := not watching() and (phase == Phase.RUN or phase == Phase.AIM)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if needs_mouse else Input.MOUSE_MODE_VISIBLE


func _play(sound: AudioStreamWAV) -> void:
	_speaker.stream = sound
	_speaker.play()


# ------------------------------------------------------------------ each step

func _physics_process(delta: float) -> void:
	if active_id == "":
		return
	for i in time_scale:
		_step(delta)


func _step(dt: float) -> void:
	_phase_time += dt
	match phase:
		Phase.READY:
			if watching() and _phase_time > 0.8:
				_go(Phase.RUN)
		Phase.RUN:
			_step_run(dt)
		Phase.AIM:
			_step_aim(dt)
		Phase.PUSH:
			_step_push()
		Phase.FLY:
			_step_fly(dt)
		Phase.LANDED:
			_step_landed()
			if watching() and _phase_time > 2.2:
				_next()


func _step_run(dt: float) -> void:
	run.advance(dt)
	if watching() and run.time >= _ai_tap:
		run.tap()
		_ai_tap = LongJumpRules.ai_tap_time(run, _ai_skill, _rng)
	var beat := int(run.time / LongJumpRules.BEAT)
	if beat > _last_beat:
		_last_beat = beat
		_play(_tick)
	var stride_before := _jumper.stride
	_jumper.pose = Jumper.Pose.RUN
	_jumper.stride += dt * _stride_speed()
	_jumper.position.x = run.at * METRE
	if int(_jumper.stride / PI) != int(stride_before / PI):
		_stage.dust(_jumper.position.x, 4)
	if run.at >= -LongJumpRules.SLOW_FROM:
		aimed = false
		pointer = Vector2(POINTER_MAX, 0).rotated(-deg_to_rad(angle))
		aim_left = LongJumpRules.AIM_TIME
		_stage.dust(_jumper.position.x, 14)
		_play(_slow_down)
		_go(Phase.AIM)


## Radians per second that the legs turn at the speed of this run-up.
func _stride_speed() -> float:
	return lerpf(7.0, 17.0, run.share)


## The last steps before the board. The animal keeps running, but so slowly
## that there is time to choose the angle.
func _step_aim(dt: float) -> void:
	var beats_before := int(aim_left)
	aim_left -= dt
	if int(aim_left) != beats_before and aim_left > 0.0:
		_play(_heart)
	var fast := run.share * LongJumpRules.TOP_SPEED
	var steps := LongJumpRules.SLOW_FROM - AIM_STOP
	var slow := maxf(steps - fast * BRAKE, 0.5) / LongJumpRules.AIM_TIME
	var speed := slow + maxf(fast - slow, 0.0) * exp(-_phase_time / BRAKE)
	_jumper.position.x = minf(_jumper.position.x + speed * dt * METRE, -AIM_STOP * METRE)
	_jumper.stride += dt * _stride_speed() * speed / fast
	if watching():
		angle = move_toward(angle, _ai_angle, dt * 30.0)
		if is_equal_approx(angle, _ai_angle) and _phase_time > 2.0:
			_push_off()
		return
	var turn := float(Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S))
	if turn != 0.0:
		aimed = true
		angle = clampf(angle + turn * KEY_AIM_SPEED * dt, LongJumpRules.ANGLE_MIN, LongJumpRules.ANGLE_MAX)
		pointer = Vector2.from_angle(-deg_to_rad(angle)) * pointer.length()
	if aim_left > 0.0:
		return
	if aimed:
		_push_off()
	else:
		last_jump = {"metres": FOUL, "run": run.share, "angle": angle, "foul": true}
		_jumper.pose = Jumper.Pose.STAND
		_play(_bad)
		_land()


## The angle is chosen: back to full speed, onto the board.
func _push_off() -> void:
	_push_from = _jumper.position.x
	_go(Phase.PUSH)


func _step_push() -> void:
	var metres := -_push_from / METRE
	var run_time := clampf(metres / (run.share * LongJumpRules.TOP_SPEED), 0.1, 0.4)
	if _phase_time < run_time:
		_jumper.position.x = lerpf(_push_from, 0.0, _phase_time / run_time)
		_jumper.stride += _stride_speed() * LongJumpRules.STEP
		return
	# Down into a crouch, like a spring.
	var down := minf((_phase_time - run_time) / CROUCH_TIME, 1.0)
	_jumper.position.x = 0.0
	_jumper.pose = Jumper.Pose.CROUCH
	_jumper.squash = lerpf(1.0, 0.7, sin(down * PI * 0.5))
	_jumper.tilt = -deg_to_rad(angle) * 0.35 * down
	if down >= 1.0:
		_take_off()


func _take_off() -> void:
	var metres := LongJumpRules.distance(active_id, run.share, angle)
	last_jump = {"metres": metres, "run": run.share, "angle": angle, "foul": false}
	_path = LongJumpRules.flight(active_id, metres, angle)
	var real_time := _path.size() * LongJumpRules.STEP
	var show_time := clampf(real_time * LongJumpRules.JUMP_SLOWER, LongJumpRules.JUMP_TIME_MIN, LongJumpRules.JUMP_TIME_MAX)
	_path_step = _path.size() / show_time
	flown = 0.0
	_stage.start_trail()
	_stage.dust(0.0, 26)
	_play(_whoosh)
	_go(Phase.FLY)


func _step_fly(dt: float) -> void:
	var last := _path.size() - 1
	var exact := minf(_phase_time * _path_step, last)
	var i := mini(int(exact), last - 1)
	var at := _path[i].lerp(_path[i + 1], exact - i)
	var way := _path[i + 1] - _path[i]
	flown = exact / last
	_jumper.position = Vector2(at.x, -at.y) * METRE
	_jumper.stride += dt * 5.0
	_jumper.flight = flown
	# Stretches like a rubber band off the board, then goes back to normal.
	_jumper.squash = 1.0 + 0.16 * exp(-_phase_time * 5.0) - 0.46 * exp(-_phase_time * 30.0)
	var winged := float(LongJumpRules.GROUPS[active_id]["glide"]) > 0.0
	var gliding := winged and way.y < 0.0
	_jumper.pose = Jumper.Pose.GLIDE if gliding else Jumper.Pose.AIR
	if winged and flown > 0.12:
		_jumper.wings = move_toward(_jumper.wings, 1.0, dt * 3.0)
	# Nose follows the path, and levels out to land on the feet.
	var nose := -way.angle() * 0.6 * (1.0 - smoothstep(0.75, 1.0, flown))
	_jumper.tilt = lerp_angle(_jumper.tilt, nose, 1.0 - exp(-dt * 12.0))
	if exact >= last:
		_jumper.tilt = 0.0
		_stage.splash(at.x)
		_play(_thud)
		_land()


## Sinks into the sand, springs back up, then stands.
func _step_landed() -> void:
	if last_jump["foul"]:
		return
	_jumper.pose = Jumper.Pose.LAND if _phase_time < 0.55 else Jumper.Pose.STAND
	_jumper.wings = 0.0
	_jumper.squash = 1.0 - 0.36 * exp(-_phase_time * 6.0) * cos(_phase_time * 15.0)


## Writes the mark. While you play, the others take their jump of this round too.
func _land() -> void:
	marks[active_id].append(last_jump["metres"])
	if not watching():
		for other in AnimalData.GROUPS:
			var id: String = other["id"]
			if id != active_id:
				marks[id].append(LongJumpRules.ai_jump(id, _rng)["metres"])
	_go(Phase.LANDED)
	_stage.refresh()


func _next() -> void:
	if watching():
		var i := AnimalData.GROUPS.find(animal()) + 1
		if i < AnimalData.GROUPS.size():
			_prepare(AnimalData.GROUPS[i]["id"])
			return
	else:
		attempt += 1
		if attempt < attempts:
			_prepare(active_id)
			return
	_go(Phase.RESULTS)


# ------------------------------------------------------------------ scores

func best_of(id: String) -> float:
	var best := 0.0
	for metres: float in marks[id]:
		best = maxf(best, metres)
	return best


## Animal ids, best jump first. A tie is settled by the next best jump, as in
## real long jump.
func ranking() -> Array[String]:
	var order: Array[String] = []
	order.assign(marks.keys())
	order.sort_custom(func(a: String, b: String) -> bool:
		var jumps_a := marks[a].duplicate()
		var jumps_b := marks[b].duplicate()
		jumps_a.sort()
		jumps_b.sort()
		while not jumps_a.is_empty() and not jumps_b.is_empty():
			var top_a: float = jumps_a.pop_back()
			var top_b: float = jumps_b.pop_back()
			if not is_equal_approx(top_a, top_b):
				return top_a > top_b
		return a < b)
	return order


# ------------------------------------------------------------------ controls

func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and phase == Phase.AIM and not watching():
		_move_pointer(motion.relative)
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		if phase == Phase.AIM or phase == Phase.LANDED or phase == Phase.READY:
			_press_space()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_SPACE:
			_press_space()
		KEY_ENTER, KEY_KP_ENTER:
			if phase == Phase.RESULTS:
				left.emit()
			elif phase == Phase.READY or phase == Phase.LANDED:
				_press_space()
		KEY_R:
			begin(player_group)
		KEY_T:
			if watching():
				time_scale = {1: 2, 2: 4, 4: 1}[time_scale]
		KEY_ESCAPE:
			left.emit()


## The mouse moves a pointer around the animal, and the jump goes that way.
func _move_pointer(by: Vector2) -> void:
	pointer += by
	pointer = pointer.normalized() * clampf(pointer.length(), POINTER_MIN, POINTER_MAX)
	var aim := rad_to_deg(Vector2(pointer.x, -pointer.y).angle())
	if aim < -90.0:
		aim = LongJumpRules.ANGLE_MAX    # below and behind the animal
	angle = clampf(aim, LongJumpRules.ANGLE_MIN, LongJumpRules.ANGLE_MAX)
	pointer = Vector2.from_angle(-deg_to_rad(angle)) * pointer.length()
	# A nudge of the mouse is not aiming yet, so a stray click does nothing.
	aimed = aimed or angle > LongJumpRules.ANGLE_MIN + 2.0


func _press_space() -> void:
	if watching():
		return
	match phase:
		Phase.READY:
			_go(Phase.RUN)
		Phase.RUN:
			var before := run.perfect_taps
			run.tap()
			if run.perfect_taps > before:
				_play(_good)
			elif run.word_time == run.time:
				_play(_bad)
		Phase.AIM:
			# A late tap from the run-up must not start the jump by accident.
			if aimed and _phase_time > 0.5:
				_push_off()
		Phase.LANDED:
			if _phase_time > 0.4:
				_next()


# ------------------------------------------------------------------ camera

func _zoom_goal() -> float:
	match phase:
		Phase.AIM, Phase.PUSH:
			return 1.25
		Phase.FLY:
			return lerpf(1.25, 1.0, _way_to_mark())
	return 1.0


## 0 at the board, 1 when the animal is over the 12 m mark.
func _way_to_mark() -> float:
	return clampf(_jumper.position.x / METRE / LongJumpRules.MARK, 0.0, 1.0)


## How fast the world around the animal moves: 1 is normal.
func world_speed() -> float:
	match phase:
		Phase.AIM:
			return 0.1
		Phase.FLY:
			return 0.5
	return 1.0


## Where the animal's feet are, in pixels.
func feet() -> Vector2:
	return _jumper.position


## Keeps the ground low on the screen. The view follows the run-up, then
## stops where the whole sand pit fits.
func _camera_goal() -> Vector2:
	var half := get_viewport_rect().size.x * 0.5 / METRE
	var x := _jumper.position.x / METRE + half * 0.42 / _zoom_goal()
	if phase == Phase.AIM or phase == Phase.PUSH:
		x = _jumper.position.x / METRE + half * 0.26 / _zoom_goal()
	elif phase == Phase.FLY:
		# Moves along with the animal, but slower, so it always flies forward on
		# the screen.
		x = lerpf(half * 0.26 / 1.25, half - 1.9, _way_to_mark())
	elif phase == Phase.LANDED or phase == Phase.RESULTS:
		x = half - 1.9
	return Vector2(x * METRE, -230.0 / _zoom_goal())


func _process(delta: float) -> void:
	if active_id == "":
		return
	var smooth := 1.0 - exp(-delta * (2.5 if phase == Phase.LANDED else 7.0))
	_camera.position = _camera.position.lerp(_camera_goal(), smooth)
	_camera.zoom = _camera.zoom.lerp(Vector2.ONE * _zoom_goal(), smooth)
	_jumper.queue_redraw()
	_stage.follow(_camera.position.x)
