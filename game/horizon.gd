extends Node3D
## Vesper's unwalkable skyline. Its vaults, mountains and hanging structures
## live in world space, so the horizon changes as the player climbs inland.
## The world controller owns lighting, local cliffs and the water surface.

const AIR := preload("res://shaders/horizon/distance.gdshader")
const SKY := preload("res://shaders/horizon/eclipse.gdshader")
const FLOCK := preload("res://shaders/horizon/flock.gdshader")
const GRAIN := preload("res://art/world/basalt.png")
const SKY_BRUSH := [
	# zenith, warm light, tide, sun position, fraction alight, apparent radius
	["152039","ffe0ac","4de9e8", Vector2(-.252,.159), .0,.069],
	["101e2c","ffc189","5cffac", Vector2(-.21,.167), .66,.071],
	["2d1527","ff932d","ff5c11", Vector2(-.289,.167), .81,.102],
	["080e2a","a6e4ff","9edbff", Vector2(-.183,.160), .75,.067],
	["2d193f","ffd2dc","cc90ff", Vector2(.254,.175), .0,.081],
	["221727","ffb96c","ffce7a", Vector2(-.235,.17), .0,.084]
]
const ROCK := Color("36435b")
const BLUE := Color("455670")
const GOLD := Color("df9951")
const INK := Color("192335")
const STONE := Color("786f71")
const LIGHT := Color("ffb454")
const TRIM := Color("ad9273")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const SEA := -5.5

# One vertex format for mountains, city, foliage and animated falls. UV.x
# normally carries emitted light. Cascades use it for the transverse axis.
class Mason:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var attrs := PackedVector2Array()
	var indices := PackedInt32Array()

	func tri(a:Vector3,b:Vector3,c:Vector3,tint:Color,glow := 0.) -> void:
		var i := points.size()
		points.append(a)
		points.append(b)
		points.append(c)
		var normal := (a-b).cross(c-b).normalized()
		var pigment := tint.srgb_to_linear()
		for j in 3:
			normals.append(normal)
			colors.append(pigment)
			attrs.append(Vector2(glow,0))
			indices.append(i+j)

	func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,glow := 0.) -> void:
		var i := points.size()
		points.append(a)
		points.append(b)
		points.append(c)
		points.append(d)
		var normal := (a-b).cross(c-b).normalized()
		var pigment := tint.srgb_to_linear()
		for j in 4:
			normals.append(normal)
			colors.append(pigment)
			attrs.append(Vector2(glow,0))
			indices.append(i+j)
		indices.append(i)
		indices.append(i+2)

	func box(p:Vector3,w:float,h:float,d:float,paint:Color,angle := .0) -> void:
		var x := Vector3.RIGHT.rotated(Vector3.UP,angle)*w*.5
		var z := Vector3.BACK.rotated(Vector3.UP,angle)*d*.5
		var y := Vector3.UP*h
		var a := p-x-z
		var b := p+x-z
		var c := p+x+z
		var e := p-x+z
		quad(a,b,b+y,a+y,paint)
		quad(b,c,c+y,b+y,paint)
		quad(c,e,e+y,c+y,paint)
		quad(e,a,a+y,e+y,paint)
		quad(a+y,b+y,c+y,e+y,paint)

	func column(p:Vector3,y:float,h:float,r:float,r2:float,paint:Color,n := 8,light := .0) -> void:
		var foot := p+Vector3.UP*y
		var crown := foot+Vector3.UP*h
		var a := Vector3.RIGHT.rotated(Vector3.UP,PI/n)
		for i in n:
			var b := a.rotated(Vector3.UP,TAU/n)
			if is_zero_approx(r2):
				tri(foot+r*a,foot+r*b,crown,paint,light)
			else:
				quad(foot+r*a,foot+r*b,crown+r2*b,crown+r2*a,paint,light)
				tri(crown+r2*b,crown+r2*a,crown,paint,light)
			a=b

	func beam(a:Vector3,b:Vector3,r:float,tint:Color,end_radius:float=-1.,n := 4,glow := .0) -> void:
		var axis := a.direction_to(b)
		if is_zero_approx(axis.length_squared()): return
		var start := axis.cross(Vector3.UP if absf(axis.y)<.9 else Vector3.BACK).normalized()
		var tip := r if end_radius<0 else end_radius
		var u := start
		for i in n:
			var v := u.rotated(axis,TAU/n)
			quad(a+u*r,a+v*r,b+v*tip,b+u*tip,tint,glow)
			u=v

	func wheel(o:Vector3,r:float,w:float,paint:Color,glow := .0,steps := 32) -> void:
		var a := Vector3.RIGHT
		for i in steps:
			var b := a.rotated(Vector3.BACK,TAU/steps)
			quad(o+a*r,o+b*r,o+b*(r-w),o+a*(r-w),paint,glow)
			a=b

	func arch(o:Vector3,r:float,h:float,weight:float,paint:Color) -> void:
		# Pointed lancet with tangent stone voussoirs.
		for side:float in [-1,1]:
			var a := o+Vector3(side*r,0,0)
			for i in range(1,7):
				var t := float(i)/6.
				var b := o+Vector3(side*r*(1.-t*t),h*(1.35*t-.35*t*t),0)
				beam(a,b,weight,paint)
				a=b

	func waterfall(o:Vector3,width:float,height:float,yaw := .0) -> void:
		var x := Vector3.RIGHT.rotated(Vector3.UP,yaw)
		var z := Vector3.BACK.rotated(Vector3.UP,yaw)
		for i in 5:
			var t0 := float(i)/5.
			var t1 := float(i+1)/5.
			var a := o+z*sqrt(t0)*width*.62-Vector3.UP*height*t0
			var b := o+z*sqrt(t1)*width*.62-Vector3.UP*height*t1
			var i0 := points.size()
			quad(a-x*width*.5,a+x*width*.5,b+x*width*.51,b-x*width*.51,Color.WHITE)
			for j in 4: attrs[i0+j]=Vector2(width if j in [1,2] else .0,1.)

	func bake() -> ArrayMesh:
		var result := ArrayMesh.new()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX]=points
		arr[Mesh.ARRAY_NORMAL]=normals
		arr[Mesh.ARRAY_COLOR]=colors
		arr[Mesh.ARRAY_TEX_UV]=attrs
		arr[Mesh.ARRAY_INDEX]=indices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		return result

