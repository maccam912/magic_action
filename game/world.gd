## Vesper's eroded coast and its roads use the same triangulation as gameplay.
extends Node3D

const GROUND := preload("res://shaders/world/uplands.gdshader")
const GROWTH := preload("res://shaders/world/growth.gdshader")
const WISPS := preload("res://shaders/world/wisps.gdshader")
const LEAVES := preload("res://art/world/broadleaf.png")
const ROAD := preload("res://art/world/road.png")
const STONE := preload("res://shaders/world/stone.gdshader")
const TIDE := preload("res://shaders/world/tide.gdshader")
const LIGHT := preload("res://shaders/world/glimmer.gdshader")
const BASALT := preload("res://art/world/basalt.png")
const GOLD := Color("d79c50")
const INLAY := Color("f3d18a")
const BRASS := Color("89623e")
const IRON := Color("323743")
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
	var coarse := PackedInt32Array()

	# Preserve the same silhouette at distance without drawing fine roots,
	# leaf tips and hanging blossoms on every tree on the horizon.
	func retain(first:int) -> void:
		coarse.append_array(indices.slice(first))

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
		var lods := {}
		if not coarse.is_empty(): lods[.044] = coarse
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],lods)
		return mesh

var _chapter: int
var _rand := RandomNumberGenerator.new()
var _colors: Array[Color] = []
var _models: Dictionary = {}
var _materials: Dictionary = {}
var _batch: Dictionary = {}
var _bounds: Rect2
var _stone: ShaderMaterial
var _earth: ShaderMaterial
var _targets := PackedVector4Array()
var _distances := PackedFloat32Array()
var _occlusion: Texture2D
var _map: Vector4
var _atlas
var _mask: Image
var _noise := FastNoiseLite.new()
var environment: Environment

# Turf, sunlit grass, earth, bark, crown, foliage edging, moisture and
# remaining fraction of the old road, from the coast to the high belfry.
const REGIONS := [
	["376856","929355","977b58","51362b","65834b","e7b957",.76,.19],
	["477343","abb546","8b6148","5e3c37","cb5662","ffb987",.58,.05],
	["633e35","b36138","655054","342a31","824535","e15d35",.16,.28],
	["23695c","88b265","545764","443f48","349684","a0d8c6",.97,.11],
	["514260","a485b1","856f78","322943","725485","ebb7f1",.49,.30],
	["80624b","caa767","91705d","624e42","c3773e","ffe496",.42,.24],
]
const DENSITY := 2
var _region: Array[Color] = []

func build(chapter:int, atlas, seed_value:int) -> void:
	_chapter = chapter
	_atlas = atlas
	_bounds = atlas.bounds
	_targets.resize(9)
	_distances.resize(_targets.size())
	_rand.seed = seed_value ^ 164401
	_noise.seed = seed_value
	_noise.frequency = .13
	_noise.fractal_octaves = 3
	for hex in DISTRICTS[_chapter]: _colors.append(Color(hex))
	for i in 6: _region.append(Color(REGIONS[_chapter][i]))
	_light()
	_footprint()
	_materials_setup()
	_uplands()
	_coast()
	_sea()
	_make_models()
	_scatter_landscape()
	_flush()
	# Geometry and materials now belong to their instances.
	_mask = null
	_models.clear()
	_materials.clear()
	_batch.clear()

# Up to eight nearby foes and the hero share a small set of contact
# shadows. The same positions protect sightlines through large props.
func follow(focus:Vector3, foes:Array=[]) -> void:
	_targets[0] = Vector4(focus.x,focus.y,focus.z,1.)
	var center := Vector2(focus.x,focus.z)
	var count := 1
	for foe in foes:
		var p:Vector2 = foe.p
		var distance := p.distance_squared_to(center)
		if foe.hp<=0 or distance>324.: continue
		# A trailing patrol can catch up during another encounter. Keep
		# the closest combatants visible independent of their spawn order.
		var slot := count
		while slot>1 and distance<_distances[slot-1]:
			if slot<_targets.size():
				_targets[slot] = _targets[slot-1]
				_distances[slot] = _distances[slot-1]
			slot -= 1
		if slot==_targets.size(): continue
		var radius := 1.55 if foe.elite or foe.kind=="seal" else .98
		_targets[slot] = Vector4(p.x,_atlas.height(p),p.y,radius)
		_distances[slot] = distance
		count = mini(count+1,_targets.size())
	for mat:ShaderMaterial in [_stone,_earth]:
		mat.set_shader_parameter("participants",_targets)
		mat.set_shader_parameter("actor_count",count)

func _at(p:Vector2, altitude:=.0) -> Vector3:
	return Vector3(p.x,_atlas.height(p)+altitude,p.y)

func _roll(a:float,b:float) -> float:
	return _rand.randf_range(a,b)

func _radial() -> Vector3:
	return Vector3.RIGHT.rotated(UP,_rand.randf()*TAU)

