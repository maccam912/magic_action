extends SceneTree
## Decode bundled audio with the dummy driver. No sound device or API key needed.

const Sound = preload("res://game/sound.gd")
var failures := 0


func _initialize() -> void:
	# A failed resource load can abort a GDScript callback before quit().
	create_timer(10.0).timeout.connect(func(): quit(1))
	_run.call_deferred()


func _run() -> void:
	var sound = Sound.new()
	root.add_child(sound)
	sound.start()
	var count := sound.get_child_count()
	sound.start()
	_expect(sound.get_child_count() == count, "Starting audio twice duplicated the mix")
	for cue in Sound.CUES:
		var effect = sound._samples[cue]
		_expect(effect is AudioStreamWAV, "Missing effect " + cue)
		if effect:
			_check_decoding(cue, effect)
	for player in [sound._tide, sound._pulse, sound._harbor]:
		_expect(player.stream.loop and player.playing, "Background layer did not start looping")
		_check_decoding(player.stream.resource_path, player.stream)
	for i in range(1,Sound.REGIONS.size()):
		sound.region(i)
		sound._process(0.8)
		_expect(sound._harbor.playing and sound._harbor.stream.loop,"Missing regional ambience")
		_expect(sound._previous.playing and sound._previous.volume_linear>0.0,"Missing crossfade")
		_check_decoding(Sound.REGIONS[i],sound._harbor.stream)
		sound._process(1.0)
		await process_frame
		_expect(sound.get_child_count()==count,"Ambience players leaked across regions")
	_expect(is_equal_approx(sound._tide.stream.get_length(), sound._pulse.stream.get_length()),
			"The two musical stems have different lengths")
	sound._process(1.0)
	_expect(sound._pulse.volume_linear < 0.001, "Combat drum audible on startup")
	sound.play("enemy")
	sound._process(1.0)
	_expect(sound._pulse.volume_linear > 0.1, "Combat drum failed to enter")
	sound.play("win")
	sound._process(3.0)
	_expect(sound._pulse.volume_linear < 0.001, "Combat drum continued after victory")
	sound.volume(0.0)
	for voice in sound.get_children():
		if voice.playing:
			_expect(voice.volume_linear < 0.001, "Mute missed an active voice")
	sound.free()
	print("Audio | %d effects | 8 loops | %d failures" % [Sound.CUES.size(), failures])
	quit(1 if failures else 0)


func _check_decoding(cue: String, stream: AudioStream) -> void:
	var playback := stream.instantiate_playback()
	playback.start()
	var samples := playback.mix_audio(1.0, 8192)
	playback.stop()
	var peak := 0.0
	for sample in samples:
		peak = maxf(peak, sample.length_squared())
	_expect(peak > 0.00001 and peak < 2.0, "Invalid or silent samples in " + cue)


func _expect(condition: bool, problem: String) -> void:
	if not condition:
		failures += 1
		push_error(problem)