var _rn := RandomNumberGenerator.new()
var _mat: ShaderMaterial
var _district: int
var _light: Color
var _air: Color
var _tide: Color
var _collection := {}
var _assets := {}

func build(chapter:int,map,environment:Environment) -> void:
	_district=chapter
	_rn.seed=chapter*7851+1741
	_air=environment.fog_light_color
	_sky(environment)
	_rim(map.bounds)
	_make_assets()
	_capital(map)
	_islets(map)
	_parapets(map)
	_birds(map)
	_commit()

func _sky(environment:Environment) -> void:
	var palette: Array=SKY_BRUSH[_district]
	_light=Color(palette[1])
	_tide=Color(palette[2])
	var sun := Vector3(palette[3].x,palette[3].y,-1.).normalized()
	_mat=ShaderMaterial.new()
	_mat.shader=AIR
	var painted := ShaderMaterial.new()
	painted.shader=SKY
	for material:ShaderMaterial in [_mat,painted]:
		material.set_shader_parameter("grain",GRAIN)
		material.set_shader_parameter("light_dir",sun)
		material.set_shader_parameter("air",_air)
		material.set_shader_parameter("fire",_light)
	_mat.set_shader_parameter("current",_tide)
	painted.set_shader_parameter("zenith",Color(palette[0]))
	painted.set_shader_parameter("phase",palette[4])
	painted.set_shader_parameter("season",_district)
	painted.set_shader_parameter("radius",palette[5])
	var sky := Sky.new()
	sky.sky_material=painted
	sky.radiance_size=Sky.RADIANCE_SIZE_64
	environment.sky=sky
	environment.background_mode=Environment.BG_SKY
	environment.fog_sky_affect=.0

func _sculpt(g:Mason,at := Vector3.ZERO) -> void:
	var ob := MeshInstance3D.new()
	ob.mesh=g.bake()
	ob.position=at
	ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ob.material_override=_mat
	add_child(ob)

func _stamp(kind:String,p:Vector3,scale_by := Vector3.ONE,yaw := .0,lean := .0) -> void:
	# Coarse sectors let the normal overhead camera skip the northern skyline.
	var key := Vector2i(floori(p.x/120.),floori(p.z/120.))
	if not _collection.has(key): _collection[key]={}
	if not _collection[key].has(kind): _collection[key][kind]=[]
	var frame := Basis(UP,yaw)*Basis(Z,lean)
	_collection[key][kind].append(Transform3D(frame.scaled_local(scale_by),p))

func _commit() -> void:
	for groups:Dictionary in _collection.values():
		for key:String in groups:
			var stack:Array=groups[key]
			var m := MultiMesh.new()
			m.transform_format=MultiMesh.TRANSFORM_3D
			m.mesh=_assets[key]
			m.instance_count=stack.size()
			for i in stack.size(): m.set_instance_transform(i,stack[i])
			var ob := MultiMeshInstance3D.new()
			ob.multimesh=m
			ob.material_override=_mat
			ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(ob)
	_collection.clear()
	_assets.clear()

func _rim(bounds:Rect2) -> void:
	var midpoint := bounds.get_center()
	var center := Vector3(midpoint.x,0,midpoint.y)
	var noise := FastNoiseLite.new()
	noise.seed=_rn.randi()
	noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_octaves=5
	noise.frequency=.017
	# Separate ranges make the horizon unfold on the approach. The central
	# pass keeps a window of sky behind the landmark at every elevation.
	for k in 2:
		var radius := bounds.size.y*.5+176.+k*106.
		var mountain := Mason.new()
		var prev: Array[Vector3]=[]
		for i in 876:
			var a := -2.27+i*.0052
			var dir := Vector3.FORWARD.rotated(UP,a)
			var b := center+dir*radius
			var y := absf(noise.get_noise_2d(b.x,b.z)*.9)+absf(noise.get_noise_2d(154.+b.z,b.x*.32))
			var horizon := .14+.86*smoothstep(.13,.97,absf(a))
			var h := (radius*(.125+.084*k)*(.31+.92*y)+6.) * horizon
			h += noise.get_noise_2d(b.x*5.,b.z*5.)*6.+_rn.randf_range(-1.5,1.5)
			var spine := b+dir*noise.get_noise_2d(b.x*.73,b.z*.73)*16.+UP*h
			var row: Array[Vector3]=[spine]
			for j in range(1,5):
				var t := j*.25
				var rough := noise.get_noise_2d(b.x+j*40.,b.z+float(k)*611.+t*12)
				var p := spine- UP*(h+15.-rough*15.)*t - dir*(h*t*(.56+rough*.33))
				if j==4: p.y=-14.
				row.append(p)
			if prev:
				for j in 4:
					var pigment := ROCK.lerp(Color("c6d4eb"),.53 if j==0 and h>radius*.23 else .0)
					mountain.tri(prev[j],row[j],prev[j+1],pigment)
					mountain.tri(prev[j+1],row[j+1],row[j],pigment.darkened(.26))
			prev=row
		_sculpt(mountain)