func _light() -> void:
	var weather := WorldEnvironment.new()
	var env := Environment.new()
	weather.environment = env
	environment = env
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
	env.fog_depth_end = 180.0
	env.fog_depth_curve = 1.0
	env.fog_sky_affect = .0
	env.fog_light_color = _colors[9]
	env.fog_light_energy = .70
	env.fog_density = .95
	env.glow_enabled = true
	env.glow_intensity = .78
	env.glow_strength = 1.05
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	add_child(weather)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-39,138,0)
	sun.light_color = _colors[8]
	sun.light_energy = 1.44
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 38.
	sun.directional_shadow_split_1 = .68
	sun.shadow_opacity = .98
	sun.shadow_normal_bias = .72
	sun.shadow_bias = .045
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-27,-51,0)
	rim.light_color = _colors[6]
	rim.light_energy = .49
	add_child(rim)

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
			if _materials.has(key) or key in ["scatter","pebbles"]:
				node.visibility_range_end = 98. if key in ["wisps","halo"] else 48.
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				node.visibility_range_end = 168. if key in ["tree","copse","vault"] else 98.
			node.extra_cull_margin = 1.7 if key in ["drift","wisps","petals"] else .4
			add_child(node)

# A small control texture stores land coverage, short-range occlusion and
# foot traffic. The walking surface itself is never inferred from this mask.
func _footprint() -> void:
	var width := ceili(_bounds.size.x * DENSITY)
	var height := ceili(_bounds.size.y * DENSITY)
	_mask = Image.create_empty(width,height,false,Image.FORMAT_RGB8)
	_map = Vector4(_bounds.position.x,_bounds.position.y,1./_bounds.size.x,1./_bounds.size.y)
	# Scanline fill treats sea inlets and enclosed pools identically, even
	# if cut across the same row several times by an overhanging peninsula.
	var rows := []
	for i in height: rows.append([])
	for ring:PackedVector2Array in _atlas.polygons:
		var a := (ring[-1]-_bounds.position)*DENSITY
		for p in ring:
			var b := (p-_bounds.position)*DENSITY
			for y in range(ceili(minf(a.y,b.y)-.5),ceili(maxf(a.y,b.y)-.5)):
				var t := (y+.5-a.y)/(b.y-a.y)
				rows[y].append(ceili(lerpf(a.x,b.x,t)-.5))
			a = b
	for y in height:
		var line: Array = rows[y]
		line.sort()
		for i in range(1,line.size(),2):
			if line[i] > line[i-1]:
				_mask.fill_rect(Rect2i(line[i-1],y,line[i]-line[i-1],1),Color.RED)
	for path:PackedVector2Array in _atlas.paths:
		for i in range(1,path.size()):
			var r := 4.35 + sin(path[i].x*.31 + path[i].y*.22)*.68
			_stain(path[i],r,2)
			_stain(path[i-1].lerp(path[i],.5),r,2)
	for i in _atlas.rooms.size():
		var court:bool = (i==_atlas.rooms.size()-1 or i in _atlas.seals)
		_stain(_atlas.rooms[i],9.1 if court else 5.65,2)
	_stain(_atlas.rooms[0] + Vector2.DOWN*4.,5.,2)
	_stain(_atlas.exit_pos,6.2,2)
	for block:Vector3 in _atlas.blocks:
		_stain(Vector2(block.x,block.z),block.y*2.64,1)
	_mask.generate_mipmaps()
	_occlusion = ImageTexture.create_from_image(_mask)

func _stain(center:Vector2,radius:float,channel:int) -> void:
	var c := (center-_bounds.position)*DENSITY
	var radius_px := radius*DENSITY
	var r := ceili(radius_px)
	for y in range(maxi(0,int(c.y)-r),mini(_mask.get_height(),int(c.y)+r+1)):
		for x in range(maxi(0,int(c.x)-r),mini(_mask.get_width(),int(c.x)+r+1)):
			var d := Vector2(x+.5,y+.5).distance_to(c)/radius_px
			if d>=1.: continue
			var texel := _mask.get_pixel(x,y)
			texel[channel] = maxf(texel[channel],1.-smoothstep(.12,1.,d))
			_mask.set_pixel(x,y,texel)

func _materials_setup() -> void:
	_stone = ShaderMaterial.new()
	_stone.shader = STONE
	_stone.set_shader_parameter("grain",BASALT)
	_stone.set_shader_parameter("leaves",LEAVES)
	_stone.set_shader_parameter("moss",_region[0])
	_stone.set_shader_parameter("caustic",_colors[6])
	_stone.set_shader_parameter("damp",REGIONS[_chapter][6])
	var leaf := ShaderMaterial.new()
	leaf.shader = GROWTH
	for key in ["grass","herbs","plants","petals"]: _materials[key] = leaf
	var wisps := ShaderMaterial.new()
	wisps.shader = WISPS
	wisps.set_shader_parameter("mist",_colors[7].lightened(.32))
	wisps.set_shader_parameter("grain",BASALT)
	_materials["wisps"] = wisps
	for key in ["halo","drift"]:
		var mat := ShaderMaterial.new()
		mat.shader = LIGHT
		mat.set_shader_parameter("floating",1. if key=="drift" else .0)
		mat.set_shader_parameter("fire",.0 if key=="drift" else 1.)
		_materials[key] = mat

