## Procedural posing of the skinned Blender rigs. All rest rotations
## are identity. Local -Z is forward, and the simulation controls facing.
extends Node3D

const BOOK = preload("res://game/grimoire.gd")
const ENAMEL = preload("res://art/figures/enamel.gdshader")
const RIGS = {
	"crab": preload("res://art/figures/crab.glb"),
	"hart": preload("res://art/figures/hart.glb"),
	"drake": preload("res://art/figures/drake.glb"),
	"manta": preload("res://art/figures/manta.glb"),
	"weaver": preload("res://art/figures/weaver.glb"),
	"hero": preload("res://art/figures/hero.glb"),
	"thrall": preload("res://art/figures/thrall.glb"),
	"hound": preload("res://art/figures/hound.glb"),
	"warden": preload("res://art/figures/warden.glb"),
	"cantor": preload("res://art/figures/cantor.glb"),
	"bishop": preload("res://art/figures/bishop.glb"),
}
const CADENCE = {
	"hero": 15.8, "hound": 18.2, "warden": 8.1, "thrall": 11.2,
	"crab": 12.5, "hart": 10.2, "drake": 8.3, "manta": 6.9, "weaver": 13.8,
}
const WINDUP = {
	"hound": 0.4, "warden": 1.05, "thrall": 0.62, "cantor": 0.78, "bishop": 1.15,
	"crab": 0.88, "hart": 0.95, "drake": 1.15, "manta": 0.85, "weaver": 0.76,
}
const CROWN_COLOURS = ["ff8842","f9c950","ff4a2c","51dbfe","dd82ff","ff2c43"]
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
var _dash := 0.0
var _dash_target := 0.0
var _elite := false
var _appendages := []

func setup(kind: String) -> void:
	_kind = kind
	var model: Node3D = RIGS[kind].instantiate()
	add_child(model)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in _skeleton.get_bone_count():
		_bones[_skeleton.get_bone_name(i)] = i
	if _bones.has(&"Diadem"):
		# Keep dormant overgrowth inside the body without spawning a second
		# skeleton. Skinned geometry is shared by all ranks of this beast.
		_skeleton.set_bone_pose_scale(_bones[&"Diadem"], Vector3.ONE * .0001)
	_collect_limbs()
	_paint = ShaderMaterial.new()
	_paint.shader = ENAMEL
	var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.material_override = _paint
	# Desynchronise nearby figures without consuming the encounter's random stream.
	if kind != "hero":
		_time = float(get_instance_id() % 151) * 0.138
		_phase = _time * 1.2

func _collect_limbs() -> void:
	# Cache joint names and gait groups once, outside the animation loop.
	for side in ["L", "R"]:
		var sign_x := -1.0 if side == "L" else 1.0
		match _kind:
			"crab", "weaver", "manta":
				var base := "Tendril" if _kind == "manta" else "Hip"
				var tip := "TipTendril" if _kind == "manta" else "Tarsus"
				for j in (4 if _kind == "weaver" else 3):
					var key: String = side + str(j)
					_appendages.append([StringName(base + key), StringName(tip + key), sign_x, j])
			"hart":
				for pair in ["Arm", "Leg"]:
					var key: String = pair + side
					_appendages.append([StringName(key), StringName("Knee" + key),
							StringName("Heel" + key), sign_x, pair == "Arm"])

func ascendant(chapter: int) -> void:
	_elite = true
	if _bones.has(&"Diadem"):
		_skeleton.set_bone_pose_scale(_bones[&"Diadem"], Vector3.ONE)
	_paint.set_shader_parameter(&"crown", Color(CROWN_COLOURS[clampi(chapter,0,5)]))

