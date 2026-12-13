## The drowned city. Geometry here is visual only. Paths and collisions use
## the same rectangles and round obstacles as the encounter simulation.
extends Node3D

const STONE := preload("res://shaders/world/stone.gdshader")
const TIDE := preload("res://shaders/world/tide.gdshader")
const RILL := preload("res://shaders/world/rill.gdshader")
const LIGHT := preload("res://shaders/world/glimmer.gdshader")
const BASALT := preload("res://art/world/basalt.png")
const GOLD := Color("d79c50")
const INLAY := Color("f3d18a")
const BRASS := Color("89623e")
const IRON := Color("323743")
const SEA_WALL := Color("38495a")
const LAMP := Color("ffae48")
const METAL := Vector2(.87,0)
const LIT := Vector2(.0,3.5)
const UP := Vector3.UP
const ORIGIN := Vector3.ZERO
const CELL := 24.0

# Flooring, stone trim, foliage, flowers, abyss, water, foam, bounce light,
# direct light, mist. Materials are shared by the whole district.
const DISTRICTS := [
	["596170","857d78","4e886d","fcba54","07263b","117680","54ffdb","8faac8","ffddaf","246978"],
	["4c615e","a4a888","7eaa59","ff6998","143743","268579","99eece","9eace1","ffe9b3","51888a"],
	["665256","a28478","b95a40","ffbb44","591d23","c54b1c","ffac2e","a5a1c5","ffb581","aa4f3f"],
	["455a70","808d9c","5ba0ae","93edff","121937","214287","5be7ff","82a4d9","b5efff","465385"],
	["615b73","968697","a36f97","ffd67d","1a173e","6d468c","df95ff","9e9bce","ffd5ad","804e81"],
	["746263","bdb098","bb7449","ffcd51","233c59","467da6","ffd396","99bceb","ffe5b9","af7770"],
]

# Small mesh builder. Clockwise winding and per-face normals keep the cut
# stone, brass and crystal edges crisp. UV is available for material data.
class Carver:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var attr := PackedVector2Array()
	var indices := PackedInt32Array()

	func tri(a:Vector3, b:Vector3, c:Vector3, paint:Color, tag := Vector2.ZERO) -> void:
		var n := (c-a).cross(b-a).normalized()
		var i := pos.size()
		var pigment := paint.srgb_to_linear()
		pos.append(a)
		pos.append(b)
		pos.append(c)
		for j in 3:
			col.append(pigment)
			attr.append(tag)
			nrm.append(n)
			indices.append(i+j)

	func face(a:Vector3, b:Vector3, c:Vector3, d:Vector3, paint:Color, tag := Vector2.ZERO) -> void:
		var n := (c-a).cross(b-a).normalized()
		var i := pos.size()
		var pigment := paint.srgb_to_linear()
		pos.append(a)
		pos.append(b)
		pos.append(c)
		pos.append(d)
		for j in 4:
			col.append(pigment)
			attr.append(tag)
			nrm.append(n)
			indices.append(i+j)
		indices.append(i)
		indices.append(i+2)

	func box(center:Vector3, size:Vector3, paint:Color, tag := Vector2.ZERO, angle := 0.0) -> void:
		var x := Vector3.RIGHT.rotated(UP,angle) * size.x * .5
		var z := Vector3.BACK.rotated(UP,angle) * size.z * .5
		var y := UP * size.y * .5
		var a := center - x - z
		var b := center + x - z
		var c := center + x + z
		var d := center - x + z
		face(a+y,b+y,c+y,d+y,paint,tag)
		face(a-y,d-y,c-y,b-y,paint,tag)
		face(a-y,b-y,b+y,a+y,paint,tag)
		face(b-y,c-y,c+y,b+y,paint,tag)
		face(c-y,d-y,d+y,c+y,paint,tag)
		face(d-y,a-y,a+y,d+y,paint,tag)

	func lathe(at:Vector3, y:float, h:float, base:float, top:float, paint:Color,
			count := 8, tag := Vector2.ZERO, cap := true) -> void:
		var low := at + UP*y
		var high := low + UP*h
		var v := Vector3.RIGHT.rotated(UP,PI/count)
		for i in count:
			var w := v.rotated(UP,-TAU/count)
			if top < .001:
				tri(low+v*base,low+w*base,high,paint,tag)
			else:
				face(low+v*base,low+w*base,high+w*top,high+v*top,paint,tag)
				if cap:
					tri(high,high+v*top,high+w*top,paint,tag)
			v = w

	func rod(a:Vector3, b:Vector3, radius:float, paint:Color, tag := Vector2.ZERO, count := 5) -> void:
		var axis := (b-a).normalized()
		var v := axis.cross(UP if absf(axis.y)<.92 else Vector3.RIGHT).normalized()*radius
		for i in count:
			var w := v.rotated(axis,-TAU/count)
			face(a+v,a+w,b+w,b+v,paint,tag)
			v = w

	func band(center:Vector3, radius:float, width:float, paint:Color, count := 48,
			start := .0, span := TAU, tag := METAL) -> void:
		var v := Vector3.RIGHT.rotated(UP,-start)
		for i in count:
			var w := v.rotated(UP,-span/count)
			face(center+v*radius,center+w*radius,center+w*(radius-width),center+v*(radius-width),paint,tag)
			v = w

	func bake() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = pos
		data[Mesh.ARRAY_NORMAL] = nrm
		data[Mesh.ARRAY_COLOR] = col
		data[Mesh.ARRAY_TEX_UV] = attr
		data[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		return mesh

var _chapter: int
var _rand := RandomNumberGenerator.new()
var _colors: Array[Color] = []
var _models: Dictionary = {}
var _materials: Dictionary = {}
var _batch: Dictionary = {}
var _cells: Dictionary = {}
var _bridges: Dictionary = {}
var _bounds := Rect2()
var _stone: ShaderMaterial
var _occlusion: Texture2D
var _map: Vector4
var _pavers: Array[String] = []

func build(chapter:int, rects:Array, blocks:Array, seed_value:int) -> void:
	_chapter = clampi(chapter,0,DISTRICTS.size()-1)
	_rand.seed = seed_value ^ 164401
	for hex in DISTRICTS[_chapter]:
		_colors.append(Color(hex))
	_bounds = rects[0]
	for r:Rect2 in rects:
		_bounds = _bounds.merge(r)
		for z in range(roundi(r.position.y),roundi(r.end.y)):
			for x in range(roundi(r.position.x),roundi(r.end.x)):
				_cells[Vector2i(x,z)] = true
				if minf(r.size.x,r.size.y) <= 6.:
					_bridges[Vector2i(x,z)] = true
	_light()
	_footprint(blocks)
	_materials_setup()
	_make_models()
	_pave()
	_decorate(rects,blocks)
	_surround()
	_sea()
	_flush()
	# Resources now belong to the instances, and level topology to the game.
	_cells.clear()
	_bridges.clear()
	_models.clear()
	_materials.clear()
	_batch.clear()

func _light() -> void:
	var weather := WorldEnvironment.new()
	var env := Environment.new()
	weather.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = _colors[9]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _colors[7]
	env.ambient_light_energy = .62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .98
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 26.0
	env.fog_depth_end = 48.0
	env.fog_depth_curve = 1.25
	env.fog_light_color = _colors[9]
	env.fog_light_energy = .64
	env.fog_density = .82
	env.glow_enabled = true
	env.glow_intensity = .78
	env.glow_strength = 1.05
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	add_child(weather)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-39,138,0)
	sun.light_color = _colors[8]
	sun.light_energy = 1.28
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 38.
	sun.directional_shadow_split_1 = .68
	sun.shadow_opacity = .82
	sun.shadow_normal_bias = 1.15
	sun.shadow_bias = .06
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-27,-51,0)
	rim.light_color = _colors[6]
	rim.light_energy = .58
	add_child(rim)

