extends SceneTree
## Exercise every location, including the optional paths the campaign skips.
## Each scenario isolates one mechanic. The campaign test covers live combat
## and progression with the same player moving between districts.

const Run = preload("res://game/run.gd")
const DT := 1. / 30.
const CROSSING_SPELL := {"briar":0, "flame":1, "gap":4}
var failures := 0
var checks := 0
var routes := 0
var springs := 0

func _initialize() -> void:
	for chapter in Run.Atlas.DISTRICTS.size():
		var game = Run.new(chapter)
		for entity in game.foes+game.jars+game.drops:
			_expect(game.walkable(entity.p,.45),"Obstacle covers a spawn at %s"%entity.p)
		_test_wards(game)
		_clear_arena(game)
		_test_springs(game)
		_test_routes(game)
	_test_attacks()
	_test_counters()
	print("Exploration | %d routes, %d springs, %d checks, %d failures" % [
		routes, springs, checks, failures])
	quit(1 if failures else 0)

func _expect(ok: bool, issue: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(issue)

func _clear_arena(game) -> void:
	for list in [game.foes, game.fields, game.jars, game.drops, game.missiles, game.jobs]:
		list.clear()
	game.refresh()
	game.hp = game.max_hp()
	game.immune = 0.

func _test_routes(game) -> void:
	var start := Vector2(0,5)
	for index in game.map.rooms.size():
		game.pin = index
		_expect(game.destination() == game.map.rooms[index], "Pin missed " + game.map.names[index])
		_walk(game, start, game.map.names[index])
	game.pin = -1
	_walk(game, start, Run.Atlas.DISTRICTS[game.chapter][0] + " arch")

func _walk(game, start: Vector2, place: String) -> void:
	game.pos = start
	for hazard in game.map.hazards:
		hazard.off = false
	var goal: Vector2 = game.destination()
	for step in 4000:
		if game.pos.distance_to(goal) < .6:
			routes += 1
			return
		var target: Vector2 = game.guide()
		if game.map.chart_route.is_empty():
			_expect(false, "No route to %s from %s" % [place, game.pos])
			return
		for hazard in game.map.hazards:
			if hazard.off or game.pos.distance_to(hazard.p) > 4.8:
				continue
			# Use a real crossing spell, without waiting for recharge between routes.
			game.refresh()
			game.slot(0, CROSSING_SPELL[hazard.kind])
			game.cast(0)
			_expect(hazard.off, "Failed to clear %s on route to %s" % [hazard.kind, place])
		var next: Vector2 = game.pos.move_toward(target, .24)
		if next == game.pos or not game.walkable(next, .3):
			_expect(false, "Blocked route to %s at %s toward %s" % [place, game.pos, target])
			return
		game.pos = next
	_expect(false, "Guide did not reach %s, ended at %s" % [place, game.pos])

func _test_wards(game) -> void:
	var boss = game.foes.filter(func(e): return e.elite).front()
	_expect(boss.kind == Run.WILD[game.chapter], "Wrong guardian in district %d" % game.chapter)
	game.damage_foe(boss, boss.max * 2., "star")
	_expect(boss.hp == boss.max, "Guardian took damage through the seals")
	for seal in game.foes.filter(func(e): return e.kind == "seal"):
		var place: String = game.map.names[seal.room]
		var guards = game.foes.filter(func(e): return e.id == seal.guard and e.keeper)
		_expect(guards.size() == 1 and guards.front().room == seal.room, "Missing keeper at " + place)
		if guards.is_empty():
			continue
		var keeper = guards.front()
		game.visited.append(seal.room)
		_expect(not game.can_travel(seal.room), "Active seal unlocked travel at " + place)
		game.damage_foe(seal, 10., "star")
		_expect(seal.guard == keeper.id and seal.hp > seal.max-10., "Ward failed at " + place)
		if seal.room == game.map.seals.front():
			game.impact(seal, Run.WARD[game.chapter], 1.)
			_expect(keeper.hp > 0. and seal.hp < seal.max-40., "Ward counter failed at " + place)
		else:
			game.damage_foe(keeper, keeper.max * 2., "earth")
		_expect(seal.guard == -1, "Seal still guarded at " + place)
		game.damage_foe(seal, seal.max, "fire")
		_expect(game.home == seal.p and game.can_travel(seal.room), "Missing checkpoint at " + place)
	_expect(game.seals_left().is_empty(), "Unexpected surviving seal")
	game.damage_foe(boss, boss.max * 4., "earth")
	_expect(game.boss_dead and game.destination() == game.map.exit_pos, "Guardian blocked the arch")

func _test_springs(game) -> void:
	for index in game.map.hidden:
		springs += 1
		var place: String = game.map.names[index]
		var spring: Vector2 = game.map.rooms[index]
		var old_max = game.max_hp()
		var old_level = game.level
		var old_gear = game.bonus(1)
		var old_keys = game.blessings.size()
		game.pos = spring + Vector2.RIGHT * 7.
		game.pin = index
		game.step(DT, Vector2.ZERO, false)
		_expect(index in game.visited and not game.can_travel(index), "Discovery activated " + place)
		game.pos = spring
		game.hp = 1.
		game.step(DT, Vector2.ZERO, false)
		_expect(game.explored(index) and game.pin == -1 and game.home == spring, "Spring missed " + place)
		# The chest can also equip a mantle, and the spring XP can level the hero.
		var gain = (game.level-old_level) * 11. + (game.bonus(1)-old_gear) * 1.5
		_expect(game.max_hp() == old_max + gain + 6., "Wrong blessing at " + place)
		_expect(game.hp == game.max_hp() and game.shield > 0., "Spring did not restore at " + place)
		_expect(game.loot.has((game.chapter*3+index)%12), "Missing spring chest at " + place)
		var xp = game.xp
		var foe = game.spawn("hound", spring + Vector2.DOWN * 4., index)
		game.step(DT, Vector2.ZERO, false)
		game.travel(0)
		_expect(game.in_danger and game.pos == spring, "Teleported out of combat at " + place)
		game.foes.erase(foe)
		game.step(DT, Vector2.ZERO, false)
		game.travel(0)
		_expect(game.pos == game.map.rooms.front(), "Blocked return from " + place)
		game.shoot(game.pos, Vector2.UP, 2.)
		game.travel(index)
		_expect(game.pos == game.map.rooms.front(), "Escaped an incoming missile at " + place)
		game.missiles.clear()
		game.delay(game.pos, "fire", 5., 1., .1)
		game.travel(index)
		_expect(game.pos == spring and game.room == index and game.jobs.is_empty(), "Travel to " + place)
		game.step(DT, Vector2.ZERO, false)
		_expect(game.blessings.size() == old_keys+1 and game.xp == xp, "Spring paid twice at " + place)
	var restored = Run.new()
	restored.restore(bytes_to_var(var_to_bytes(game.state())))
	for index in game.map.hidden:
		_expect(restored.can_travel(index), "Lost spring on reload at " + game.map.names[index])

func _test_attacks() -> void:
	var game = Run.new()
	for kind in ["crab", "hart", "drake", "manta", "weaver", "bishop"]:
		if kind == "bishop":
			game.start(5)
		_clear_arena(game)
		var enemy = game.spawn(kind, game.pos + Vector2.UP * (2. if kind == "crab" else 5.), 0)
		enemy.cd = 0.
		enemy.elite = kind == "bishop"
		if kind == "manta":
			game.field(game.pos + Vector2.LEFT * 4., "water", 3., -1.)
		game.step(DT, Vector2.ZERO, false)
		_expect(enemy.windup > 0. and game.hp == game.max_hp(), "Missing warning for " + kind)
		for frame in 50:
			if enemy.windup <= 0.:
				break
			game.step(DT, Vector2.ZERO, false)
		match kind:
			"hart":
				_expect(enemy.dash > 0., "Hart did not charge")
				game.impact(enemy, "nature", 1.)
				game.step(DT, Vector2.ZERO, false)
				_expect(enemy.dash == 0. and enemy.weak > 0., "Roots failed to interrupt charge")
			"drake":
				_expect(game.fields.any(func(f): return f.type == "embers"), "Drake left no embers")
			"manta":
				_expect(game.fields.filter(func(f): return f.type == "surge").size() == 2, "Surge missed water")
			"weaver":
				_expect(game.slowed > 0. and game.fields.front().type == "web", "Web failed to slow")
			"bishop":
				_expect(game.missiles.size() > 8, "Bishop did not cast a ring")
		if kind not in ["hart", "bishop"]:
			_expect(game.hp < game.max_hp(), "No damage from " + kind)

func _test_counters() -> void:
	var game = Run.new()
	_clear_arena(game)
	var counters = {
		"embers":["water","ice","wind"], "web":["fire","wind"],
		"surge":["earth","ice"], "thorn":["fire","void"]
	}
	for field in counters:
		for school in Run.Book.SCHOOLS:
			game.fields.clear()
			game.field(game.pos, field, 3., 4.)
			game.area(game.pos, school, 1., 3.)
			var removed = not game.fields.any(func(f): return f.type == field)
			_expect(removed == (school in counters[field]), "Wrong %s interaction with %s" % [field, school])