func _make_assets() -> void:
	_assets["isle"]=_island()
	_assets["keep"]=_spire(false)
	_assets["needle"]=_spire(true)
	_assets["span"]=_span()
	_assets["pillar"]=_pillar()
	_assets["butte"]=_butte()
	_assets["wreck"]=_wreck()

func _island() -> ArrayMesh:
	var g := Mason.new()
	var rng := RandomNumberGenerator.new()
	rng.seed=40212
	for i in 13:
		var v := X.rotated(UP,i*TAU/13.)
		var radius := rng.randf_range(.18,.33)
		var p := v*.69-UP*.22
		var y := rng.randf_range(.54,1.2)
		var paint := ROCK.lerp(BLUE,rng.randf())
		g.column(p,.0,y,radius*1.34,radius,paint,5)
		g.column(p,y-.12,.27,radius,.025,paint.lightened(.08),5)
	g.column(Vector3.ZERO,-.22,1.25,1.,.68,ROCK,10)
	return g.bake()

func _butte() -> ArrayMesh:
	var g := Mason.new()
	for i in 7:
		var angle := i*2.41
		var p := X.rotated(UP,angle)*(.52 if i>0 else .0)-UP*.3
		var h := 1.41-i*.09
		var r := .67 if i==0 else .3
		g.beam(p,p+Vector3(.22,h,0),r,ROCK.lerp(STONE,i/13.),r*.65,6)
		g.column(p+X*.22,h-.04,.14,r*.71,.04,ROCK,6)
	return g.bake()

func _pillar() -> ArrayMesh:
	var g := Mason.new()
	g.column(Vector3.ZERO,-1.,4.5,2.45,1.85,ROCK,8)
	g.column(Vector3.ZERO,3.45,.28,1.97,1.45,TRIM)
	g.column(Vector3.ZERO,3.72,4.4,1.43,1.34,BLUE)
	g.column(Vector3.ZERO,8.,.6,1.3,1.84,GOLD)
	g.column(Vector3.ZERO,8.58,.68,1.85,1.85,STONE)
	g.column(Vector3.ZERO,5.6,.28,1.51,1.51,TRIM)
	g.column(Vector3.ZERO,7.24,.18,1.56,1.56,GOLD)
	for i in 6:
		var ray := X.rotated(UP,TAU*i/6.)
		g.column(ray*1.43,3.7,4.71,.27,.16,TRIM,4)
		if i%2==0:
			var chain := ray*1.73+UP*8.7
			g.beam(chain,chain-UP*1.78,.062,INK)
			g.column(chain,-2.41,.69,.19,.24,LIGHT,5,1.6)
	for i in 5:
		var v := X.rotated(UP,TAU*i/5.)
		g.column(v*1.15,8.85,_rn.randf_range(1.44,2.95),.65,.21,ROCK,5)
	return g.bake()

func _spire(slender:bool) -> ArrayMesh:
	# Bases start underwater. Windows and buttresses are baked into each
	# tower, so across the skyline the whole city needs only a few batches.
	var g := Mason.new()
	var p := Vector3.ZERO
	var r := 2.65 if slender else 3.6
	g.column(p,-4.,10.,r*1.2,r,ROCK)
	g.column(p,5.9,12.,r,r*.95,BLUE)
	g.column(p,17.9,1.1,r*.95,r*1.16,TRIM)
	g.column(p,19.,1.,r*1.16,r*1.16,INK)
	g.column(p,20.,.5,r*1.16,r*.9,STONE)
	g.column(p,20.5,3.5,r*.9,r*.9,ROCK)
	g.column(p,24.,.51,r*.98,r*.98,GOLD)
	g.column(p,24.51,11. if slender else 5.6,r,.2,INK)
	g.column(p,8.81,.31,r*1.07,r*1.07,STONE)
	g.column(p,15.63,.31,r*1.07,r*1.07,STONE)
	g.column(p,16.22,.23,r*.99,r*.99,GOLD)
	for j in 8:
		var spoke := X.rotated(UP,(j+.5)*PI*.25)
		var a := p+spoke*r+UP*24.51
		g.beam(a,UP*(35.4 if slender else 29.95),.15,TRIM,.037,3)
	if not slender:
		for j in 12:
			var ray := Z.rotated(UP,j*TAU/12.)
			g.column(p+ray*r*1.09,19.7,1.58,.26,.17,STONE,4)
	g.column(p,35.3 if slender else 29.95,3.,.2,0.,GOLD,5)
	for i in 6:
		var ray := Z.rotated(UP,TAU*i/6.)
		var u := ray*r
		var lateral := X.rotated(UP,TAU*i/6.)*.31
		for level:float in [10.,21.]:
			var point := u*(1. if level<16. else .921)+UP*level
			var apex := point+UP*(4.71 if level<16 else 2.1)
			g.quad(point-lateral,point+lateral,apex+lateral,apex-lateral,LIGHT if i%2==0 else _tide,.86)
			g.tri(apex-lateral,apex+lateral,apex+UP*.6,LIGHT if i%2==0 else _tide,.9)
		if not slender:
			var buttress := u.rotated(UP,PI/6.)
			g.column(buttress,4.,17.,.73,.31,STONE,4)
			g.column(buttress,21.,4.5,.56,0.,INK,4)
	return g.bake()