# Mip levels of the district footprint give a cheap soft contact shadow on
# both the paving and the water. No screen-space effects are required.
func _footprint(blocks:Array) -> void:
	var origin := Vector2i(_bounds.position) - Vector2i(12,12)
	var size := Vector2i(_bounds.size) + Vector2i(24,24)
	var occlusion := Image.create_empty(size.x*4,size.y*4,false,Image.FORMAT_RG8)
	_map = Vector4(origin.x,origin.y,1./size.x,1./size.y)
	for cell:Vector2i in _cells:
		occlusion.fill_rect(Rect2i((cell-origin)*4,Vector2i(4,4)),Color.RED)
	for block:Vector3 in blocks:
		var center := Vector2(block.x,block.z)
		var size_px := ceili(block.y*9)
		for y in range(-size_px,size_px):
			for x in range(-size_px,size_px):
				var v := Vector2(x+.5,y+.5)*.25
				var ao := 1.-smoothstep(block.y*.72,block.y*2.17,v.length())
				var texel := Vector2i((center-Vector2(origin))*4) + Vector2i(x,y)
				occlusion.set_pixelv(texel,Color(1,ao,0))
	occlusion.generate_mipmaps()
	_occlusion = ImageTexture.create_from_image(occlusion)

func _materials_setup() -> void:
	_stone = ShaderMaterial.new()
	_stone.shader = STONE
	_stone.set_shader_parameter("grain", BASALT)
	_stone.set_shader_parameter("district", _occlusion)
	_stone.set_shader_parameter("region", _map)
	_stone.set_shader_parameter("moss", _colors[2])
	_stone.set_shader_parameter("caustic", _colors[6])
	_stone.set_shader_parameter("damp", [.83,.73,.21,.99,.42,.3][_chapter])
	var stream := ShaderMaterial.new()
	stream.shader = RILL
	stream.set_shader_parameter("grain", BASALT)
	stream.set_shader_parameter("crest", _colors[6])
	_materials["cascade"] = stream
	for key in ["halo","light_pool","drift","spray"]:
		var mat := ShaderMaterial.new()
		mat.shader = LIGHT
		mat.set_shader_parameter("floating",1. if key=="drift" else .0)
		mat.set_shader_parameter("fire",.0 if key in ["drift","spray"] else 1.)
		_materials[key] = mat

# Group props by mesh and region. Visibility testing, lighting and shadow
# passes skip distant rooms, and each batch costs one draw per pass.
func _place(key:String, p:Vector3, yaw := .0, scale_by := Vector3.ONE, pitch := .0) -> void:
	var sector := Vector2i(floori(p.x/CELL+.5),floori(p.z/CELL+.5))
	if not _batch.has(sector):
		_batch[sector] = {}
	var groups: Dictionary = _batch[sector]
	if not groups.has(key):
		groups[key] = []
	var basis3 := Basis(UP,yaw) * Basis(Vector3.RIGHT,pitch)
	groups[key].append(Transform3D(basis3.scaled_local(scale_by),p))

