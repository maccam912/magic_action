## Procedural posing of the skinned Blender rigs. All rest rotations
## are identity. Local -Z is forward, and the simulation controls facing.
extends Node3D

const BOOK = preload("res://game/grimoire.gd")
const ENAMEL = preload("res://art/figures/enamel.gdshader")
const RIGS = {
	"hero": preload("res://art/figures/hero.glb"),
	"thrall": preload("res://art/figures/thrall.glb"),
	"hound": preload("res://art/figures/hound.glb"),
	"warden": preload("res://art/figures/warden.glb"),
	"cantor": preload("res://art/figures/cantor.glb"),
	"bishop": preload("res://art/figures/bishop.glb"),
}
const CADENCE = {"hero": 15.8, "hound": 18.2, "warden": 8.1, "thrall": 11.2}
const WINDUP = {"hound": 0.4, "warden": 1.05, "thrall": 0.62, "cantor": 0.78, "bishop": 1.15}
const TRIM = [&"focus", &"mantle", &"charm"]
# Highest-impact affliction first. The colour tracks the spell palette and
# alpha controls how much of the original armour remains visible.
const CONDITIONS = [
	[&"ice", "ice", 0.94],
	[&"stun", "lightning", 0.71],
	[&"blind", "steam", 0.54],
	[&"burn", "burn", 0.69],
	[&"root", "nature", 0.49],
	[&"wet", "water", 0.53],
	[&"cold", "frost", 0.45],
	[&"weak", "void", 0.48],
]

var _kind: String
var _skeleton: Skeleton3D
var _bones := {}
var _paint: ShaderMaterial
var _gear := [-1, -1, -1]
var _time := 0.0
var _phase := 0.0
var _stride := 0.0
var _winding := 0.0
var _swing := 0.0
var _hit := 0.0
var _charge := 0.0
var _halo := 0.0
var _status := -1

func setup(kind: String) -> void:
	_kind = kind
	var model: Node3D = RIGS[kind].instantiate()
	add_child(model)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in _skeleton.get_bone_count():
		_bones[_skeleton.get_bone_name(i)] = i
	_paint = ShaderMaterial.new()
	_paint.shader = ENAMEL
	var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.material_override = _paint
	# Desynchronise nearby figures without consuming the encounter's random stream.
	if kind != "hero":
		_time = float(get_instance_id() % 151) * 0.138
		_phase = _time * 1.2

func adorn(gear: Array) -> void:
	for slot in 3:
		var id: int = gear[slot]
		if id != _gear[slot]:
			_gear[slot] = id
			var color := BOOK.color(BOOK.LOOT[id][2]) if id >= 0 else Color.TRANSPARENT
			_paint.set_shader_parameter(TRIM[slot], color)

func afflict(foe: Dictionary) -> void:
	var status := -1
	for i in CONDITIONS.size():
		if foe[CONDITIONS[i][0]] > 0.0:
			status = i
			break
	if status == _status:
		return
	_status = status
	var tint := Color.TRANSPARENT
	if status >= 0:
		tint = BOOK.color(CONDITIONS[status][1])
		tint.a = CONDITIONS[status][2]
	_paint.set_shader_parameter(&"ailment", tint)

func _turn(bone: StringName, pitch: float, yaw := 0.0, roll := 0.0) -> void:
	_skeleton.set_bone_pose_rotation(_bones[bone], Quaternion.from_euler(Vector3(pitch, yaw, roll)))

func _offset(y: float, z: float, x := 0.0) -> void:
	_skeleton.set_bone_pose_position(_bones[&"Root"], Vector3(x, y, z))

func animate(delta: float, moving: bool, cast_left: float, hurt_left: float, windup := 0.0) -> void:
	_time += delta
	_stride = move_toward(_stride, float(moving), delta * 8.0)
	_phase = fmod(_phase + delta * _stride * CADENCE.get(_kind, 0.0), TAU)
	# Draw back during the warning, snap forward on impact, and ease into recovery.
	var prep := 0.0
	if windup > 0.0:
		prep = smoothstep(0.0, 0.65, 1.0 - windup / float(WINDUP[_kind]))
	_winding = move_toward(_winding, prep, delta * (23.0 if cast_left > 0.0 else 7.0))
	var release := smoothstep(0.0, 0.243, cast_left)
	_swing = move_toward(_swing, release, delta * 18.0)
	var hit := smoothstep(0.0, 0.154, hurt_left)
	if hit != _hit:
		_hit = hit
		_paint.set_shader_parameter(&"hit", _hit)
	var charge := maxf(_winding, _swing)
	if charge != _charge:
		_charge = charge
		_paint.set_shader_parameter(&"charge", _charge)
	var breath := sin(_time * 2.66)
	match _kind:
		"hound":
			_bound(breath)
		"bishop", "cantor":
			_hover(delta, breath)
		_:
			_walk(breath)