func _wreck() -> ArrayMesh:
	# A once-gilded funerary skiff. The stern still carries a lantern and
	# narrow ribbons of sail, but the foremast snapped at the waterline.
	var g := Mason.new()
	var plank := Color("6d4131")
	var cloth := Color("627d82") if _district!=5 else Color("885554")
	for side:float in [-1.,1.]:
		for i in 9:
			var u := i/9.
			var v := (i+1)/9.
			var a := Vector3((u-.5)*13.,1.9+pow(absf(u-.5),3.)*12.,side*sin(PI*u)*1.78)
			var b := Vector3((v-.5)*13.,1.9+pow(absf(v-.5),3.)*12.,side*sin(PI*v)*1.78)
			var low := Vector3(.78,.0,.47)
			g.quad(a*low-UP*2.,b*low-UP*2.,b,a,plank)
			g.quad(a,b,Vector3(b.x,b.y-.33,.0),Vector3(a.x,a.y-.33,.0),INK)
			g.beam(a,b,.12,GOLD)
			g.beam(a,a*low-UP*1.4,.113,INK)
	var mast := Vector3(-1.52,11.7,0)
	g.beam(UP*1.2,mast,.22,plank,.12)
	g.beam(X*6.48+UP*3.4,X*8.+UP*4.5,.24,GOLD,.06)
	g.beam(X*7.65+UP*4.4,mast,.042,INK)
	g.beam(X*-6.46+UP*3.4,mast,.054,INK)
	g.beam(mast-X*3.-UP*1.19,mast+X*3.4-UP*1.76,.105,plank)
	for i in 12:
		var a := mast+X*(i*.5-2.8)-UP*(1.21+i*.047)
		var b := a+Vector3(.46,-.047,.0)
		var fold := Vector3(.56,-1.93-.62*sin(i*2.6),1.18)
		var low := Vector3(1.12,-4.3-.92*sin(i*.61)-.9*cos(i*1.77),.71)
		var shade := TRIM if i==3 else cloth
		g.quad(a,b,b+fold,a+fold,shade)
		g.tri(a+fold,b+fold,b+low,shade)
		if i%3!=2: g.tri(a+fold,b+low,a+low,shade)
	g.column(X*-5.,2.,3.35,.12,.08,INK,5)
	g.column(X*-5.,5.34,.81,.29,.21,LIGHT,5,1.74)
	g.column(X*-5.,6.15,.66,.47,.01,GOLD,5)
	return g.bake()

func _locks(g:Mason) -> void:
	# Carved spillways are nested inside the battered foot of each landmark.
	for i in 8:
		var angle := i*TAU/8.
		var ray := Z.rotated(UP,angle)
		var tangent := X.rotated(UP,angle)
		for side:float in [-1.,1.]:
			var root := ray*43.+tangent*side*5.46
			g.box(root-UP*7.,2.52,24.52,6.21,STONE,angle)
			g.box(root+UP*16.4,2.94,1.15,6.66,GOLD,angle)
			g.column(root,17.51,3.71,.97,.03,INK,5)
			var rib := root+ray*3.43
			g.beam(rib+UP*3.,rib+UP*14.3,.33,TRIM)
			g.beam(rib+UP*12.3,rib+UP*15.7,.44,_tide,.1,4,1.2)
		for k in 4:
			var p := ray*(45.86+.4*sin(k*2.4))+tangent*(k-1.5)*2.36
			g.waterfall(p+UP*(16.33+.11*cos(k)),1.01,24.22,angle)

func _needlework(g:Mason,p:Vector3,r:float,height:float) -> void:
	# Gilded pinions redirect the eye along the vertical balcony line.
	g.column(p,-1.,1.4,r*1.4,r*1.4,STONE,6)
	g.column(p,.4,height*.54,r,r*.78,INK,6)
	g.column(p,height*.54,height*.03,r,r,GOLD,6,.1)
	g.column(p,height*.57,height*.43,r*.91,0.,TRIM,6)
	g.beam(p+UP*.8+Z*r,p+UP*(height*.49)+Z*r*.79,r*.21,LIGHT,r*.12,4,.98)

func _span() -> ArrayMesh:
	# Local X endpoints at ±9. Aqueduct runs along its top, spills below.
	var g := Mason.new()
	for side:float in [-1.,1.]:
		var end := X*side*9.
		g.box(end,3.3,13.,3.4,ROCK)
		g.box(end+UP*9.6,3.9,1.,4.,STONE)
		g.box(end+UP*12.,2.22,10.,2.75,BLUE)
		g.column(end,22.,4.,1.28,.18,INK,6)
		for i in 6:
			var u := float(i)/6.
			var v := float(i+1)/6.
			var a := Vector3((1.-u*u)*7.95*side,11.+u*(12.-u*3.5),.0)
			var b := Vector3((1.-v*v)*7.95*side,11.+v*(12.-v*3.5),.0)
			for z:float in [-1.,1.]:
				var off := Z*z*.94
				g.quad(a+off,b+off,Vector3(b.x,21.,off.z),Vector3(a.x,21.,off.z),BLUE)
				g.beam(a+off,b+off,.39,TRIM)
			g.quad(a-Z*.94,b-Z*.94,b+Z*.94,a+Z*.94,ROCK)
	g.box(UP*21.,18.,.93,2.67,STONE)
	g.box(UP*21.93,18.,.26,2.88,TRIM)
	for i in 8: g.box(X*(i*2.25-7.87)+UP*22.19,1.1,.7,2.2,ROCK)
	return g.bake()

