extends SceneTree
## Regression for a first playthrough on the starting spell bar. Follow the
## same next objective as the HUD. No teleportation or edits to simulation state.

const Run = preload("res://game/run.gd")
const HZ := 30
const DT := 1.0 / HZ
const MAX_SECONDS := 300

var run = Run.new()
var hits := 0
var casts := 0
var blinks := 0
var seconds := 0.0
var failures := 0


func _initialize() -> void:
	run.sound.connect(_count_action)
	for chapter in Run.Atlas.DISTRICTS.size():
		if chapter > 0:
			run.start(chapter)
		_expect(not run.won and not run.gate_open, "New district must start locked")
		_expect(run.seals_left().size() == run.map.seals.size(), "Missing seal on arrival")
		_walk_district()
		seconds += run.time
		print("%s | %.1fs | level %d | %d kills | %d relics | %d revives" % [
			Run.Atlas.DISTRICTS[chapter][0], run.time, run.level, run.kills,
			run.loot.size(), run.deaths,
		])
		_expect(run.won and run.gate_open, "Did not reach the open arch")
		_expect(run.seals_left().is_empty(), "Seal still standing")
		_expect(run.boss_dead, "District guardian survived")
		_expect(run.hp > 0 and run.pos.distance_to(run.map.exit_pos) < 2.1, "Invalid exit state")
		if failures:
			quit(1)
			return
	_expect(run.level > 1 and not run.loot.is_empty(), "Missing progression")
	_expect(casts > 0 and blinks > 0, "Missing combat or traversal input")
	print("Campaign | %.1fs | %d casts | %d blinks | %d hits | %d failures" % [
		seconds, casts, blinks, hits, failures,
	])
	quit(1 if failures else 0)


func _walk_district() -> void:
	var next_cast := 0.0
	for frame in HZ * MAX_SECONDS:
		if run.won:
			return
		if run.hp <= 0:
			run.revive()
		var goal: Vector2 = run.guide()
		var direction: Vector2 = run.pos.direction_to(goal)
		if run.pos.distance_to(goal) < 0.5:
			direction = Vector2.ZERO
		var barrier := -1
		for hazard in run.map.hazards:
			var distance: float = run.pos.distance_to(hazard.p)
			if hazard.off or distance > 5.0:
				continue
			if hazard.kind == "gap":
				if distance < 3.1 and (hazard.p - run.pos).dot(direction) > 0.0:
					run.blink(direction)
			else:
				barrier = 0 if hazard.kind == "briar" else 1
		if run.time >= next_cast:
			if barrier >= 0 and run.cooldown[run.bar[barrier]] <= 0:
				run.cast(barrier)
				next_cast = run.time + 0.45
			elif _attack():
				next_cast = run.time + 0.45
		run.step(DT, direction)
		if not run.pos.is_finite() or not run.walkable(run.pos):
			_expect(false, "Left the walkable surface")
			return


func _attack() -> bool:
	var target = run.subject(run.pos, 8.6)
	if target == null:
		return false
	# Soak before lightning. Save the close-range gust for enemies in reach.
	for index in [1, 2, 0, 3]:
		if run.cooldown[run.bar[index]] > 0:
			continue
		if index == 3 and run.pos.distance_to(target.p) > 5.8:
			continue
		run.cast(index)
		return true
	return false


func _count_action(cue: String) -> void:
	if cue == "hurt":
		hits += 1
	elif cue == "blink":
		blinks += 1
	elif cue in Run.Book.SCHOOLS:
		casts += 1


func _expect(condition: bool, issue: String) -> void:
	if not condition:
		failures += 1
		push_error("%s in district %d at %s, after %.1fs. Objective %s, guide %s" % [
			issue, run.chapter + 1, run.pos, run.time, run.objective(), run.guide(),
		])
