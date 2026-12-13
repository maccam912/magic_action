extends SceneTree
## Run after import in a visible window with real-time rendering and audio.
## godot --path . --script tools/benchmark.gd -- --test
## Times consecutive rendered frames on the wall clock. These include CPU work
## and presentation, unlike the optional GPU-only viewport timer.

const SIZE := Vector2i(1280, 720)
const WARMUP_US := 5_000_000
const SAMPLE_US := 15_000_000
const SPELLS := [1, 10, 8, 21] # Raincall, Stormglass, Sunfall, Cataclysm.
var intervals := PackedFloat64Array()
var gpu_times := PackedFloat64Array()
var game
var center: Vector2
var next_cast := 0.5
var spell_index := 0
var casts := 0
var min_foes := 999
var max_foes := 0

func _initialize() -> void:
	if "--test" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		push_error("Needs a graphical display and -- --test to protect saves.")
		quit(1)
		return
	_measure.call_deferred()

func _measure() -> void:
	root.size = SIZE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.opts.fps = 0
	game.opts.scale = 1.0
	game.start_game()
	var run = game.run
	# The first seal in the Cloister has six attackers and an objective. Use
	# high-cycle health and continuous immunity to keep the fight alive for
	# both warmup and measurement. Spells, AI and cooldowns are unmodified.
	run.level = 10
	run.cycle = 16
	run.start(4)
	center = run.map.rooms[1]
	run.pos = center + Vector2(0, 4)
	run.immune = 120.0
	for slot in SPELLS.size():
		run.slot(slot, SPELLS[slot])
	game.load_stage()
	game.open("play")
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await RenderingServer.frame_post_draw
	var pixels := Vector2i(root.get_texture().get_size())
	if pixels != SIZE or Engine.max_fps != 0 or DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		push_error("Expected uncapped 1280x720 rendering, got %s, cap %s, VSync %s" % [
			pixels, Engine.max_fps, DisplayServer.window_get_vsync_mode()])
		quit(1)
		return
	print("Vesperwake | %s | %s | %s | %s | uncapped | VSync off" % [
		RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_current_rendering_method(), pixels])
	print("Cloister seal, level 10, cycle 16, immune, orbiting with four spells and automatic staff fire")
	var begin := Time.get_ticks_usec()
	var sample_start := 0
	var last := begin
	var draw_calls := 0
	var movement := 0.0
	var previous: Vector2 = run.pos
	while true:
		_drive()
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if sample_start == 0:
			if now - begin >= WARMUP_US:
				sample_start = now
				last = now
				casts = 0
				min_foes = 999
				max_foes = 0
				previous = run.pos
			continue
		intervals.append((now - last) / 1000.0)
		last = now
		draw_calls += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		movement += previous.distance_to(run.pos)
		previous = run.pos
		var gpu := RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		if gpu > 0.0:
			gpu_times.append(gpu)
		if now - sample_start >= SAMPLE_US:
			break
	var elapsed := (last - sample_start) / 1_000_000.0
	var music: bool = game.sound._tide.playing and game.sound._pulse.playing and game.sound._harbor.playing
	print("Warmup %.2f s | sample %.2f s | %d frames | %.1f FPS | %d casts | %d–%d nearby foes | music %s" % [
		(sample_start - begin) / 1_000_000.0, elapsed, intervals.size(), intervals.size() / elapsed,
		casts, min_foes, max_foes, music])
	print("Mean %.1f draw calls/frame | %.1f m travelled" % [float(draw_calls) / intervals.size(), movement])
	_report("Wall frame", intervals)
	if not gpu_times.is_empty():
		_report("GPU viewport", gpu_times)
	else:
		print("GPU viewport timing unavailable on this driver.")
	if game.screen != "play" or not music or casts < 4 or min_foes < 1 or movement < 5 or draw_calls == 0:
		push_error("Benchmark combat was interrupted.")
		quit(1)
		return
	quit()

func _drive() -> void:
	var run = game.run
	game.moving_to = center + Vector2(0, 4).rotated(run.time * 1.3)
	if run.time < next_cast:
		return
	next_cast += 0.55
	for i in SPELLS.size():
		var slot := spell_index
		spell_index = (spell_index + 1) % SPELLS.size()
		if run.cooldown[SPELLS[slot]] <= 0:
			game.command("cast%d" % slot)
			casts += 1
			break
	var count := 0
	for foe in run.foes:
		if foe.kind != "seal" and run.pos.distance_to(foe.p) < 12:
			count += 1
	min_foes = mini(min_foes, count)
	max_foes = maxi(max_foes, count)

func _report(label: String, values: PackedFloat64Array) -> void:
	values.sort()
	var n := values.size()
	print("%s | p50 %.3f ms | p95 %.3f ms | p99 %.3f ms | n=%d" % [
		label, values[ceili(0.5*n)-1], values[ceili(0.95*n)-1], values[ceili(0.99*n)-1], n])