func _capital(map) -> void:
	var district:Rect2=map.bounds
	var base := Vector3(map.exit_pos.x,0.,district.position.y-74.)
	# The northern pier and the converging aqueducts anchor every journey.
	var g := Mason.new()
	var deck := Vector3.ZERO
	for side:float in [-1.,1.]:
		for i in 7:
			var p := Vector3(side*(48.+32.*i),-7.,17.-i*.53)
			var height := _rn.randf_range(.67,1.21)
			_stamp("span",p+base,Vector3(32./18.,height,1.65))
			if i%2==0:
				var lip := p+UP*(height*22.)+Z*2.2
				g.waterfall(lip,7.,lip.y-SEA+1.)
				_stamp("keep",base+p+Z*-6.+X*12.,Vector3.ONE*_rn.randf_range(.84,1.48))
		for i in 36:
			var p := Vector3(side*_rn.randf_range(23.,234.),-6.,_rn.randf_range(-39.,10.))
			var s := _rn.randf_range(.31,1.1)
			_stamp("keep" if i%4 else "needle",p+base,Vector3(s,s*_rn.randf_range(.77,1.22),s),i*2.4)
			if i%7==0: _stamp("butte",base+p-Z*8.,Vector3(27.,_rn.randf_range(18.,42.),24.),i*2.4)
	g.column(deck,-8.,18.,55.,44.,ROCK,16)
	g.column(deck,10.,2.4,44.,46.,TRIM,16)
	g.column(deck,12.,4.,46.,46.,BLUE,16)
	g.column(deck,16.,.51,47.,47.,GOLD,16)
	for i in 16:
		var ray := Z.rotated(UP,(i+.5)*TAU/16.)
		g.column(ray*44.,-7.,24.,3.2,2.3,STONE,6)
		g.column(ray*44.,16.,3.5,2.2,.1,INK,6)
		if i%2==0:
			var yaw := i*TAU/16.
			g.waterfall(Z.rotated(UP,yaw)*46.+UP*16.42,7.66,24.,yaw)
	_locks(g)
	match _district:
		0: _cathedral(g,false)
		1: _tree(g)
		2: _saint(g)
		3: _organ(g)
		4: _cathedral(g,true)
		5: _bell(g)
	_sculpt(g,base)

func _cathedral(g:Mason,glass:bool) -> void:
	var tint := Color("cb85f8") if glass else _tide
	g.box(UP*16.,45.,26.,37.,BLUE)
	g.box(UP*41.,48.,2.,38.,STONE)
	g.box(UP*43.,31.,8.,36.,BLUE)
	g.tri(Vector3(-15.5,51,18),Vector3(15.5,51,18),Vector3(0,67,18),STONE)
	g.column(Vector3(0,0,-5),51.,17.,14.,9.,ROCK,12)
	g.column(Vector3(0,0,-5),68.,27.,11.,.2,INK,12)
	for side:float in [-1.,1.]:
		var p := Vector3(21.*side,0,17.)
		g.box(p+UP*16.,11.,44.,11.,ROCK)
		for k in 3:
			g.box(p+UP*(28.+k*15),12.2,1.41,12.2,TRIM)
			for j:float in [-1.,1.]:
				var foot := p+X*(2.42*j)+UP*(20.+k*13)+Z*5.6
				g.quad(foot-X*.82,foot+X*.82,foot+X*.82+UP*7.3,foot-X*.82+UP*7.3,tint,1.16)
		for s:float in [-1.,1.]:
			var spire := p+X*5*s+Z*5.
			g.column(spire,16.,46.,1.54,.86,STONE)
			g.column(spire,62.,11.,1.48,.02,INK)
			_needlework(g,spire+Z*1.74+UP*32.,1.0,15.)
			g.beam(spire+UP*16.+Z*1.45,spire+UP*62.+Z*1.45,.26,GOLD,.18,4,.31)
		g.column(p,60.,26.,6.61,.08,INK,6)
		g.column(p,85.,6.,.55,.09,GOLD,6,.28)
		for i in 4:
			var foot := Vector3(side*(37.-i*.96),14,-15.+10.*i)
			g.column(foot,0.,17.,3.3,2.,STONE)
			g.column(foot,17.,12.,3.,.1,INK)
			g.beam(foot+UP*15.,Vector3(17*side,44.,foot.z),1.65,TRIM)
			g.beam(foot+UP*9.,Vector3(17*side,38.,foot.z),1.4,BLUE)
		if glass:
			for i in 12:
				var ray := Vector3(side*(13.+i*2.),_rn.randf_range(31.,69.),0)
				var root := Vector3(25.*side,16.,_rn.randf_range(-22.,18.))
				g.beam(root,root+ray,2.64,tint.lerp(INK,_rn.randf()),.08,5,.36)
	var face := Vector3(0,36.,19.6)
	_rose(g,face,8.7,tint)
	g.arch(Vector3(0,24.,20.),13.,32.,1.1,TRIM)
	g.arch(Vector3(0,24.,20.),11.84,30.,.42,tint)
	for i in 15:
		var p := Vector3(-14.+2.*i,43.3,19.1)
		var y := 10.-absf(i-7.)*1.06
		g.beam(p,p+UP*y,.18,TRIM,.23)
		g.column(p,y,.66,.31,.04,LIGHT,4,.75)
	for s:float in [-1.,1.]:
		_needlework(g,Vector3(13.82*s,18.,21.),1.4,26.)
		for k in 4: _needlework(g,Vector3(s*(4.+3.*k),52.+(3-k)*3.1,14.),1.4,17.-k*2.)
	for s:float in [-1.,1.]:
		g.box(Vector3(s*10.,16.,20.),4.,8.,3.,ROCK)
		for i in 7:
			var v := Vector3(s*(1.8*i+1.),17.,20.)
			g.beam(v,v+UP*6.,.32,LIGHT,.32,4,1.25)
		if not glass:
			g.column(Vector3(s*10.,0,9.),52.,23.,3.,.05,INK)