func _walk(breath: float) -> void:
	var heavy := _kind == "warden"
	var hero := _kind == "hero"
	var step := sin(_phase) * _stride
	var reach := step * (0.56 if hero else 0.37)
	var lift := cos(_phase) * _stride * (0.81 if hero else 0.48)
	var stagger := _hit * (0.06 if heavy else 0.19)
	_turn(&"LegL", reach + maxf(lift, 0.0) * 0.56)
	_turn(&"LegR", -reach + maxf(-lift, 0.0) * 0.56)
	_turn(&"ShinL", -maxf(lift, 0.0))
	_turn(&"ShinR", -maxf(-lift, 0.0))
	var bob := (0.074 if hero else 0.046) * (sin(_phase) ** 2 - 0.35) * _stride
	var sway := -0.046 * cos(_phase) * _stride
	if hero:
		_offset(bob, -_swing * 0.064 + stagger * 0.4, sway)
		_turn(&"Body", 0.027*breath - 0.168*_stride - 0.13*_swing + stagger,
				0.13*step + _swing*0.44, sway)
		_turn(&"Head", 0.102*_stride - 0.016*breath + 0.092*_swing,
				-0.1*step - _swing*0.37 + 0.047*sin(_time*1.56))
		_turn(&"Cloak", -0.38*_stride + 0.053*breath + 0.075*step,
				-0.21*step + 0.085*sin(_time*2.04), -sway)
		if _bones.has(&"Hem"):
			# The weighted hem follows the collar with a phase delay.
			_turn(&"Hem", -0.25*_stride + 0.142*sin(_time*4.6) - 0.14*_swing,
					0.127*sin(_time*3.86) - 0.18*_stride*cos(_phase), 0.08*breath)
		_turn(&"ArmL", -0.69*step + _swing*0.53, 0.0, -0.22*_swing)
		_turn(&"ArmR", 0.26*step + _swing*0.5, _swing*0.19, -0.03*breath)
		_turn(&"Focus", -0.19*step + _stride*0.33 - _swing*1.26,
				0.0, 0.06*breath + _swing*0.15)
		_turn(&"Halo", 0.0, _time*1.57)
	elif heavy:
		_offset(bob - 0.086*_swing, 0.065*_winding - 0.13*_swing, sway*1.47)
		_turn(&"Body", 0.029*breath + 0.22*_winding - 0.37*_swing + stagger, 0.15*step, sway*1.8)
		_turn(&"Head", -0.27*_winding + 0.17*_swing)
		_turn(&"ArmL", -0.27*step + 1.89*_winding + 0.36*_swing, -0.38*_winding, -0.23*_swing)
		_turn(&"ArmR", 0.27*step + 1.89*_winding + 0.36*_swing, 0.38*_winding, 0.23*_swing)
	else:
		_offset(bob, 0.09*_winding - 0.23*_swing + stagger*0.46, sway)
		_turn(&"Body", 0.044*breath - 0.13*_stride - 0.38*_swing + stagger,
				0.19*step - 0.49*_winding + 0.48*_swing, sway)
		_turn(&"Head", 0.066*_stride + 0.09*_winding, 0.34*_winding - 0.29*_swing)
		_turn(&"ArmL", -0.31*step + 0.19*_winding - _swing*0.47, 0.0, -0.22*_winding)
		_turn(&"ArmR", 0.31*step + 1.79*_winding + 1.24*_swing,
				-0.69*_winding + 0.38*_swing, 0.22*_winding)

func _bound(breath: float) -> void:
	var step := _stride * sin(_phase)
	_offset(0.091*absf(step) - 0.089*_winding + _swing*0.101, 0.113*_winding - 0.387*_swing)
	_turn(&"Body", 0.096*step - 0.061*_winding + 0.126*_hit)
	_turn(&"Head", 0.049*breath + 0.22*_winding - 0.271*_swing)
	_turn(&"ArmL", step*0.56 + 0.32*_swing)
	_turn(&"ArmR", -step*0.56 + 0.32*_swing)
	_turn(&"LegL", -step*0.66 - 0.31*_swing)
	_turn(&"LegR", step*0.66 - 0.31*_swing)
	_turn(&"Cloak", breath*0.18, 0.32*sin(_time*5.2) + step*0.24)

func _hover(delta: float, breath: float) -> void:
	var high := _kind == "bishop"
	var scale_y := 1.52 if high else 1.0
	_halo = fmod(_halo + delta * (0.23 + 1.3*_charge), TAU)
	_offset(scale_y*(0.128 + 0.09*breath + 0.192*_winding), -0.11*_swing)
	_turn(&"Body", 0.038*breath - 0.13*_stride + 0.13*_winding - 0.18*_swing + _hit*0.116,
			0.09*sin(_time*1.396))
	_turn(&"Head", 0.062*breath - 0.183*_winding + 0.133*_swing)
	_turn(&"Cloak", -0.31*_stride + 0.078*breath, 0.15*sin(_time*2.3))
	_turn(&"Halo", 0.0, 0.0, _halo if high else -_halo)
	var reach := 0.14*breath + 0.65*_winding - 0.37*_swing
	var sweep := 0.71*_winding - 0.893*_swing
	_turn(&"ArmL", reach, sweep, -0.53*_winding)
	_turn(&"ArmR", reach, -sweep, 0.53*_winding)
	if high:
		var span := 0.123*sin(2.14*_time) - 0.49*_winding + 0.196*_swing
		_turn(&"WingL", 0.0, -span, -span*0.46)
		_turn(&"WingR", 0.0, span, span*0.46)