func pose_dash(amount: float) -> void:
	_dash_target = clampf(amount,0.0,1.0)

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
	_dash = move_toward(_dash, _dash_target, delta*10.)
	_dash_target = 0.
	_stride = move_toward(_stride, float(moving), delta * 8.0)
	_phase = fmod(_phase + delta * _stride * CADENCE.get(_kind, 0.0) * (1. + _dash*1.15), TAU)
	# Draw back during the warning, snap forward on impact, and ease into recovery.
	var prep := 0.0
	if windup > 0.0:
		prep = smoothstep(0.0, 0.65, 1.0 - windup / (1.12 if _elite else float(WINDUP[_kind])))
	_winding = move_toward(_winding, prep, delta * (23.0 if cast_left > 0.0 else 7.0))
	var release := smoothstep(0.0, 0.243, cast_left)
	_swing = move_toward(_swing, release, delta * 18.0)
	var hit := smoothstep(0.0, 0.154, hurt_left)
	if hit != _hit:
		_hit = hit
		_paint.set_shader_parameter(&"hit", _hit)
	var charge := maxf(maxf(_winding, _swing),_dash)
	if charge != _charge:
		_charge = charge
		_paint.set_shader_parameter(&"charge", _charge)
	var breath := sin(_time * 2.66)
	match _kind:
		"crab","weaver":
			_scuttle(breath)
		"hart":
			_stag(breath)
		"drake":
			_wyvern(breath)
		"manta":
			_ray(breath)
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
		if _bones.has(&"Stole"):
			var gust := _time * 4.83 + 0.36 * step
			_turn(&"Stole", 0.136*sin(gust) - 0.147*_stride,
					-0.172 + 0.154*cos(gust*0.58) - 0.271*_swing, 0.076*breath)
			_turn(&"StoleTip", 0.24*sin(gust-1.416) + 0.084*_swing,
					0.2*cos(gust*0.58-0.932) + 0.096*step, 0.27*breath)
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

func _scuttle(breath: float) -> void:
	var crab := _kind == "crab"
	var step := _stride*sin(_phase)
	var lunge := maxf(_dash, _swing)
	var travel := (0.091 if crab else 0.115)*_winding
	var recoil := (0.203 if crab else 0.119)*lunge
	_offset(0.032*absf(step)+0.029*breath-travel,travel-recoil,step*0.058)
	_turn(&"Body", 0.024*breath+_hit*0.113+_winding*0.075-lunge*0.069,0.056*step,0.041*step)
	_turn(&"Head", 0.034*breath-0.124*_winding+0.097*lunge,-0.067*step+0.106*sin(_time*1.77))
	# Alternate support groups. Knees rise as a leg swings forward, with
	# distal segments trailing a half-beat to keep the feet clear.
	for leg in _appendages:
		var side: float = leg[2]
		var index: int = leg[3]
		var phi := _phase + (PI if side<0. else 0.) + index*(PI+.17)
		var lift := maxf(0.,cos(phi))*_stride
		var reach := sin(phi)*_stride*(1.0+0.57*_dash)
		var crouch := -_winding*.086 + _swing*.071
		_turn(leg[0],lift*.07,side*.211*reach,side*(.212*lift+crouch))
		_turn(leg[1],.082*reach,side*-.089*reach,side*(-.126*lift-crouch*.44))
	if crab:
		var raise := .048*breath+.716*_winding-.159*_swing
		var spread := .49*_winding-.495*lunge
		_turn(&"ArmL",raise-.083*step,spread,-.11*_winding)
		_turn(&"ArmR",raise+.083*step,-spread,.11*_winding)
		_turn(&"PincerL",.134*sin(_time*4.5)-.34*_winding+.24*_swing)
		_turn(&"PincerR",-.11*cos(_time*4.5)-.34*_winding+.24*_swing)
	else:
		_turn(&"Abdomen",-.056*breath-.34*_winding+.175*lunge,.062*step)
		var spread := .101*sin(_time*5.6)+.416*_winding-.19*_swing
		_turn(&"PincerL",spread*.36,spread)
		_turn(&"PincerR",spread*.36,-spread)