func _rose(g:Mason,p:Vector3,r:float,c:Color) -> void:
	g.wheel(p,r*1.16,r*.18,TRIM)
	g.wheel(p,r*.94,r*.04,c,1.65)
	g.wheel(p,r*.78,r*.05,GOLD,.63)
	g.wheel(p,r*.33,r*.31,c,2.1)
	for i in 12:
		var v := X.rotated(Z,i*TAU/12.)
		g.wheel(p+v*r*.58,r*.145,r*.062,c,1.65,8)
		g.beam(p+v*r*.28,p+v*r*.88,r*.019,GOLD,r*.014,4,.3)

func _tree(g:Mason) -> void:
	var bark := Color("6f3344")
	for i in 15:
		var side := Z.rotated(UP,i*2.4)
		var root := side*_rn.randf_range(25.,40.) + UP*16.
		var foot := side*8.+UP*21.
		g.beam(root,foot,.71,bark,6.,7)
		var a := foot
		for j in range(1,7):
			var b := side.rotated(UP,j*.29)*(7.+sin(j*1.25)*2.)+UP*(21.+6.*j)+X*(sin(j*.84)*4.)
			g.beam(a,b,5.-.34*j,bark.lerp(INK,_rn.randf()*.61),4.61-.33*j,6)
			if j>2: g.beam(a+side*3.5,b+side*3.5,.33,LIGHT,.25,4,1.4)
			a=b
	for i in 39:
		var ray := Z.rotated(UP,i*2.4)
		var wide := _rn.randf_range(.29,1.)
		var trunk := UP*_rn.randf_range(31.,56.)+ray*7.
		var elbow := ray*(34.*wide)+UP*(trunk.y+_rn.randf_range(5.,18.))
		var split := elbow.lerp(ray*(69.*wide)+UP*90.,.6)
		g.beam(trunk,elbow,4.9,bark,2.7,7)
		g.beam(elbow,split,2.95,bark,1.9,6)
		for j in 4:
			var tip := split + ray.rotated(UP,(j-1.5)*.56)*_rn.randf_range(9.,24.)+UP*(41.-31.*wide+_rn.randf_range(-3.,6.))
			g.beam(split,tip,1.55,bark,.12,5)
			var color := Color("f07538").lerp(Color("ffde60"),_rn.randf())
			if (i+j)%4==1: color=Color("ab374f")
			var extent := _rn.randf_range(6.,14.)
			g.column(tip,-extent*.37,extent*.33,extent*.72,extent,color.darkened(.3),7,.23)
			g.column(tip,-extent*.04,extent*.32,extent,extent*.52,color,7,_rn.randf_range(.23,.68))
			if j%2==0:
				g.beam(tip,tip-UP*_rn.randf_range(6.,28.),.18,LIGHT,.06,3,1.15)

func _saint(g:Mason) -> void:
	# A broken bronze effigy whose rib cage has become the last furnace.
	var patina := Color("5d4a47")
	var coal := Color("ff4714")
	var heart := UP*50.
	g.column(UP*16.,.0,29.,21.,16.,INK,10)
	g.column(UP*44.,.0,17.,16.,19.,patina,10)
	g.column(UP*61.,.0,5.,21.,9.,patina,8)
	g.column(UP*65.,.0,9.,7.,8.,ROCK)
	g.column(UP*68.,.0,8.,6.,11.,patina,8)
	g.column(UP*76.,.0,12.,11.,9.,patina,8)
	g.column(UP*88.,.0,5.,10.,3.,ROCK,8)
	g.wheel(Vector3(0,76,-13),30.,2.04,coal,.55)
	g.wheel(Vector3(0,76,-13),27.,.71,LIGHT,.83)
	for i in 16:
		var dir := X.rotated(Z,TAU*i/16.)
		g.beam(Vector3(0,76,-13)+dir*28.,Vector3(0,76,-13)+dir*39.,1.64,GOLD,.05)
	for side:float in [-1.,1.]:
		var shaft := X*33*side
		g.column(shaft,12.,47.,5.,4.,ROCK,6)
		g.column(shaft,58.,.63,4.31,4.31,coal,8,1.4)
		var shoulder := X*side*23.+UP*57.
		var elbow := X*side*36.+UP*32.+Z*6.
		g.beam(heart+UP*6.,shoulder,16.,patina,13.,8)
		g.beam(shoulder,elbow,10.,patina,8.,8)
		g.beam(elbow,X*27.*side+UP*17.+Z*23.,8.9,ROCK,6.,7)
		g.beam(Vector3(side*1.32,79.,10.4),Vector3(side*7.4,81.,8.9),1.05,coal,.36,4,3.7)
		g.beam(Vector3(side*8.,87,1.),Vector3(side*16.,104,1.),3.22,patina,.06)
		for i in 6:
			var y := 24.+i*6.
			g.beam(Vector3(side*19.,y+4.,7.),Vector3(side*4.,y,20.),1.7,patina,1.1)
			var p := Vector3(side*(8.+i*4.),0,-10.)
			g.column(p,15.,_rn.randf_range(38.,70.),1.55,1.74,INK)
		g.waterfall(Vector3(side*21.,37.,17.),4.,45.)
	g.column(Vector3(0,0,17.),19.,28.,3.,2.,coal,6,2.)
	_rose(g,heart+Z*22.,10.,coal)