func _instance(mesh:Mesh, mat:Material, cast:=false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	if not cast: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _uplands() -> void:
	var mat := ShaderMaterial.new()
	_earth = mat
	mat.shader = GROUND
	mat.set_shader_parameter("grain",BASALT)
	mat.set_shader_parameter("cobbles",ROAD)
	mat.set_shader_parameter("district",_occlusion)
	mat.set_shader_parameter("region",_map)
	mat.set_shader_parameter("turf",_region[0])
	mat.set_shader_parameter("verge",_region[1])
	mat.set_shader_parameter("loam",_region[2])
	mat.set_shader_parameter("ash",_colors[0].lightened(.16))
	mat.set_shader_parameter("fissure",_colors[6])
	mat.set_shader_parameter("damp",REGIONS[_chapter][6])
	mat.set_shader_parameter("paving",REGIONS[_chapter][7])
	mat.set_shader_parameter("heat",1. if _chapter==2 else .0)
	var points: PackedVector3Array = _atlas.surface
	var averaged := {}
	for i in range(0,points.size(),3):
		var n := (points[i+2]-points[i]).cross(points[i+1]-points[i])
		for j in 3:
			var p := points[i+j]
			averaged[p] = averaged.get(p,ORIGIN) + n
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in points.size(): normals[i] = averaged[points[i]].normalized()
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_instance(mesh,mat)

func _coast() -> void:
	var pieces := {}
	for ring:PackedVector2Array in _atlas.polygons:
		var columns := []
		for i in ring.size():
			var p := ring[i]
			var top := _at(p)
			var along := ring[i-1].direction_to(ring[(i+1)%ring.size()])
			var out := Vector3(along.y,0.,-along.x)
			var shift := _noise.get_noise_2dv(p)
			var lip := top - UP*_roll(.14,.36) + out*_roll(.08,.29)
			var rim := top - UP*_roll(.65,1.42) + out*(.38+shift*.34)
			var base := Vector3(p.x,_atlas.water_level-1.,p.y) + out*maxf(.1,1.04+shift*1.33)
			var middle := rim.lerp(base,.31+.12*shift) + out*shift
			var seam := middle - UP*_roll(.12,.30) + out*.27
			columns.append([top,lip,rim,middle,seam,base])
		for i in ring.size():
			var key := Vector2i((ring[i]/48.).floor())
			if not pieces.has(key): pieces[key]=Carver.new()
			var g: Carver = pieces[key]
			var lo:Array = columns[i-1]
			var hi:Array = columns[i]
			var pigment := _colors[0].lightened(_roll(-.11,.09))
			g.face(lo[0],hi[0],hi[1],lo[1],_region[1].darkened(_roll(.03,.3)))
			g.face(lo[1],hi[1],hi[2],lo[2],pigment)
			g.face(lo[2],hi[2],hi[3],lo[3],pigment.darkened(.26))
			g.face(lo[3],hi[3],hi[4],lo[4],pigment)
			g.face(lo[4],hi[4],hi[5],lo[5],pigment.darkened(.35))
	for g:Carver in pieces.values(): _instance(g.bake(),_stone)

func _sea() -> void:
	var plane := PlaneMesh.new()
	plane.size = _bounds.size + Vector2.ONE*800.
	var mat := ShaderMaterial.new()
	mat.shader = TIDE
	mat.set_shader_parameter("grain",BASALT)
	mat.set_shader_parameter("district",_occlusion)
	mat.set_shader_parameter("region",_map)
	mat.set_shader_parameter("deep",_colors[4])
	mat.set_shader_parameter("shallow",_colors[5])
	mat.set_shader_parameter("crest",_colors[6])
	var water := _instance(plane,mat)
	water.position = Vector3(_bounds.get_center().x,_atlas.water_level,_bounds.get_center().y)

func _make_models() -> void:
	_models["vault"] = _vault()
	_models["pillar"] = _pillar(false)
	_models["stump"] = _pillar(true)
	_models["lantern"] = _lantern()
	_models["drift"] = _card(Color(_colors[3].srgb_to_linear(),1.),-.83)
	_models["halo"] = _card(Color(1.,.33,.08,.43),-.84)
	_models["wisps"] = _card(Color.WHITE,-.37)
	_models["plants"] = _ferns()
	_models["petals"] = _petals()
	_models["grass"] = _field_grass()
	_models["herbs"] = _wildflowers()
	_models["pebbles"] = _rocks(1)
	_models["boulder"] = _rocks(0)
	_models["skerry"] = _rocks(2)
	_models["scatter"] = _scatter()
	_models["tree"] = _tree(0)
	_models["copse"] = _tree(1)
	_models["feature"] = _models["stump"] if _chapter<2 else [_kiln,_pipes,_prism,_bell][_chapter-2].call()

func _lamp(base:Vector3, scale_by:=1.) -> void:
	_place("lantern",base,.0,Vector3.ONE*scale_by)
	_place("halo",base+Vector3(.0,.59,.22)*scale_by,.0,Vector3.ONE*4.4*scale_by)

func _scatter_landscape() -> void:
	# Sample the same lattice as navigation. A fixed seed controls all jitter,
	# not frame rate, rendering order, or the order of gameplay events.
	var depth:PackedFloat32Array = _atlas.samples
	var width:int = _atlas.pitch
	var step:float = _atlas.STEP
	for i in depth.size():
		var edge := depth[i]
		if edge<.0: continue
		var p := _bounds.position + Vector2(i%width+_roll(-.46,.46),i/width+_roll(-.46,.46))*step
		var mask := _mask.get_pixelv(Vector2i((p-_bounds.position)*DENSITY))
		if mask.r<.1: continue
		var tuft := _noise.get_noise_2dv(p)
		var gust := _noise.get_noise_2dv(p*.45+Vector2(77.,53.))
		var h := _at(p)
		var weight := clampf(.78 + tuft*.83 + gust - mask.b*1.35 + mask.g*.83,.0,1.18)
		var size := _roll(.59,1.13) * clampf(weight+.24,.28,1.35)
		if edge<1.25:
			weight = 1.
			size = _roll(.75,1.35)
		if _chapter==2:
			weight *= .39
			size *= .82
		if _rand.randf()<weight:
			_place("grass",h,_rand.randf()*TAU,Vector3(1.41,size,1.41))
		if weight>.48 and _rand.randf()<.19:
			var count := 2 if tuft>.26 else 1
			for k in count:
				_place("grass",h + _radial()*.36,_rand.randf()*TAU,Vector3.ONE*size)
		if weight>.36 and ((gust>.067 and tuft>.06 and _rand.randf()<.45) or _rand.randf()<.035):
			_place("herbs",h,_rand.randf()*TAU,Vector3.ONE*size)
		elif weight>.62 and _rand.randf()<.097:
			_place("plants",h,_rand.randf()*TAU,Vector3.ONE*size)
		if _rand.randf() < (.19 if _chapter==2 else .082):
			_place("pebbles",h,_rand.randf()*TAU,Vector3.ONE * _roll(.56,1.18))
		if _rand.randf()<.27:
			_place("scatter",h+UP*.018,_rand.randf()*TAU,Vector3.ONE*_roll(.41,1.04))
		if _rand.randf()<.21:
			_place("drift",h+UP*_roll(.31,3.88),.0,Vector3.ONE*_roll(.09,.25))
			if tuft>.11 and _chapter in [0,1,3,5]:
				_place("petals",h,tuft*TAU)
		if _rand.randf()<.007:
			_place("wisps",h+UP*_roll(.37,1.35),.0,Vector3(_roll(5.,14.),_roll(1.22,3.45),1.))
	_fringes()
	_obstacles()

# Keep the arrival view open between the near ridge and the skyline.
func _open_vista(p:Vector2) -> bool:
	return (p.y>4. and absf(p.x)<12.) or (p.y>-18. and absf(p.x)<3.)

func _fringes() -> void:
	for ring:PackedVector2Array in _atlas.polygons:
		var last := ring[-1]
		var interval := _roll(.8,2.5)
		for p in ring:
			if p.distance_to(last)<interval: continue
			interval = _roll(1.23,3.22)
			var outward := last.direction_to(p).orthogonal()
			last = p
			var clear := true
			for h in _atlas.hazards:
				if _atlas.crossing(p,h,1.2):
					clear = false
					break
			if not clear: continue
			var spat := p + outward*_roll(.66,1.08)
			if _atlas.contains(spat): continue
			var base := _at(p)
			var stone := Vector3(spat.x,base.y,spat.y)
			var size := _roll(1.12,2.24)
			var height:float = base.y-_atlas.water_level
			var eroded := _noise.get_noise_2dv(spat*.51+Vector2(35.,68.))
			var rise := _roll(.38,.63) + eroded*.22
			var twist := _rand.randf()*TAU
			if eroded>-.29:
				_place("skerry",stone-UP*(height*.84),twist,Vector3(size,height*rise,size*.87),eroded*.36)
			var wood:float = [.052,.18,.026,.097,.085,.052][_chapter]
			if _rand.randf()<wood and not _atlas.contains(p+outward*3.1):
				var tree_base := base + Vector3(outward.x,.0,outward.y)*1.68
				var scale_by := _roll(.80,1.44)
				var key := "tree" if _rand.randf()<.55 else "copse"
				var yaw := _rand.randf()*TAU
				if not _open_vista(spat):
					_place("skerry",tree_base-UP*height,.0,Vector3(2.24,height*1.09,2.07))
					_place(key,tree_base-UP*height*.05,yaw,Vector3.ONE*scale_by)
			if _rand.randf()<.39:
				_place("pebbles",base,_rand.randf()*TAU,Vector3.ONE*_roll(1.,1.45))
			if _rand.randf() <.36:
				_place("plants",base,_rand.randf()*TAU,Vector3.ONE*_roll(.62,1.13))

func _obstacles() -> void:
	for block:Vector3 in _atlas.blocks:
		var p := Vector2(block.x,block.z)
		var r := block.y
		var at := _at(p,-.08)
		var yaw := _rand.randf()*TAU
		var size := Vector3(r,minf(1.24,r),r)
		var roll := _rand.randf()
		var tree_chance:float = [.40,.75,.23,.58,.46,.33][_chapter]
		if roll<tree_chance:
			var key := "tree" if roll<tree_chance*.42 else "copse"
			var width := clampf(r*.91,.75,1.27)
			var scale_by := Vector3(width,_roll(.77,1.23),width)
			if _open_vista(p): _place("boulder",at,yaw,size)
			else: _place(key,at,yaw,scale_by)
		elif roll>.826 and r>.96 and p.distance_to(_atlas.rooms[0])>18.:
			_place("vault",at,yaw,Vector3(minf(1.29,r),size.y,minf(1.29,r)))
		elif roll < tree_chance + (1.-tree_chance)*.36:
			_place("boulder",at,yaw,size)
		elif roll < tree_chance + (1.-tree_chance)*.57:
			_place("pillar",at,yaw,size)
			_lamp(at+UP*1.92*size.y)
		else:
			_place("feature",at,yaw,size)
		for i in 6:
			var q := p + Vector2.RIGHT.rotated(_rand.randf()*TAU)*r*_roll(.94,1.27)
			_place("plants" if i%2 else "herbs",_at(q),_rand.randf()*TAU,Vector3.ONE*_roll(.87,1.24))

# Tufts are deliberately open silhouettes. A patch costs a few dozen opaque
# triangles instead of overlapping alpha cards across the whole near field.
func _field_grass() -> ArrayMesh:
	var g := Carver.new()
	for i in 6:
		var root := _radial()*_roll(.0,.68)
		var shade := _region[0].lerp(_region[1],_roll(.04,.62))
		var height := _roll(.32,.79)
		for j in 9:
			var dir := _radial()
			var axis := dir.rotated(UP,PI*.5)
			var foot := root + dir*_roll(.01,.13) - UP*.102
			var tip := foot + dir*_roll(.08,.33) + UP*height*_roll(.55,1.26)
			var span := axis*_roll(.025,.061)
			var paint := shade.lerp(_region[1],_roll(.04,.47))
			var k := g.pos.size()
			g.tri(foot-span,foot+span,tip,paint)
			g.col[k] = paint.darkened(.66).srgb_to_linear()
			g.col[k+1] = g.col[k]
			g.col[k+2] = paint.lightened(.13).srgb_to_linear()
			g.attr[k+2] = Vector2(.63,.04)
			for m in 3: g.nrm[k+m] = (UP+dir*.18).normalized()
	return g.bake()

func _wildflowers() -> ArrayMesh:
	var g := Carver.new()
	for i in 11:
		var root := _radial()*_roll(.0,.49) - UP*.085
		var end := root + UP*_roll(.42,.91) + _radial()*.15
		var span := Vector3.RIGHT*_roll(.012,.022)
		var tint := _region[0].lerp(_region[1],_roll(.15,.8))
		var bud := _colors[3].lerp(_region[5],_roll(.16,.79)).lightened(_roll(.07,.33))
		var k := g.pos.size()
		g.face(root-span,root+span,end+span*.6,end-span*.6,tint)
		g.attr[k+2] = Vector2(.52,.02)
		g.attr[k+3] = g.attr[k+2]
		for j in 4:
			var dir := Vector3.RIGHT.rotated(UP,PI*.5*j+float(i))
			var side := dir.rotated(UP,PI*.5)
			var length := _roll(.072,.16)
			var edge := end+dir*length+UP*_roll(.014,.091)
			g.tri(end,edge-side*length*.47,edge+side*length*.47,bud,Vector2(.52,.20))
		for m in range(k,g.pos.size()): g.nrm[m] = UP
	return g.bake()

func _ferns() -> ArrayMesh:
	var g := Carver.new()
	for i in 10:
		var radial := Vector3.RIGHT.rotated(UP,2.4*i)
		var side := radial.rotated(UP,PI*.5)
		var h := _roll(.39,1.06)
		var radius := _roll(.46,.89)
		var tip := radial*radius + UP*h*.51
		var stem := Vector3.DOWN*.06
		var tint := _region[0].lerp(_region[1],_roll(.06,.43))
		for j in range(1,6):
			var t := j*.2
			var point := (-UP*.06).lerp(tip,t) + UP*h*t*(1.-t)*1.8
			var k := g.pos.size()
			g.face(stem-side*.014,stem+side*.014,point+side*.014,point-side*.014,tint)
			var pigment := tint.lightened(t*.16)
			for sign_x:float in [-1.,1.]:
				var blade := point + radial*.11 + side*_roll(.122,.20)*sign_x*(1.15-t*.73)
				g.tri(stem,point,blade+UP*.044,pigment)
			for m in range(k,g.pos.size()):
				g.attr[m] = Vector2(clampf((g.pos[m].y+.05)*.6,.0,.55),.036)
				g.nrm[m] = (UP+radial*.42).normalized()
			stem = point
	return g.bake()

# A striated eroded basalt stack. Successive rings have different slopes
# and offsets, so the rocks won't read as repeated low-poly spheres.
func _outcrop(g:Carver, base:Vector3, span:Vector3, paint:Color, sides:int, coastal:=false) -> void:
	var floor_ring := PackedVector3Array()
	var crown := PackedVector3Array()
	var waist := PackedVector3Array()
	var lean := _radial() * _roll(.03,.13)
	for i in sides:
		var angle := (i+_roll(-.14,.14))*TAU/sides
		var d := Vector3.RIGHT.rotated(UP,-angle) * _roll(.76,1.14)
		var q := Vector3.UP * (1.+d.dot(lean)+_roll(-.05,.05))
		floor_ring.append(base+(d*.89-UP*.61)*span)
		waist.append(base+(d+q*_roll(.18,.65))*span)
		var taper := _roll(.56,.88)
		if coastal:
			taper -= .16
			q.y = .81+(q.y-1.)*.48
		crown.append(base+(d*taper+q+lean)*span)
	var top := base+(UP*(.96 if coastal else 1.01)+lean)*span
	for i in sides:
		var tint := paint.darkened(_roll(.08,.28))
		var first := g.pos.size()
		g.face(floor_ring[i-1],floor_ring[i],waist[i],waist[i-1],tint.darkened(.20))
		g.tri(waist[i-1],waist[i],crown[i],tint)
		g.tri(waist[i-1],crown[i],crown[i-1],tint.lightened(.043))
		g.tri(crown[i-1],crown[i],top,paint)
		if coastal:
			for j in range(first,g.pos.size()):
				var n := (g.pos[j]-base)/span
				n.y = maxf(.0,n.y-.57)*3.21
				g.nrm[j] = g.nrm[j].lerp(n.normalized(),.75).normalized()

func _rocks(key:int) -> ArrayMesh:
	var g := Carver.new()
	match key:
		0:
			_outcrop(g,ORIGIN,Vector3(1.,1.1,.81),_colors[0],8)
			for i in 7:
				var p := _radial()*_roll(.51,1.02)
				var color := _colors[0].lerp(_colors[1],_rand.randf())
				_outcrop(g,p,Vector3(_roll(.21,.41),_roll(.21,1.1),_roll(.18,.41)),color,6)
		1:
			for i in 7:
				var p := _radial()*_roll(.0,.83)
				var s := _roll(.06,.31)
				_outcrop(g,p,Vector3(s,s*_roll(.29,.84),s*.74),_colors[1].darkened(_roll(.04,.41)),5)
		2:
			_outcrop(g,ORIGIN,Vector3(1.13,1.,.99),_colors[0].darkened(.20),7,true)
			for i in 3:
				var p := _radial()*_roll(.35,.94)
				_outcrop(g,p,Vector3(.71,_roll(.25,.67),.82),_colors[0].darkened(.32),5,true)
	return g.bake()

func _petals() -> ArrayMesh:
	var g := Carver.new()
	var petal := _region[5].lerp(_colors[3],.65).lightened(.2)
	for i in 3:
		var anchor := Vector3.RIGHT.rotated(UP,i*TAU/3.)*.61
		var side := Vector3(.01,.035,.043)
		var length_axis := Vector3(.096,-.02,.0)
		var tag := Vector2(-1.-i,.26)
		g.face(anchor-side,anchor+length_axis,anchor+side,anchor-length_axis,petal,tag)
	return g.bake()

# Tapered branches have dark undersides, a sunward lip and exposed cores.
# Extend each joint inside the next cylinder so forked limbs meet properly.
func _twig(g:Carver, a:Vector3, b:Vector3, base:float, tip:float, bark:Color, sides:=6) -> void:
	var first := g.indices.size()
	var axis := a.direction_to(b)
	var v := axis.cross(UP if absf(axis.y)<.92 else Vector3.RIGHT).normalized()
	var low := a-axis*base*.41
	var high := b+axis*tip*.34
	for i in sides:
		var w := v.rotated(axis,-TAU/sides)
		var pigment := bark.darkened(.08-.085*(w.y+v.y)+_roll(.0,.17))
		g.face(low+v*base,low+w*base,high+w*tip,high+v*tip,pigment)
		v = w
	if base>=.16: g.retain(first)

func _bough(g:Carver, foot:Vector3, span:float, height:float, tint:Color) -> void:
	# The arrangement is deliberately asymmetric. Wind runs through fine
	# leaf tips, not the main boughs. The orchard also sheds long catkins.
	var first := g.pos.size()
	var top := foot + UP*height*.79
	var base := foot - UP*height*.72
	var cells := 8
	var waist := PackedVector3Array()
	var ridge := PackedVector3Array()
	for j in cells:
		var d := Vector3.RIGHT.rotated(UP,-TAU*j/cells)
		var edge := foot + d*_roll(.85,1.21)*span + UP*_roll(-.24,.02)*height
		var lip := foot + d*_roll(.60,.91)*span + UP*_roll(.19,.64)*height
		waist.append(edge)
		ridge.append(lip)
		var side := d.rotated(UP,PI*.5)
		for k in 3:
			var origin := edge.lerp(lip,k*.39)
			var place := origin + side*_roll(-.37,.37)*span
			var peak := place + d*_roll(.14,.37)*span + UP*_roll(-.24,.21)*height
			var width := _roll(.16,.45)*span
			var color := tint.lightened(_roll(-.13,.18))
			g.tri(origin-side*width,peak,origin+side*.13,color,Vector2(0,-1.38))
			g.tri(origin-UP*.24,peak,origin+UP*.14,color.lightened(.09),Vector2(0,-1.41))
		if _chapter in [1,3] and _rand.randf()<.50:
			var tail := edge-UP*_roll(.61,2.21)
			for k in 6:
				var v := edge.lerp(tail,k/6.)
				var w := edge.lerp(tail,(k+1)/6.)
				var width := side*_roll(.08,.21)
				g.tri(v+width,v-width,w-UP*.26,tint.lightened(.057*k),Vector2(0,-1.-.25*k))
				g.tri(v+d*.16,v-d*.11,w-UP*.26,tint.lightened(.053*k),Vector2(0,-1.-.25*k))
	var body := g.indices.size()
	for j in cells:
		var underside := tint.darkened(_roll(.21,.39))
		var sun := tint.lightened(_roll(.02,.11))
		g.tri(base,waist[j],waist[j-1],underside,Vector2(0,-.25))
		g.face(waist[j-1],waist[j],ridge[j],ridge[j-1],tint.darkened(_roll(.01,.36)),Vector2(0,-.54))
		g.tri(top,ridge[j-1],ridge[j],sun,Vector2(0,-.83))

	g.retain(body)
	# Smooth only the broad crowns so individual twigs and hanging
	# inflorescences still catch the sun as they move.
	for j in range(first,g.pos.size()):
		if g.attr[j].y<-.9: continue
		var ray := (g.pos[j]-foot) / Vector3(span,height,span)
		g.nrm[j] = g.nrm[j].lerp(ray.normalized(),.82).normalized()

func _tree(variant:int) -> ArrayMesh:
	var g := Carver.new()
	var bark := _region[3]
	var reach := _radial()
	var lean := reach*_roll(.14,.38)
	var knee := UP*1.28 + lean
	var elbow := UP*2.56 - lean*1.14
	var crown := UP*3.86 + _radial()*.43
	var tail := UP*5.31 + reach*1.02
	_twig(g,-UP*.37,knee,.84,.50,bark,9)
	_twig(g,knee,elbow,.53,.44,bark,8)
	_twig(g,elbow,crown,.44,.32,bark,8)
	_twig(g,crown,tail,.35,.13,bark,7)
	for i in 10:
		var dir := Vector3.RIGHT.rotated(UP,2.3999*i)
		var root := dir*_roll(.74,1.09) + UP*_roll(.02,.25)
		var end := dir*_roll(1.36,2.2) - UP*_roll(.21,.51) + reach*.33
		_twig(g,knee-dir*.11,root,.31,.24,bark)
		_twig(g,root,end,.27,.044,bark,5)
		_twig(g,root,.79*end+dir.rotated(UP,.71)*.55,.16,.038,bark,4)
		if i%2:
			_twig(g,root+UP*.11,knee+dir*.46,.115,.086,bark.lightened(.11),5)
			_twig(g,knee+dir*.46,elbow+dir*.35,.084,.021,bark.lightened(.08),5)
	var branch_count := 8 if variant==0 else 11
	for i in branch_count:
		var t := float(i)/branch_count
		var radial := Vector3.RIGHT.rotated(UP,2.3999*i)
		var along := radial.rotated(UP,PI*.5)
		var start := elbow.lerp(tail,t) if t<.5 else crown.lerp(tail,2.*t-1.)
		var fork := start + radial*_roll(.87,1.32) + UP*_roll(.31,1.04)
		var tip := fork + radial*_roll(.26,1.52) + along*_roll(-.51,.51) + UP*_roll(.26,1.36)
		var pigment := _region[4].lerp(_region[5],_roll(.0,.36)+t*.18)
		_twig(g,start,fork,.24,.15,bark)
		_twig(g,fork,tip,.16,.081,bark)
		var spur := fork+along*_roll(.70,1.29)+UP*_roll(.39,1.21)
		_twig(g,fork,spur,.13,.061,bark,5)
		for j in 3:
			var bud := tip if j%2 else spur
			var knot := bud+UP*_roll(.18,.43)+_radial()*.53
			var twine := knot+UP*_roll(.31,.85)+_radial()*.36
			_twig(g,bud,knot,.088,.063,bark,5)
			_twig(g,knot,twine,.068,.01,bark,4)
			_twig(g,knot,twine+along*.64-UP*.24,.046,.005,bark,4)
		if _chapter==2 and (i+variant)%5: continue
		var s := .45 if _chapter==2 else _roll(.78,1.11)
		_bough(g,tip+UP*.31,_roll(.92,1.56)*s,_roll(.71,1.24)*s,pigment)
		if variant==1 or i%2==0:
			_bough(g,spur+UP*.41,s*.88,s*.67,pigment.lightened(.05))
	return g.bake()

# A single pier remains of each vault. Keep the base inside its navigation
# disc, and leave headroom beneath the projecting pieces of the arch.
func _vault() -> ArrayMesh:
	var g := Carver.new()
	var stone := _colors[1]
	var shadow := _colors[0].darkened(.28)
	g.box(ORIGIN,Vector3(1.52,.52,1.52),shadow)
	g.box(UP*.32,Vector3(1.46,.14,1.46),stone)
	g.lathe(ORIGIN,.39,.32,.87,.53,stone,8)
	g.lathe(ORIGIN,.71,2.38,.56,.48,shadow,8)
	for i in 8:
		var d := Vector3.RIGHT.rotated(UP,i*PI*.25)
		g.lathe(d*.47,.62,2.33,.136,.088,stone,6)
		g.lathe(d*.47,2.92,.17,.10,.18,stone,6)
		g.lathe(d*.47,.75,.11,.14,.13,BRASS,6,METAL)
		if i%2==0:
			g.lathe(d*.61,.48,.58,.18,.16,shadow,6)
			g.lathe(d*.61,1.06,.46,.17,.0,stone,6)
	g.lathe(ORIGIN,3.04,.25,.64,.87,stone)
	g.lathe(ORIGIN,3.29,.07,.87,.86,BRASS,8,METAL)
	g.box(UP*3.47,Vector3(1.39,.22,1.46),shadow)
	var span := Vector3.BACK*.41
	for side:float in [-1.,1.]:
		var pivot := Vector3(3.36*side,3.57,0)
		var count := 7 if side>0. else 2
		for i in count:
			var a := Vector3(-side*cos(.147*i),sin(.147*i),0.)
			var b := Vector3(-side*cos(.147*(i+.987)),sin(.147*(i+.987)),0.)
			var lo := pivot + a*2.71
			var hi := pivot + b*2.71
			var edge := pivot + a*3.46
			var end := pivot + b*3.46
			var color := stone.darkened(.03 if i%2 else .16)
			g.face(lo+span,hi+span,end+span,edge+span,color)
			g.face(lo-span,edge-span,end-span,hi-span,color)
			g.face(edge+span,end+span,end-span,edge-span,stone)
			g.face(lo-span,hi-span,hi+span,lo+span,shadow)
			g.face(hi+span,hi-span,end-span,end+span,shadow)
			for sign_z:float in [-1.,1.]:
				var d := span*sign_z
				g.rod(lo+d,hi+d,.084,shadow,Vector2.ZERO,6)
				g.rod(edge+d,end+d,.062,BRASS,METAL)
				if i%2:
					g.rod(lo.lerp(edge,.48)+d,hi.lerp(end,.48)+d,.026,INLAY,METAL)
	# A weathered pennant trails off the last intact voussoir.
	var hook := Vector3(1.81,5.93,.12)
	g.rod(hook-Vector3.RIGHT*.42,hook+Vector3.RIGHT*.44,.045,BRASS,METAL)
	for i in 3:
		var point := hook+Vector3.RIGHT*(i-1)*.23
		for j in 8-i:
			var wind := Vector2(.1,-.02-.08*j)
			var tip := point + Vector3(.077+.067*sin(j*1.4),-.23,.041*cos(j*.86))
			var width := Vector3.RIGHT*.113
			var cloth := Color("8e3825") if i!=1 else Color("cf9039")
			g.face(point-width,point+width,tip+width,tip-width,cloth,wind)
			point = tip
	return g.bake()

func _card(pigment:Color, angle:float) -> ArrayMesh:
	var g := Carver.new()
	var x := Vector3.RIGHT*.5
	var y := UP.rotated(Vector3.RIGHT,angle)*.5
	g.face(-x+y, x+y, x-y, -x-y, Color.WHITE)
	g.attr = PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	g.col.fill(pigment)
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