func _stag(breath: float) -> void:
	var step := sin(_phase)*_stride
	var lunge := maxf(_dash,_swing)
	_offset(.075*step*step-.085*_winding+.047*_dash, .138*_winding-.194*lunge,.028*step)
	_turn(&"Body",.026*breath-.067*_stride+.084*_winding+.139*_hit,.056*step,-.031*step)
	_turn(&"Neck",-.023*breath+.164*_winding-.498*lunge,.05*sin(_time*1.9))
	_turn(&"Head",.053*breath+.127*_stride-.487*_winding-.191*lunge,.081*sin(_time*1.9))
	_turn(&"Cloak",.151*breath-.31*_stride,.24*sin(_time*3.1))
	for leg in _appendages:
		var side: float = leg[3]
		var front: bool = leg[4]
		# At a sprint both front feet pull forward and the hind legs push off.
		var lag := 0. if side<0. else lerpf(PI,.53,_dash)
		var phi := _phase+lag+(0. if front else PI+.19)
		var lift := maxf(0.,cos(phi))*_stride
		var reach := sin(phi)*_stride*(.337+.191*_dash)
		var bend := lift*(.628 if front else -.631)
		_turn(leg[0],reach+.46*bend,.0,side*.102*_winding)
		_turn(leg[1],-bend)
		_turn(leg[2],.61*bend-.371*reach)

func _wyvern(breath: float) -> void:
	var step := _stride*sin(_phase)
	var beat := _time*4.17+.33*step
	var lift := sin(beat)
	_offset(.074+.034*breath+(.068-.035*lift)*_stride+.178*_winding,.129*_winding-.203*_swing)
	_turn(&"Body",.045*breath-.185*_stride+.106*_hit+.22*_winding-.11*_swing,.094*step,-.042*step)
	_turn(&"Neck",.084*breath+.15*_stride+.107*_winding-.209*_swing)
	_turn(&"Head",.039*breath-.218*_winding-.138*_swing,.082*sin(_time*1.621))
	_turn(&"Jaw",-.026*(1.+breath)-.291*_winding-.519*_swing)
	_turn(&"LegL",.367*step-.18*_stride)
	_turn(&"LegR",-.367*step-.18*_stride)
	_turn(&"ShinL",-.26*step-.194*_stride)
	_turn(&"ShinR",.26*step-.194*_stride)
	var spread := (0.087+.217*_stride)*lift+.273*_winding-.371*_swing
	var fold := .16*sin(beat-.881)-.219+.18*_stride+.29*_winding
	_turn(&"WingL",.03*breath,.119,-spread)
	_turn(&"WingR",.03*breath,-.119,spread)
	_turn(&"FanL",.085*breath,.119,-fold)
	_turn(&"FanR",.085*breath,-.119,fold)
	_turn(&"Tail",.077*breath-.146*_stride,.344*sin(_time*2.47)+.119*step)
	_turn(&"TailTip",.089*cos(_time*2.61),.416*sin(_time*2.47-.892))

func _ray(breath: float) -> void:
	var wave := _time*3.82
	var drift := sin(_time*1.468)
	_offset(.134+.147*breath+.184*_winding-.073*_swing,.081*breath+.127*_winding-.21*_swing)
	_turn(&"Body",.066*breath-.157*_stride+.194*_winding-.233*_swing+.09*_hit,.042*drift,.097*drift)
	_turn(&"Head",-.137*_winding+.076*_swing,.109*drift)
	# The tips follow the shoulders. Adjacent vertices interpolate between
	# bones in the glTF skin, so both faces of each wing ripple together.
	var beat := sin(wave)*.247 + _winding*.266-_swing*.32
	var tip := sin(wave-1.245)*.47 + _winding*.162-_swing*.237
	_turn(&"WingL",0.,0.,-beat)
	_turn(&"WingR",0.,0.,beat)
	_turn(&"FanL",0.,0.,-tip)
	_turn(&"FanR",0.,0.,tip)
	_turn(&"Tail",-.139*breath,.226*drift)
	_turn(&"TailTip",-.214*sin(_time*2.66-.892),.623*sin(_time*1.468-.913))
	for cord in _appendages:
		var side: float = cord[2]
		var trail: float = wave*.832+cord[3]*.966+.493*side
		_turn(cord[0],-.375*_stride+.226*sin(trail),.104*drift,side*.181*cos(trail))
		_turn(cord[1],.367*sin(trail-.992),.25*cos(trail),side*.258*sin(trail))