func _organ(g:Mason) -> void:
	for i in range(-14,15):
		var f := float(i)/14.
		var p := Vector3(40.*f,16.,-10.+29.*f*f)
		var h := 11.+61.*(1.-absf(f))+11.*cos(f*11.)
		g.column(p,.0,h,1.85,1.65,STONE,7)
		g.column(p,h-11.,.53,1.91,1.91,_tide,7,1.)
		g.column(p,h,1.43,1.61,2.1,TRIM,7)
		g.column(p,h+1.43,.4,2.13,2.13,_tide,7,1.42)
		g.beam(p+UP*(h-8.)+Z*1.8,p+UP*(h-1.)+Z*1.8,.46,_tide,.28,4,.83)
	for i in 8:
		var depth := i*6.-19.
		var rib := Vector3(0,21.,depth)
		g.arch(rib,45.-2.85*i,86.-7.*i,2.9,BLUE)
		g.arch(rib+Z,42.-2.85*i,80.-7.*i,.51,_tide)
		for side:float in [-1.,1.]:
			var p := rib+X*side*(45.-2.85*i)
			g.column(p,-8.,12.,3.75,3.,ROCK)
			if i%2==0:
				g.waterfall(p+Z*4.+UP*5.,4.,33.)
	_rose(g,Vector3(0,43,23),12.,_tide)

func _bell(g:Mason) -> void:
	# The casting hangs clear of the water and the bronze has separate crown,
	# shoulder, waist, mouth and filleted sound bow.
	var bell := Color("d29654")
	var shade := Color("65413b")
	var low := Color("9c6242")
	for tier in [[29.,2.,24.,24.,TRIM],[31.,1.,24.,23.,shade],
			[32.,2.,23.6,22.,bell],[34.,1.3,22.,21.,GOLD],[35.3,4.,21.,18.,low],
			[39.3,1.,18.62,18.62,GOLD],[40.3,6.,18.,16.,bell],[46.3,11.,16.,15.,bell],
			[57.3,1.8,16.,16.,low],[59.1,2.,15.,14.5,bell],[61.1,.52,15.,15.,GOLD],
			[61.62,3.,14.5,13.,shade],[64.62,4.,13.,6.,bell],[68.62,2.,6.,4.7,TRIM]]:
		g.column(Vector3.ZERO,tier[0],tier[1],tier[2],tier[3],tier[4],32,.069)
	for i in 30:
		var angle := TAU*i/30.
		var v := Z.rotated(UP,angle)
		g.beam(v*16.47+UP*39.8,v*15.42+UP*60.,.33,GOLD,.2)
		var line := v*19.35+UP*37.9
		g.beam(line,line+UP*_rn.randf_range(.55,1.42),.18,LIGHT,.14,3,1.9)
	g.column(UP*17.,.0,13.,1.74,1.93,shade)
	g.column(UP*19.,.0,5.,3.5,3.,TRIM)
	g.column(UP*18.,.0,1.9,2.,3.5,LIGHT,10,1.37)
	for side:float in [-1.,1.]:
		for j in 8:
			var p := X*side*(25.+j*1.54)+Z*18.+UP*16.9
			_needlework(g,p,1.,9.+absf(4.-j)*2.)
		var post := X*side*37.
		g.box(post+UP*14.,12.,75.,15.,BLUE)
		g.box(post+UP*84.,15.,5.,17.,TRIM)
		g.column(post,89.,28.,8.6,.1,INK)
		for i in 4:
			var p := post+X*side*4.*i+Z*(5.+3.*i)
			g.column(p,7.,68.-i*11.,3.,2.,ROCK)
			g.column(p,75.-i*11.,19.,3.2,.08,GOLD)
		for i in 5:
			var p := post+UP*(20.+i*13.)
			g.box(p,13.,1.9,16.,STONE)
			g.beam(p+Z*7.92,p+Z*7.92+UP*9.,1.28,LIGHT,.67,4,1.54)
		for j in 2:
			var origin := UP*69.+X*side*3.+Z*j*3.5
			var end := post+UP*84.+Z*(j*7.-4.)
			g.beam(origin,end,.74,shade)
			for i in 16:
				var v := origin.lerp(end,float(i)/16.)
				g.wheel(v+Z*.56,1.27,.52,GOLD,.08,8)
	g.arch(UP*77.,37.,29.,3.8,STONE)
	g.arch(UP*77.,34.,26.,1.,TRIM)
	g.beam(UP*70.,UP*105.,1.55,INK)
	_rose(g,Vector3(0,49,16.3),5.,LIGHT)

func _islets(map) -> void:
	var area:Rect2=map.bounds
	var g := Mason.new()
	# Four chains of submerged towers with both sparse and dense stretches.
	for side:float in [-1.,1.]:
		var cliff := area.position.x if side<0 else area.end.x
		for i in 24:
			var z := lerpf(area.position.y-57.,area.end.y,float(i)/23.)
			var p := Vector3(cliff+side*(sin(i*.7)*12.+46.),SEA,z)
			var w := _rn.randf_range(9.,25.)
			var h := _rn.randf_range(11.,48.)
			_stamp("isle",p,Vector3(w,h,w),i*.48)
			if i%3==0:
				_stamp("butte",p+X*side*44.,Vector3(38.,_rn.randf_range(29.,68.),29.),i*1.8)
			if i%3==1:
				_stamp("keep",p+UP*(h*.75),Vector3.ONE*_rn.randf_range(.56,1.46))
			if i%3==2:
				g.waterfall(p+UP*(h*.88)-X*side*(w*.65),w*.48,h+2.,-PI*side*.5)
		for i in 18:
			var p := Vector3(cliff+side*29.,SEA-1.,area.position.y-22.+i*23.)
			_stamp("span",p,Vector3(23./18.,1.24,1.31),PI*.5)
			if i%4==1:
				_stamp("needle",p+X*side*3.,Vector3(2.,1.87,2.))
	_sculpt(g)