func _flush() -> void:
	for sector in _batch:
		for key:String in _batch[sector]:
			var transforms: Array = _batch[sector][key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _models[key]
			mm.instance_count = transforms.size()
			for i in transforms.size():
				mm.set_instance_transform(i,transforms[i])
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = _materials.get(key,_stone)
			if _materials.has(key) or key.begins_with("paver") or key in ["rose","frieze","sigil","scatter","quay","plants","viaduct","cable"]:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.extra_cull_margin = 1.4 if key=="drift" else .1
			add_child(node)

func _make_models() -> void:
	for i in 5:
		var key := "paver_%s" % i
		_pavers.append(key)
		_models[key] = _tile(i)
	_models["quay"] = _quay()
	_models["frieze"] = _frieze()
	_models["sigil"] = _sigil()
	match _chapter:
		1: _models["orchard"] = _orchard()
		2: _models["kiln"] = _kiln()
		3: _models["pipes"] = _pipes()
		4: _models["prism"] = _prism()
		5:
			_models["bell"] = _bell()
			_models["frame"] = _bell_frame()
	_models["rose"] = _rose()
	_models["viaduct"] = _viaduct()
	_models["lantern"] = _lantern()
	_models["pillar"] = _pillar(false)
	_models["stump"] = _pillar(true)
	_models["plants"] = _plants()
	_models["scatter"] = _scatter()
	_models["arcade"] = _arcade()
	_models["spire"] = _spire()
	_models["beacon"] = _beacon()
	_models["cable"] = _cable()
	_models["cascade"] = _card(Color.WHITE, .0)
	_models["light_pool"] = _card(Color(1.,.27,.047,.5),-PI*.5)
	_models["halo"] = _card(Color(1.,.33,.08,.36),-.87)
	_models["drift"] = _card(Color(1.,.62,.19,1.),-.87)
	_models["spray"] = _card(Color(_colors[6].srgb_to_linear(),.41),-PI*.5)

func _card(pigment:Color, angle:float) -> ArrayMesh:
	var g := Carver.new()
	var x := Vector3.RIGHT*.5
	var y := UP.rotated(Vector3.RIGHT,angle)*.5
	g.face(-x+y, x+y, x-y, -x-y, Color.WHITE)
	g.attr = PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	g.col.fill(pigment)
	return g.bake()

func _tile(i:int) -> ArrayMesh:
	var g := Carver.new()
	var pigment := _colors[0].lightened((i-2)*.025)
	if i==0:
		pigment = _colors[0].darkened(.14)
	var v := []
	for j in 4:
		var corner := Vector3.RIGHT.rotated(UP,-PI*.5*j)
		var next := corner.rotated(UP,-PI*.5)
		v.append((corner + next) * .496 - next * _rand.randf_range(.015,.13))
		v.append((corner + next) * .496 - corner * _rand.randf_range(.015,.13))
	for j in v.size():
		var a:Vector3 = v[j]
		var b:Vector3 = v[(j+1)%v.size()]
		# Short bevel catches horizontal light. The sunken grout is continuous.
		g.tri(ORIGIN,a*.976,b*.976,pigment)
		g.face(a*.976,a-UP*.034,b-UP*.034,b*.976,pigment.darkened(.14))
	return g.bake()

# The lip, coping, drain grate and trim all face positive Z.
func _quay() -> ArrayMesh:
	var g := Carver.new()
	g.box(Vector3(0,-2.4,-.36),Vector3(1.,4.4,.7),SEA_WALL.darkened(.27))
	g.box(Vector3(0,-.24,-.22),Vector3(.989,.40,.83),_colors[1])
	g.box(Vector3(0,.001,-.22),Vector3(.98,.106,.73),_colors[1].darkened(.1))
	g.box(Vector3(0,.061,-.42),Vector3(1.,.018,.048),GOLD,METAL)
	g.box(Vector3(0,.064,-.16),Vector3(.18,.018,.18),BRASS,METAL,PI*.25)
	g.box(Vector3(0,.077,-.16),Vector3(.07,.015,.07),INLAY,METAL,PI*.25)
	g.box(Vector3(0,-.53,-.14),Vector3(.97,.16,.49),BRASS,METAL)
	for j in 2:
		g.box(Vector3(.5*j-.25,-.98,.02),Vector3(.1,.76,.22),_colors[1].darkened(.32))
	g.box(Vector3(0,-1.46,-.24),Vector3(.996,.22,.7),_colors[1].darkened(.3))
	g.box(Vector3(0,-1.64,-.24),Vector3(.982,.17,.59),GOLD,METAL)
	return g.bake()

func _rose() -> ArrayMesh:
	var g := Carver.new()
	var s := Vector3.UP*.003
	var under := _colors[1].lerp(_colors[0],.34)
	var gold := GOLD.lerp(_colors[1],.31)
	for radius in [5.03,4.38,3.8,1.91,1.44]:
		g.band(s,radius,.12,under,80,.0,TAU,Vector2.ZERO)
		g.band(s+UP*.003,radius,.038,gold,80)
	g.band(s,4.91,.52,_colors[0].darkened(.18),80,.0,TAU,Vector2.ZERO)
	for j in 32:
		var angle := TAU*j/32.
		var a := Vector3.RIGHT.rotated(UP,-angle)
		var b := a.rotated(UP,-PI*.5)
		var p := a*4.65 + UP*.012
		var size := .23 if j%4==0 else .11
		g.face(p+a*size,p+b*size*.69,p-a*size,p-b*size*.69,gold,METAL)
		if j%4==0:
			g.face(p+a*.13+UP*.005,p+b*.09+UP*.005,p-a*.13+UP*.005,p-b*.09+UP*.005,IRON,METAL)
		if j%4==0:
			# Interlaced pointed arches radiate out of the center.
			for k:int in [-1,1]:
				var v0 := 1.90*a + .65*k*b + s
				for h in 8:
					var t := (h+1)*.125
					var v1 := a*lerpf(1.9,4.28,t) + .65*k*b*(1.+.57*t-1.57*t*t) + s
					g.face(v0,v1,v1+b*.07*k,v0+b*.07*k,under,METAL*.56)
					v0 = v1
			g.tri(2.52*a+s,2.19*a+.12*b+s,2.19*a-.12*b+s,gold,METAL)
		if j%2==0:
			var length := 1.32 if j%4==0 else .82
			g.tri(.29*a+s-.16*b,length*a+s,.29*a+s+.16*b,under,METAL*.5)
			g.tri(.29*a+s+UP*.003-.16*b,length*a+s+UP*.003,.29*a+s+UP*.003,gold,METAL)
	g.band(s,.38,.134,gold,16)
	for i in 8:
		var angle := TAU*i/8.
		g.band(s,5.45,.054,under,8,angle+.12,PI*.25-.24,METAL*.62)
		g.band(s,5.61,.034,under,8,angle+.12,PI*.25-.24,METAL*.54)
	return g.bake()

# Parallel strips on a bridge, 1 m long with a central stud.
func _viaduct() -> ArrayMesh:
	var g := Carver.new()
	for side:int in [-1,1]:
		g.box(Vector3(side*2.18,.004,0),Vector3(.16,.011,1.),_colors[1])
		g.box(Vector3(side*2.18,.014,0),Vector3(.035,.011,1.),GOLD,METAL)
		g.box(Vector3(side*1.98,.008,0),Vector3(.094,.01,.094),GOLD,METAL,PI*.25)
	return g.bake()

func _lantern() -> ArrayMesh:
	var g := Carver.new()
	g.lathe(ORIGIN,.0,.12,.31,.31,IRON,8,METAL)
	g.lathe(ORIGIN,.12,.08,.27,.19,GOLD,8,METAL)
	g.lathe(ORIGIN,.2,.42,.15,.21,LAMP,8,LIT)
	for j in 4:
		var arm := Vector3.RIGHT.rotated(UP,.25*PI+.5*PI*j)
		g.rod(arm*.17+UP*.19,arm*.225+UP*.63,.022,BRASS,METAL)
	g.lathe(ORIGIN,.62,.06,.27,.26,IRON,8,METAL)
	g.lathe(ORIGIN,.68,.13,.23,.074,BRASS,8,METAL)
	g.lathe(ORIGIN,.81,.15,.066,.0,GOLD,6,METAL)
	return g.bake()

func _pillar(broken:bool) -> ArrayMesh:
	var g := Carver.new()
	var stone := _colors[1]
	var dark := _colors[0].darkened(.36)
	g.lathe(ORIGIN,-.08,.27,1.09,1.09,dark)
	g.lathe(ORIGIN,.19,.086,1.05,.93,GOLD,8,METAL)
	g.lathe(ORIGIN,.276,.16,.93,.91,stone)
	g.lathe(ORIGIN,.436,.15,.91,.69,dark)
	g.lathe(ORIGIN,.586,.058,.77,.77,BRASS,8,METAL)
	g.lathe(ORIGIN,.644,.094,.75,.67,stone)
	var h := .46 if broken else .79
	g.lathe(ORIGIN,.738,h,.61,.59,dark,12)
	for j in 8:
		var d := Vector3.RIGHT.rotated(UP,PI*j/4.)
		var rib_height := h if not broken else h+_rand.randf_range(-.25,.28)
		g.lathe(d*.55,.73,rib_height,.122,.105,stone,6)
		g.lathe(d*.55,.73+rib_height-.08,.09,.14,.14,GOLD,6,METAL)
	if not broken:
		g.lathe(ORIGIN,1.526,.17,.61,.79,stone)
		g.lathe(ORIGIN,1.696,.06,.81,.81,GOLD,8,METAL)
		g.lathe(ORIGIN,1.756,.102,.79,.79,dark)
		g.lathe(ORIGIN,1.858,.06,.71,.58,stone)
		g.band(UP*1.921,.48,.05,GOLD,16)
	else:
		g.lathe(ORIGIN,1.198,.04,.52,.47,stone)
		for j in 4:
			var a := j*.5*PI + _rand.randf_range(-.24,.24)
			g.box(Vector3.RIGHT.rotated(UP,a)*.29 + UP*1.268,Vector3(.3,.142,.32),stone.darkened(.31),Vector2.ZERO,a)
	return g.bake()

func _plants() -> ArrayMesh:
	var g := Carver.new()
	var green := _colors[2]
	for j in 23:
		var d := Vector3.RIGHT.rotated(UP,j*2.399)
		var side := d.rotated(UP,PI*.5)
		var length := _rand.randf_range(.4,.86)
		var tall := _rand.randf_range(.42,1.2)
		var v0 := d*.10-UP*.02
		var mid := d*length*.46+UP*tall*.52
		var tip := d*length+UP*tall*(1.1-length*.74)
		var width := _rand.randf_range(.054,.136)
		var tint := green.darkened(_rand.randf_range(.0,.36))
		g.tri(v0,mid+side*width,mid-side*width,tint.darkened(.26),Vector2(0,-.33))
		g.tri(mid-side*width,mid+side*width,tip,tint,Vector2(0,-.59))
		if j%4 == 0:
			var p := tip+UP*.05
			g.lathe(p,.0,.071,.063,.04,_colors[3],4,Vector2(.0,.35))
	return g.bake()

func _scatter() -> ArrayMesh:
	var g := Carver.new()
	for j in 15:
		var angle := _rand.randf()*TAU
		var d := Vector3.RIGHT.rotated(UP,angle)
		var p := d * _rand.randf_range(.12,1.42) + UP * _rand.randf_range(.008,.02)
		var side := d.rotated(UP,PI*.5)
		var s := _rand.randf_range(.038,.157)
		var col := _colors[1] if j%3 else _colors[3].darkened(.16)
		g.face(p-d*s,p-side*s*.41,p+d*s,p+side*s*.49,col)
	return g.bake()

func _beacon() -> ArrayMesh:
	var g := Carver.new()
	g.lathe(ORIGIN,-4.,4.2,.42,.41,SEA_WALL)
	g.lathe(ORIGIN,.2,.09,.46,.46,BRASS,8,METAL)
	g.lathe(ORIGIN,.29,.58,.39,.33,_colors[1])
	g.lathe(ORIGIN,.87,.126,.36,.39,IRON,8,METAL)
	g.lathe(ORIGIN,.996,.08,.41,.42,GOLD,8,METAL)
	return g.bake()

func _cable() -> ArrayMesh:
	var g := Carver.new()
	var v := ORIGIN
	for j in range(1,9):
		var w := Vector3(j*.125,-.33*sin(PI*j*.125),.0)
		g.rod(v,w,.028,BRASS,METAL,4)
		v = w
	return g.bake()

func _ogive(g:Carver, p:Vector3, half_width:float, height:float, thick:float, c:Color, tag:Vector2) -> void:
	for side:int in [-1,1]:
		var v := p+Vector3.RIGHT*half_width*side
		for j in range(1,8):
			var t := j/7.
			var w := p+Vector3((1.-t*t)*half_width*side,height*(1.47*t-.47*t*t),.0)
			g.rod(v,w,thick,c,tag,5)
			v = w

func _arcade() -> ArrayMesh:
	var g := Carver.new()
	var dark := _colors[0].darkened(.33)
	for side:int in [-1,1]:
		var p := Vector3.RIGHT*3.06*side
		g.lathe(p,-4.6,1.62,.87,.72,SEA_WALL)
		g.lathe(p,-2.98,.28,.83,.81,BRASS,8,METAL)
		g.lathe(p,-2.7,6.73,.55,.46,dark)
		g.lathe(p,4.03,.24,.46,.77,_colors[1])
		g.lathe(p,4.27,.13,.77,.77,GOLD,8,METAL)
		g.lathe(p,4.4,.32,.77,.56,dark)
		g.lathe(p,4.72,2.46,.56,.00,IRON)
		g.lathe(p,6.91,.73,.114,.0,GOLD,6,METAL)
		for j in 4:
			var d := Vector3.RIGHT.rotated(UP,PI*.25+PI*.5*j)
			g.lathe(p+d*.51,-2.7,6.77,.14,.09,_colors[1])
			g.lathe(p+d*.51,3.74,.14,.16,.16,BRASS,6,METAL)
		g.rod(p+Vector3.BACK*.62-UP*1.8,p+Vector3.BACK*.62+UP*3.,.04,_colors[6],LIT)
	# The high camera can see the source of each cascade at the far zoom.
	g.box(Vector3(0,4.04,-.21),Vector3(5.92,.5,.89),dark)
	g.box(Vector3(0,4.34,-.21),Vector3(6.09,.12,1.03),BRASS,METAL)
	g.box(Vector3(0,3.84,.21),Vector3(5.78,.093,.15),GOLD,METAL)
	for i in range(-3,4):
		g.box(Vector3(i*.72,4.05,.26),Vector3(.22,.21,.11),_colors[6],LIT)
	_ogive(g,UP*3.98,3.05,4.36,.36,dark,Vector2.ZERO)
	_ogive(g,UP*3.98+Vector3.BACK*.32,3.05,4.36,.066,GOLD,METAL)
	_ogive(g,UP*3.95,2.56,3.59,.09,_colors[1],Vector2.ZERO)
	for side:int in [-1,1]:
		_ogive(g,Vector3(side*1.28,3.95,0),1.28,1.92,.086,BRASS,METAL)
	g.lathe(ORIGIN,8.0,1.25,.31,.0,GOLD,6,METAL)
	g.rod(UP*3.95,UP*6.24,.075,BRASS,METAL)
	g.lathe(ORIGIN,3.14,.8,.012,.23,GOLD,6,METAL)
	g.lathe(ORIGIN,6.24,.66,.39,.0,_colors[6],6,LIT)
	return g.bake()

func _spire() -> ArrayMesh:
	var g := Carver.new()
	var stone := _colors[0].darkened(.23)
	g.lathe(ORIGIN,-5.,2.,2.55,2.,SEA_WALL)
	g.lathe(ORIGIN,-3.,8.2,1.84,1.58,stone)
	g.lathe(ORIGIN,5.2,.47,1.58,1.99,_colors[1])
	g.lathe(ORIGIN,5.67,.26,2.02,2.02,BRASS,8,METAL)
	g.lathe(ORIGIN,5.93,.25,2.03,1.92,IRON)
	g.lathe(ORIGIN,6.18,3.65,1.82,1.48,stone)
	g.lathe(ORIGIN,9.83,.5,1.48,1.92,_colors[1])
	g.lathe(ORIGIN,10.33,.28,2.02,2.02,GOLD,8,METAL)
	g.lathe(ORIGIN,10.61,4.,2.01,.18,IRON)
	g.lathe(ORIGIN,14.61,1.56,.24,.0,GOLD,6,METAL)
	for i in 8:
		var d := Vector3.RIGHT.rotated(UP,i*PI*.25)
		var p := d*1.84
		g.lathe(p,-3.,8.65,.31,.174,_colors[1])
		g.lathe(p,6.18,1.53,.25,.0,BRASS,5,METAL)
		var q := d.rotated(UP,PI*.125)*1.61
		g.rod(q+UP*6.8,q+UP*9.25,.115,LAMP,LIT)
		g.rod(q*1.04+UP*.54,q*1.04+UP*3.82,.087,LAMP,LIT)
		g.rod(d*2.+UP*10.59,d*.18+UP*14.61,.061,BRASS,METAL)
	return g.bake()

func _pave() -> void:
	var covered := {}
	var posts := {}
	for pos:Vector2i in _cells:
		if not covered.has(pos):
			# Bridges are inserted after rooms. Mark both cells of a wide
			# stone, so a previously laid tile can never be paved over.
			covered[pos] = true
			var width := 1
			if _cells.has(pos+Vector2i.RIGHT) and not covered.has(pos+Vector2i.RIGHT) and _rand.randf()<.66:
				covered[pos+Vector2i.RIGHT] = true
				width = 2
			var key := _pavers[_rand.randi_range(0,_pavers.size()-1)]
			var center := Vector3(pos.x+width*.5,-.004,pos.y+.5)
			_place(key,center,PI*(_rand.randi()%2),Vector3(width,1.,1.))
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if _cells.has(pos+d):
				continue
			var outward := Vector3(d.x,0,d.y)
			var center := Vector3(pos.x+.5,0,pos.y+.5) + outward*.5
			var yaw := atan2(outward.x,outward.z)
			_place("quay",center,yaw)
			# Bridge ends have their own lighting and rails. Leave broken
			# ends unobstructed so they can be joined by ice during a fight.
			if _bridges.has(pos):
				continue
			if _rand.randf() < [.27,.88,.08,.08,.19,.15][_chapter]:
				_place("plants",center+outward*.018,yaw,Vector3.ONE*_rand.randf_range(.67,1.4))
			if _rand.randf() < .09:
				_place("scatter",center-outward*_rand.randf_range(1.4,1.82),yaw)
			# Every four metres of uninterrupted parapet, sling bronze rope.
			var along := Vector2i(d.y,-d.x)
			if (pos.x+pos.y)%4==0 and _cells.has(pos+along) and _cells.has(pos-along):
				var clear := true
				for i in range(-1,6):
					if _bridges.has(pos+along*i) or _cells.has(pos+along*i+d) or not _cells.has(pos+along*i):
						clear = false
						break
				if clear:
					var start := center+outward*.23
					_place("cable",start+UP*.79,yaw,Vector3(4.,1.,1.))
					var end := start + Vector3(along.x,0.,along.y)*4.
					for post:Vector3 in [start,end]:
						if not posts.has(post):
							posts[post] = true
							_place("beacon",post,yaw)
							if _rand.randf()<.26:
								_lamp(post+UP*1.07)

func _lamp(base:Vector3) -> void:
	_place("lantern",base)
	_place("halo",base+Vector3(.0,.62,.31),.0,Vector3.ONE*3.5)
	_place("light_pool",Vector3(base.x,.092,base.z),.0,Vector3.ONE*5.8)

func _decorate(rects:Array, blocks:Array) -> void:
	for r:Rect2 in rects:
		var center := Vector3(r.get_center().x,0,r.get_center().y)
		if r.size.x>=14 and r.size.y>=14:
			if r == rects.front() and _chapter == 0:
				_place("rose",center)
			elif r.position.y <= _bounds.position.y or r == rects.front():
				_place("sigil",center)
				_place("frieze",center,.25*PI)
			elif _rand.randf() < .53:
				_place("frieze",center)
			else:
				_place("sigil",center,PI*.25, Vector3.ONE*.73)
			for j in 12:
				var a := Vector3.RIGHT.rotated(UP,TAU*j/12.)
				_place("scatter",center+a*_rand.randf_range(6.1,8.63),_rand.randf()*TAU)
			for j in 72:
				var p := center+Vector3(_rand.randf_range(-12.,12.),_rand.randf_range(.23,4.8),_rand.randf_range(-11.,11.))
				_place("drift",p,.0,Vector3.ONE*_rand.randf_range(.075,.26))
		elif r.size.x>=6 and r.size.y>=6:
			var vertical := r.size.y>r.size.x
			var along := Vector3.BACK if vertical else Vector3.RIGHT
			var count := maxi(1,roundi(maxf(r.size.x,r.size.y))-2)
			for j in count:
				_place("viaduct",center+along*(j-(count-1)*.5),.0 if vertical else PI*.5)
			for side:int in [-1,1]:
				var pier := center+along.rotated(UP,PI*.5)*side*3.39
				_place("cable",pier-along*3.42+UP*.79,-PI*.5 if vertical else .0,Vector3(6.84,1.,1.))
				for end:int in [-1,1]:
					var p := pier + along * end * 3.42
					_place("beacon",p)
					_lamp(p+UP*1.07)
		else:
			var along := Vector3.BACK if r.size.y < r.size.x else Vector3.RIGHT
			for side:int in [-1,1]:
				var p := center+along.rotated(UP,PI*.5)*side*3.39
				_place("beacon",p)
				_lamp(p+UP*1.07)
	for block:Vector3 in blocks:
		var p := Vector3(block.x,0,block.z)
		var wide := Vector3(block.y,1.,block.y)
		var broken := _rand.randf()<.42
		match _chapter:
			0,1:
				_place("stump" if broken else "pillar",p,.25*PI,wide)
				if not broken:
					_lamp(p+UP*1.92)
			2:
				_place("kiln",p,.0,wide)
				_place("light_pool",p+UP*.097,.0,Vector3.ONE*6.2)
				_place("halo",p+UP*2.33,.0,Vector3.ONE*2.7)
			3:
				_place("pipes",p,.0,wide)
			4:
				_place("prism",p,.0,wide)
			5:
				_place("bell",p,.0,wide)
		for j in (6 if _chapter==1 else 3):
			var a := _rand.randf()*TAU
			_place("plants",p+Vector3.RIGHT.rotated(UP,a)*block.y*.83,a,Vector3.ONE*_rand.randf_range(.67,1.2))
		_place("scatter",p,_rand.randf()*TAU,Vector3.ONE*1.5)

func _surround() -> void:
	# Place the tallest architecture on the north and side horizons, away
	# from the south edge where it would obscure the player's footing.
	if _chapter==5:
		var bell_pos := Vector3(.0,-1.05,_bounds.position.y-3.53)
		_place("bell",bell_pos,.0,Vector3.ONE*2.9)
		_place("frame",bell_pos)
	for x in range(int(_bounds.position.x)-12,int(_bounds.end.x)+12,7):
		var z := int(_bounds.position.y)
		while z<_bounds.end.y and not _cells.has(Vector2i(x,z)):
			z += 1
		if z>=_bounds.end.y:
			continue
		var base := Vector3(x,0,z-6)
		# Inset corners can have a path immediately to one side.
		if not _coast_clear(base,4,12):
			continue
		if _chapter==5 and z==int(_bounds.position.y) and absf(x)<8.:
			continue
		if _chapter==1:
			_place("orchard",base+Vector3.BACK*1.21,_rand.randf()*TAU)
		else:
			_place("arcade",base)
			_falls(base,0.)
		var steeple := base-Vector3.BACK*_rand.randf_range(7.,13.)
		if _coast_clear(steeple,5,22):
			_place("spire",steeple,0.,Vector3.ONE*_rand.randf_range(.94,1.6))
	for side:int in [-1,1]:
		for z in range(int(_bounds.position.y)-5,int(_bounds.end.y)+6,7):
			var x := int(_bounds.position.x) if side==-1 else int(_bounds.end.x)-1
			while x>=_bounds.position.x and x<_bounds.end.x and not _cells.has(Vector2i(x,z)):
				x -= side
			if x<_bounds.position.x or x>=_bounds.end.x:
				continue
			var pos := Vector3(x+.5+side*6.,0.,z)
			if not _coast_clear(pos,4,10):
				continue
			var angle := -side*PI*.5
			var base := pos+Vector3.RIGHT*side*_rand.randf_range(6.,11.)
			if _coast_clear(base,4,16):
				_place("spire",base,angle,Vector3.ONE*_rand.randf_range(.78,1.14))
			if _chapter==1:
				_place("orchard",pos-Vector3.RIGHT*side*1.72,_rand.randf()*TAU,Vector3.ONE*_rand.randf_range(.89,1.26))
			elif _rand.randf()<.77:
				_place("arcade",pos,angle)
				_falls(pos,angle)
			else:
				_place("spire",pos,angle,Vector3.ONE*.54)

# The camera looks north. Tall structures in an inlet must not occlude
# another walkway behind them, even when approaching it across a bridge.
func _coast_clear(p:Vector3, half_width:int, clearance:int) -> bool:
	for x in range(floori(p.x)-half_width,ceili(p.x)+half_width):
		for z in range(floori(p.z)-clearance,ceili(p.z)+4):
			if _cells.has(Vector2i(x,z)):
				return false
	return true

func _falls(base:Vector3, yaw:float) -> void:
	_place("cascade",base+UP*.04,yaw,Vector3(5.67,7.74,1.))
	for j in 4:
		var p := base+Vector3(j*1.28-1.92,-3.59,.31).rotated(UP,yaw)
		_place("spray",p,.0,Vector3.ONE*5.56)

func _sea() -> void:
	var ocean := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = _bounds.size + Vector2.ONE*124.
	ocean.mesh = plane
	ocean.position = Vector3(_bounds.get_center().x,-3.72,_bounds.get_center().y)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = TIDE
	mat.set_shader_parameter("grain", BASALT)
	mat.set_shader_parameter("district", _occlusion)
	mat.set_shader_parameter("region", _map)
	mat.set_shader_parameter("deep",_colors[4])
	mat.set_shader_parameter("shallow",_colors[5])
	mat.set_shader_parameter("crest",_colors[6])
	ocean.material_override = mat
	add_child(ocean)
	# The grout sits directly beneath the cut faces of the flags.
	var grout := StandardMaterial3D.new()
	grout.albedo_color = _colors[0].darkened(.78)
	var g := Carver.new()
	for cell:Vector2i in _cells:
		var p := Vector3(cell.x,-.042,cell.y)
		g.face(p,p+Vector3.RIGHT,p+Vector3.RIGHT+Vector3.BACK,p+Vector3.BACK,Color.WHITE)
	var base := MeshInstance3D.new()
	base.mesh = g.bake()
	base.material_override = grout
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(base)

# District marks are inlaid into the same cut stone. Arrival and departure
# courts carry the full district emblem. Side courts carry a broken frieze.
func _frieze() -> ArrayMesh:
	var g := Carver.new()
	var brass := GOLD.lerp(_colors[1],.44)
	var grey := _colors[1].lerp(_colors[0],.32)
	var p := UP*.004
	for i in 4:
		var axis := Vector3.RIGHT.rotated(UP,PI*.5*i)
		var cross := axis.rotated(UP,PI*.5)
		for d:float in [5.15,5.36]:
			var corner := (axis+cross)*d+p
			g.face(corner,corner-axis*3.1,corner-axis*3.1+cross*.065,corner+cross*.065,grey)
			g.face(corner,corner-cross*3.1,corner-cross*3.1+axis*.065,corner+axis*.065,grey)
		var j := (axis+cross)*5.24 + p+UP*.003
		g.face(j+axis*.66,j+cross*.66,j-axis*.66,j-cross*.66,brass,METAL)
		j+= UP*.004
		g.face(j+axis*.49,j+cross*.49,j-axis*.49,j-cross*.49,_colors[0].darkened(.26))
		j+= UP*.004
		g.face(j+axis*.18,j+cross*.18,j-axis*.18,j-cross*.18,brass,METAL)
		g.band(p,4.57,.15,grey,13,PI*.5*i+.25,PI*.5-.5,Vector2.ZERO)
		g.band(p,4.23,.063,brass,13,PI*.5*i+.25,PI*.5-.5)
		g.band(p,4.1,.037,brass,13,PI*.5*i+.25,PI*.5-.5)
	return g.bake()

func _sigil() -> ArrayMesh:
	var g := Carver.new()
	var p := UP*.006
	var brass := GOLD.lerp(_colors[1],.32)
	var subtle := _colors[1].lerp(_colors[0],.39)
	match _chapter:
		0:
			# A capstan's six spokes and twisted rope.
			for j in 6:
				var arm := Vector3.RIGHT.rotated(UP,PI*j/3.)
				var side := arm.rotated(UP,PI*.5)
				g.face(p+arm*.8-side*.13,p+arm*3.39-side*.14,p+arm*3.39+side*.14,p+arm*.8+side*.13,subtle)
				g.face(p+arm*3.38-side*.23,p+arm*3.71-side*.23,p+arm*3.71+side*.23,p+arm*3.38+side*.23,brass,METAL)
			g.band(p,1.28,.19,brass,24)
			g.band(p,2.98,.34,subtle,32)
		1:
			# Flower of the orchard, repeated overlapping vesicas.
			for j in 6:
				var center := Vector3.RIGHT.rotated(UP,PI*j/3.)*1.97
				g.band(center+p,1.98,.104,subtle,42,.0,TAU,Vector2.ZERO)
				g.band(center+p+UP*.002,1.82,.038,brass,42)
			g.band(p,1.98,.09,brass)
		2:
			# Foundry wheel.
			for j in 24:
				var axis := Vector3.RIGHT.rotated(UP,j*PI/12.)
				var cross := axis.rotated(UP,PI*.5)
				g.face(p+axis*3.62-cross*.28,p+axis*3.99-cross*.21,p+axis*3.99+cross*.21,p+axis*3.62+cross*.28,brass,METAL)
				if j%3==0:
					g.face(p+axis*1.46-cross*.19,p+axis*3.29-cross*.30,p+axis*3.29+cross*.30,p+axis*1.46+cross*.19,subtle)
			g.band(p,3.62,.33,brass)
			g.band(p,1.51,.26,brass,24)
		3:
			# Ripples traced by four falling streams.
			for j in 4:
				var center := Vector3.RIGHT.rotated(UP,PI*j*.5)*2.26
				for size in [1.73,1.48,1.11,.41]:
					g.band(center+p,size,.058,brass,32)
			g.band(p,.88,.24,subtle,24,.0,TAU,Vector2.ZERO)
		4:
			# Two square panes making an eight-point window.
			for j in 8:
				var a := PI*.25*j
				if j<2:
					g.band(p,4.14,.087,brass,4,a)
					g.band(p,3.84,.13,subtle,4,a,TAU,Vector2.ZERO)
				var center := Vector3.RIGHT.rotated(UP,a)*1.85
				g.band(center+p,.78,.15,subtle,4,a)
			g.band(p,1.27,.084,brass,8)
		5:
			# A clock face with hour and minute hands.
			g.band(p,4.08,.15,brass,60)
			for j in 60:
				var axis := Vector3.RIGHT.rotated(UP,j*PI/30.)
				var cross := axis.rotated(UP,PI*.5)
				var length := 3.21 if j%5==0 else 3.65
				var size := .08 if j%5==0 else .029
				g.face(p+axis*length-cross*size,p+axis*3.87-cross*size,p+axis*3.87+cross*size,p+axis*length+cross*size,brass,METAL)
			for a in [1.51,2.65]:
				var axis := Vector3.RIGHT.rotated(UP,a)
				var cross := axis.rotated(UP,PI*.5)
				var length := 3.36 if a<2. else 2.24
				g.face(p-axis*.84,p+cross*.18,p+axis*length,p-cross*.18,brass,METAL)
			g.band(p+UP*.003,.62,.16,brass,24)
	g.band(p,4.42,.071,subtle,64,.0,TAU,Vector2.ZERO)
	g.band(p,4.59,.034,brass,64)
	return g.bake()

# A crooked tree with radial sprays of rose and peach. Its trunk grows out
# of the flooded garden, well beyond the traversable platform.
func _orchard() -> ArrayMesh:
	var g := Carver.new()
	var bark := Color("5e4346")
	g.rod(UP*-4.7,Vector3(.3,1.,.04),.42,bark)
	g.rod(Vector3(.3,.76,.04),Vector3(-.33,2.15,.0),.34,bark)
	for j in 8:
		var radial := Vector3.RIGHT.rotated(UP,2.39996*j)
		var along := radial.rotated(UP,PI*.5)
		var base := Vector3(-.3,1.96,.0)
		var elbow := base+radial*_rand.randf_range(.75,1.5)+UP*_rand.randf_range(.64,1.46)
		var end := elbow+radial*_rand.randf_range(.69,1.64)+UP*_rand.randf_range(.12,.93)
		if j==7:
			end = base+UP*3.66
		g.rod(base,elbow,.21,bark)
		g.rod(elbow,end,.14,bark)
		for k in 3:
			var tip := end+along*(k-1)*.68+UP*_rand.randf_range(-.3,.56)
			var color := _colors[3].lerp(Color("fff6c2"),_rand.randf_range(.01,.55)).darkened(_rand.randf_range(.0,.43))
			var width := _rand.randf_range(.71,1.28)
			g.lathe(tip,-.42,.48,width*.28,width,color.darkened(.3),6,Vector2(0,-.48),false)
			g.lathe(tip,.06,.58,width,width*.51,color,6,Vector2(0,-.48))
			for leaf in 6:
				var a := Vector3.RIGHT.rotated(UP,PI*leaf/3.)
				var b := a.rotated(UP,PI*.5)
				var stalk := tip + a*width*.86
				var petal := stalk+a*.43-UP*_rand.randf_range(.31,.88)
				g.tri(stalk-b*.26,stalk+b*.26,petal,color.lightened(.22),Vector2(0,-1.6))
		for k in 3:
			var leaf := end+radial*_rand.randf_range(.4,1.4)+along*_rand.randf_range(-1.33,1.33)
			var height := _rand.randf_range(1.15,2.48)
			g.rod(leaf,leaf-UP*height,.017,BRASS,METAL,3)
			g.lathe(leaf,-height,.29,.084,.084,Color("ffaf59"),4,LIT)
	return g.bake()

func _kiln() -> ArrayMesh:
	var g := Carver.new()
	g.lathe(ORIGIN,-.07,.4,1.07,.95,IRON)
	g.lathe(ORIGIN,.33,.11,1.04,1.04,BRASS,8,METAL)
	g.lathe(ORIGIN,.44,.76,.72,.67,LAMP,8,LIT)
	for j in 12:
		var a := Vector3.RIGHT.rotated(UP,PI*j/6.)
		g.lathe(a*.82,.44,.79,.16,.16,IRON,6,METAL)
	g.lathe(ORIGIN,1.2,.12,.98,.97,BRASS,8,METAL)
	g.lathe(ORIGIN,1.32,.38,.97,.58,IRON)
	g.lathe(ORIGIN,1.7,.078,.61,.61,GOLD,8,METAL)
	g.lathe(ORIGIN,1.778,.31,.48,.46,IRON)
	g.lathe(ORIGIN,2.088,.016,.39,.39,LAMP,8,LIT)
	for j in 9:
		var a := Vector3.RIGHT.rotated(UP,TAU*j/9.)
		g.lathe(a*.42,1.92,.27,.106,.106,BRASS,4,METAL)
	return g.bake()

func _pipes() -> ArrayMesh:
	var g := Carver.new()
	g.lathe(ORIGIN,.0,.26,1.03,1.,IRON)
	g.lathe(ORIGIN,.26,.16,1.,.81,_colors[1])
	g.lathe(ORIGIN,.42,.08,.82,.82,GOLD,8,METAL)
	for j in 8:
		var p := Vector3.RIGHT.rotated(UP,PI*j/4.)*.61
		var h := 1.67-.62*p.z+_rand.randf_range(-.3,.27)
		g.lathe(p,.5,h-.5,.194,.16,_colors[1],8,METAL)
		g.lathe(p,h,.082,.19,.19,GOLD,8,METAL)
		g.lathe(p,h+.082,.01,.14,.14,IRON,8)
		g.lathe(p,.67,.085,.198,.198,_colors[6],8,LIT)
	g.lathe(ORIGIN,.5,1.72,.36,.28,GOLD,8,METAL)
	g.lathe(ORIGIN,2.22,.07,.33,.33,BRASS,8,METAL)
	g.lathe(ORIGIN,2.29,.023,.24,.24,_colors[6],8,LIT)
	return g.bake()

func _prism() -> ArrayMesh:
	var g := Carver.new()
	g.lathe(ORIGIN,.0,.26,1.03,1.,_colors[1])
	g.lathe(ORIGIN,.26,.138,1.,.77,BRASS,8,METAL)
	g.lathe(ORIGIN,.398,.38,.73,.54,IRON)
	g.lathe(ORIGIN,.778,.14,.68,.68,GOLD,8,METAL)
	var mid := UP*1.49
	var high := UP*2.55
	var bottom := UP*.81
	for j in 6:
		var a := mid+Vector3.RIGHT.rotated(UP,j*PI/3.)*.58
		var b := mid+Vector3.RIGHT.rotated(UP,(j+1)*PI/3.)*.58
		var paint := _colors[6].lerp(Color("45307b"),.24*float(j%4))
		g.tri(bottom,a,b,paint,Vector2(.52,.44))
		g.tri(high,b,a,paint,Vector2(.64,.72))
		g.rod(a,b,.035,GOLD,METAL)
		g.rod(high,a,.03,GOLD,METAL)
		g.rod(bottom,a,.03,GOLD,METAL)
		var d := Vector3.RIGHT.rotated(UP,(j+.5)*PI/3.)*.76
		g.lathe(d,.4,.41,.11,.12,GOLD,6,METAL)
		g.lathe(d,.81,.42,.128,.0,INLAY,6,METAL)
	return g.bake()

func _bell_frame() -> ArrayMesh:
	var g := Carver.new()
	for side:int in [-1,1]:
		var p := Vector3(side*3.9,0,0)
		g.lathe(p,-3.6,10.42,.74,.48,IRON)
		g.lathe(p,6.82,.14,.63,.63,GOLD,8,METAL)
		g.lathe(p,6.96,2.46,.49,.0,BRASS,8,METAL)
		for h in [1.32,2.36,5.74]:
			g.lathe(p,h,.16,.72,.72,GOLD,8,METAL)
		g.rod(p+UP*3.68,p*.35+UP*6.32,.17,BRASS,METAL)
		g.rod(p+UP*3.56,p*.35+UP*6.18,.084,INLAY,METAL)
		g.lathe(p,1.48,.88,.62,.62,LAMP,8,LIT)
	g.box(UP*6.42,Vector3(8.96,.54,.64),IRON)
	g.box(UP*6.67,Vector3(9.08,.11,.71),GOLD,METAL)
	g.box(UP*6.17,Vector3(9.08,.11,.71),GOLD,METAL)
	_ogive(g,UP*6.61,3.97,3.26,.24,GOLD,METAL)
	return g.bake()

func _bell() -> ArrayMesh:
	var g := Carver.new()
	g.lathe(ORIGIN,.0,.12,1.0,1.0,BRASS,16,METAL)
	g.lathe(ORIGIN,.12,.08,1.0,.96,INLAY,16,METAL)
	g.lathe(ORIGIN,.2,.31,.96,.71,BRASS,16,METAL)
	g.lathe(ORIGIN,.51,.094,.74,.72,GOLD,16,METAL)
	g.lathe(ORIGIN,.604,.72,.72,.58,BRASS,16,METAL)
	g.lathe(ORIGIN,1.324,.066,.61,.61,INLAY,16,METAL)
	g.lathe(ORIGIN,1.390,.24,.61,.34,BRASS,16,METAL)
	for j in 12:
		var a := Vector3.RIGHT.rotated(UP,PI*j/6.)
		var cross := a.rotated(UP,PI*.5)
		var mid := a*.659+UP*.968
		var axis := UP*.278-a*.053
		g.face(mid-axis,mid+cross*.095,mid+axis,mid-cross*.095,INLAY,METAL)
	g.lathe(ORIGIN,1.63,.13,.26,.27,IRON,12,METAL)
	var v := UP*1.92 + Vector3.RIGHT*.22
	for j in range(1,13):
		var w := UP*1.92 + Vector3.RIGHT.rotated(Vector3.BACK,j*PI/6.)*.22
		g.rod(v,w,.076,GOLD,METAL)
		v = w
	return g.bake()
