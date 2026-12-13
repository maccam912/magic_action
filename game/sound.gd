extends Node
## The musical beds share a 96-second loop. Raising the drum stem in combat
## keeps the beat intact even if the player briefly pauses or opens a menu.

const REGIONS := ["harbor","orchard","kiln","cavern","glass","summit"]
const BEASTS := ["crab","hart","drake","manta","weaver"]
const CUES := BEASTS + [
	"stride",
	"fire", "lightning", "ice", "water", "wind", "void", "earth", "nature",
	"blink", "hurt", "enemy", "kill", "loot", "level", "win", "ui", "star", "bell",
]
const GAINS := {
	"stride": 0.12, "crab": 0.39, "hart": 0.38, "drake": 0.39, "manta": 0.41, "weaver": 0.41,
	"blink": 0.50, "enemy": 0.35, "hurt": 0.55, "kill": 0.39, "loot": 0.38,
	"level": 0.56, "win": 0.62, "ui": 0.28, "star": 0.24, "bell": 0.52,
}
const MAX_VOICES := 14

var _samples := {}
var _voices: Array[AudioStreamPlayer] = []
var _last_played := {}
var _random := RandomNumberGenerator.new()
var _master := 1.0
var _tide: AudioStreamPlayer
var _pulse: AudioStreamPlayer
var _harbor: AudioStreamPlayer
var _region := 0
var _previous: AudioStreamPlayer
var _blend := 1.0
var _intro := 0.0
var _intensity := 0.0
var _fight_left := 0.0
var _victory_left := 0.0


func start() -> void:
	if _tide != null:
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_random.randomize()
	for cue in CUES:
		_samples[cue] = load("res://audio/%s.wav" % cue)
	for i in MAX_VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_voices.append(player)
	_tide = _layer("tide")
	_pulse = _layer("pulse")
	_harbor = _layer("harbor")
	for layer in [_tide, _pulse, _harbor]:
		layer.play()


func _layer(track: String) -> AudioStreamPlayer:
	var stream := load("res://audio/%s.ogg" % track) as AudioStreamOggVorbis
	stream.loop = true
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_linear = 0.0
	add_child(player)
	return player


func region(index: int) -> void:
	if index == _region:
		return
	_region = index
	if _previous:
		_previous.stop()
		_previous.queue_free()
	_previous = _harbor
	_harbor = _layer(REGIONS[index])
	_harbor.play()
	_blend = 0.0


func volume(value: float) -> void:
	_master = clampf(value, 0.0, 1.0)
	for voice in _voices:
		if voice.playing:
			voice.volume_linear = _master * float(voice.get_meta("gain", 0.0))
	if _tide != null:
		_mix()


func _process(delta: float) -> void:
	if _tide == null:
		return
	_intro = minf(_intro + delta, 1.0)
	_blend = minf(_blend + delta * 0.67, 1.0)
	if _previous and _blend >= 1.0:
		_previous.stop()
		_previous.queue_free()
		_previous = null
	_victory_left = maxf(_victory_left - delta, 0.0)
	_fight_left = maxf(_fight_left - delta, 0.0)
	if _fight_left > 0.0:
		_intensity = move_toward(_intensity, 1.0, delta * 1.5)
	else:
		_intensity = move_toward(_intensity, 0.0, delta * 0.42)
	_mix()


func _mix() -> void:
	var bed := _master * _intro
	var score := bed * (1.0 - minf(_victory_left, 1.0) * 0.76)
	_tide.volume_linear = score * 0.29
	_pulse.volume_linear = score * _intensity * 0.32
	_harbor.volume_linear = bed * 0.21 * _blend
	if _previous:
		_previous.volume_linear = bed * 0.21 * (1.0 - _blend)


func play(cue: String) -> void:
	if not _samples.has(cue):
		return
	if cue == "win":
		_victory_left = 5.4
		_fight_left = 0.0
	elif cue in BEASTS or cue in ["enemy", "hurt", "kill", "star"]:
		_fight_left = 4.5
	if _master <= 0.001:
		return
	# Merge simultaneous deaths and overlaps so area spells cannot stack peaks.
	var now := Time.get_ticks_msec()
	var cooldown := 145 if cue in BEASTS or cue in ["kill", "enemy", "hurt"] else 65
	if now - int(_last_played.get(cue, -1000)) < cooldown:
		return
	_last_played[cue] = now
	for voice in _voices:
		if voice.playing:
			continue
		var gain := float(GAINS.get(cue, 0.51))
		voice.stream = _samples[cue]
		voice.pitch_scale = 1.0 if cue in ["ui", "level", "win", "bell"] else _random.randf_range(0.95, 1.045)
		voice.set_meta("gain", gain)
		voice.volume_linear = _master * gain
		voice.play()
		return


func _exit_tree() -> void:
	if _tide == null:
		return
	for player: AudioStreamPlayer in get_children():
		player.stop()
		player.stream = null
	# On forced shutdown the driver still owns the last in-flight mix block.
	# Allow the audio thread to retire those playbacks before Godot tears down.
	var slot := AudioServer.get_bus_effect_count(0)
	var drained := AudioEffectCapture.new()
	AudioServer.add_bus_effect(0, drained, slot)
	var deadline := Time.get_ticks_msec() + 300
	while drained.get_frames_available() < 1024 and Time.get_ticks_msec() < deadline:
		OS.delay_msec(2)
	AudioServer.remove_bus_effect(0, slot)