func _clear(map,c:Vector2,r:float,fore := .0) -> bool:
	# Never put a tall tower between the combat camera and walkable land.
	var back := c-Vector2(0,r+fore)
	var origin := c-Vector2(r,r+fore)
	var cells := ceili(r*.5)
	var rows := ceili((r*2.+fore)*.25)
	for i in cells+1:
		for j in rows+1:
			if map.contains(origin+Vector2(i*r*2./cells,j*(2.*r+fore)/rows)): return false
	for cut in map.hazards:
		if cut.p.distance_to(c)<r+9.: return false
	return not map.contains(back)

func _parapets(map) -> void:
	var taken:Array[Vector2]=[]
	var g := Mason.new()
	for center:Vector2 in map.rooms:
		for i in 24:
			var theta := i*2.4
			var dir := Vector2.RIGHT.rotated(theta)
			var v := center+dir*_rn.randf_range(23.,54.)
			if not _clear(map,v,7.,16.): continue
			var overlap := false
			for other in taken:
				if v.distance_to(other)<20.:
					overlap=true
					break
			if overlap: continue
			taken.append(v)
			var p := Vector3(v.x,SEA-.45,v.y)
			var scale3 := _rn.randf_range(.54,.99)
			# Keep an open cone of sky at the southern arrival, and a lower
			# section of ruin through the spine of each district.
			var corridor := absf(v.x) < 24.+(-v.y)*.13
			if corridor and v.y < 10.:
				if v.y > -65.: continue
				scale3 *= .45
			if _district in [0,3,5] and i%5==3:
				_stamp("wreck",p,Vector3.ONE*1.13,sin(i)*.62,.28*sin(i*1.3))
			elif i%5 in [0,1]:
				_stamp("isle",p,Vector3(5.,8.,5.))
				_stamp("needle" if i%2==0 else "keep",p+UP*4.,Vector3(scale3,scale3*.86,scale3),i,.07*sin(i*.31))
			elif i%5==2:
				var height := _rn.randf_range(8.,14.) if corridor else _rn.randf_range(11.,22.)
				_stamp("isle",p,Vector3(7.,height,7.))
				_stamp("butte",p-X*3.86,Vector3(4.,height*.82,4.))
				g.waterfall(p+Z*6.62+UP*(height*.98),3.1,height+2.)
				g.waterfall(p+X*2.69+Z*6.31+UP*(height*.79),1.3,height+2.)
			else:
				for j in 4:
					var off := Vector3(5.3*cos(j*1.57),0,5.3*sin(j*1.57))
					_stamp("pillar",p+off,Vector3.ONE*_rn.randf_range(.49,1.03),i+j,_rn.randf_range(-.24,.24))
	if g.points.size()>0: _sculpt(g)
	# Add near, low rubble in shallow water; these fragments are visible
	# even when looking almost straight down from the combat camera.
	for shore:PackedVector2Array in map.polygons:
		if shore.size()<64: continue
		for i in range(0,shore.size(),23):
			var tangent := shore[(i+5)%shore.size()]-shore[i-5]
			var out := tangent.orthogonal().normalized()
			var v := shore[i]+out*_rn.randf_range(5.,12.)
			if not _clear(map,v,3.): continue
			var p := Vector3(v.x,SEA-.37,v.y)
			var size3 := _rn.randf_range(.41,.79)
			if i%3==0:
				_stamp("pillar",p,Vector3.ONE*size3,i,.37*sin(i))
			else:
				_stamp("butte",p,Vector3(4.,7.,4.)*size3,i)

func _birds(map) -> void:
	var pts := PackedVector3Array()
	var data := PackedVector2Array()
	var depth := PackedVector2Array()
	for center:Vector2 in map.rooms:
		var base := Vector3(center.x+_rn.randf_range(-31.,31.),_rn.randf_range(12.,23.),center.y-_rn.randf_range(39.,71.))
		for bird in 6:
			var tag := base+Vector3(_rn.randf_range(-6.,6.),_rn.randf_range(-1.9,1.9),_rn.randf_range(-1.,1.))
			var wing := _rn.randf_range(.43,.93)
			for s:float in [-1.,1.]:
				var hinge := Vector3(.44*wing*s,.18*wing,0.)
				var tip := Vector3(wing*s,.02,-.14)
				var root := Z*.18*wing
				for p:Vector3 in [root,-root,hinge,-root,hinge,tip]:
					pts.append(tag+p)
					data.append(Vector2(tag.x,tag.y))
					depth.append(Vector2(tag.z,0.))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=pts
	arr[Mesh.ARRAY_TEX_UV]=data
	arr[Mesh.ARRAY_TEX_UV2]=depth
	var mat := ShaderMaterial.new()
	mat.shader=FLOCK
	mat.set_shader_parameter("air",_air)
	var model := ArrayMesh.new()
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var body := MeshInstance3D.new()
	body.mesh=model
	body.material_override=mat
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.extra_cull_margin=17.
	add_child(body)
