class_name BalanceSim
extends RefCounted
## Races the 8 groups against each other without a window and prints how close
## they are. It follows the plan on the "Imbalance speed" slide:
##   1. full dry, 1 lap    2. full wet, 1 lap
##   3. changing weather, 20 laps: 25% dry, 25% rain, 25% drying, 25% windy
##
##   godot --headless --path . -- --sim                     normal test
##   godot --headless --path . -- --sim --races=40 --long=6 more races
##   godot --headless --path . -- --sim --seed=7            other random races
##   godot --headless --path . -- --sim --set=glider.top_speed=20.5   try a number
##
## The goal is 1 to 2 seconds between the fastest and slowest group per lap.

const DT := 1.0 / 120.0

var _groups: Array = []
var _track: RaceTrack


func run(track: RaceTrack) -> void:
	_track = track
	_groups = AnimalData.GROUPS.duplicate(true)
	var short_races := 24
	var long_races := 3
	var first_seed := 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--races="):
			short_races = int(arg.get_slice("=", 1))
		elif arg.begins_with("--long="):
			long_races = int(arg.get_slice("=", 1))
		elif arg.begins_with("--seed="):
			first_seed = int(arg.get_slice("=", 1)) * 1000
		elif arg.begins_with("--set="):
			_override(arg.trim_prefix("--set="))
	print("Track: %s, %.0f m a lap" % [track.track_name, track.length])
	var changing := [Weather.DRY, Weather.RAIN, Weather.DRYING, Weather.WINDY]
	_report("Full dry, 1 lap (%d races)" % short_races, _race_many(short_races, 1, [Weather.DRY], first_seed + 100))
	_report("Full wet, 1 lap (%d races)" % short_races, _race_many(short_races, 1, [Weather.RAIN], first_seed + 500))
	if long_races > 0:
		_report("Changing weather, 20 laps (%d races)" % long_races, _race_many(long_races, 20, changing, first_seed + 900))


## "glider.top_speed=20.5"
func _override(text: String) -> void:
	var id := text.get_slice(".", 0)
	var rest := text.trim_prefix(id + ".")
	for g: Dictionary in _groups:
		if g["id"] == id:
			g[rest.get_slice("=", 0)] = float(rest.get_slice("=", 1))


## Returns {group id: {laps, wins, places, penalties, quarters}}.
func _race_many(count: int, laps: int, plan: Array, first_seed: int) -> Dictionary:
	var out := {}
	for g: Dictionary in _groups:
		out[g["id"]] = {"laps": [], "wins": 0, "place": 0.0, "penalty": 0.0, "quarters": [[], [], [], []], "races": count}
	for n in count:
		var weather := Weather.new()
		weather.setup(_track, plan, first_seed + n)
		var racers := RaceEvent.make_grid(_track, weather, laps, first_seed + n, _groups)
		var now := 0.0
		var total := laps * _track.length
		while now < 120.0 * laps:
			now += DT
			var share := RaceEvent.share_of(racers, total)
			RaceEvent.step_race(racers, weather, share, now, DT)
			if racers.all(func(r: Racer) -> bool: return r.finished):
				break
		racers.sort_custom(func(a: Racer, b: Racer) -> bool:
			return (a.finish_time if a.finished else INF) < (b.finish_time if b.finished else INF))
		for i in racers.size():
			var r := racers[i]
			var row: Dictionary = out[r.data["id"]]
			row["laps"].append_array(r.lap_times)
			row["place"] += float(i + 1) / count
			row["penalty"] += r.penalty / count
			row["wins"] += 1 if i == 0 else 0
			for lap in r.lap_times.size():
				row["quarters"][lap * 4 / laps].append(r.lap_times[lap])
			if not r.finished:
				print("  %s did not finish (seed %d)" % [r.data["name"], first_seed + n])
			r.free()
	return out


func _report(title: String, results: Dictionary) -> void:
	print("\n%s" % title)
	var long: bool = results["agile_land"]["quarters"][1].size() > 0
	var head := "%-20s %9s %7s %6s %7s %8s" % ["Animal", "Avg lap", "Gap", "Wins", "Place", "Penalty"]
	if long:
		head += "    %7s %7s %7s %7s" % ["Dry", "Rain", "Drying", "Windy"]
	print(head)
	var averages: Array[float] = []
	for g: Dictionary in _groups:
		averages.append(_mean(results[g["id"]]["laps"]))
	var fastest: float = averages.min()
	for i in _groups.size():
		var row: Dictionary = results[_groups[i]["id"]]
		var line := "%-20s %9.2f %+7.2f %6d %7.1f %8.1f" % [_groups[i]["name"], averages[i], averages[i] - fastest, row["wins"], row["place"], row["penalty"]]
		if long:
			line += "    "
			for q: Array in row["quarters"]:
				line += "%7.2f " % _mean(q)
		print(line)
	print("Fastest to slowest group: %.2f s a lap" % (averages.max() - fastest))


static func _mean(values: Array) -> float:
	var total := 0.0
	for v: float in values:
		total += v
	return total / maxi(values.size(), 1)
