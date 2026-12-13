extends Node3D

const Book = preload("res://game/grimoire.gd")
const Sigil = preload("res://shaders/sigil.gdshader")
const World = preload("res://game/world.gd")
const Figure = preload("res://game/figure.gd")
const GOLD = Color("da9a4d")
const DARK = Color("283037")
const BRONZE = Color("8c5530")
const MINT = Color("57fdda")
const CORAL = Color("ff414a")
var run
var camera: Camera3D
var hero
var gate
var halo
var rendering = {}
var materials = {}
var forms = {}
var active = []
var flashes = []
var zoom = 1.0
var quiet = false
var shake = 0.0
var eye = Vector2.ZERO

func at(p, altitude=0.0):
	return Vector3(p.x,altitude,p.y)

func build(session):
	run = session
	var world = World.new()
	add_child(world)
	world.build(run.chapter,run.map.rects,run.map.blocks,1203+run.chapter)
	camera = Camera3D.new()
	camera.fov = 40
	add_child(camera)
	camera.current = true
	eye = run.pos
	hero = actor("hero")
	halo = decal(hero,"blink",1.02,2.0)
	var lantern = OmniLight3D.new()
	lantern.light_color = Color("ffdaa8")
	lantern.light_energy = .78
	lantern.omni_range = 5.6
	lantern.position = Vector3(0,2.8,0.8)
	hero.add_child(lantern)
	for i in 2:
		var flash = OmniLight3D.new()
		add_child(flash)
		flash.light_energy = 0
		flash.omni_range = 7
		flashes.append(flash)
	make_gate()
	for i in run.map.hazards.size(): hazard(i)
	run.effect.connect(fx)
	tick(0)

func cluster(parent,p):
	var node = Node3D.new()
	parent.add_child(node)
	node.position = p
	return node

func shape(parent,kind,p,size,color,glow=0.0):
	var node = MeshInstance3D.new()
	if not forms.has(kind):
		var mesh
		match kind:
			"ring":
				mesh = TorusMesh.new()
				mesh.outer_radius=1
				mesh.inner_radius=.935
				mesh.rings=48
				mesh.ring_segments=6
			"cube": mesh = BoxMesh.new()
			"disc","gem","rod","cone":
				mesh = CylinderMesh.new()
				mesh.height = 1
				mesh.radial_segments = 6 if kind=="gem" else 16
				if kind in ["gem","cone"]: mesh.top_radius = .012
				mesh.rings = 1
			_:
				mesh = SphereMesh.new()
				mesh.height=1
				mesh.radial_segments=12
				mesh.rings=6
		forms[kind] = mesh
	var key = str(color)+str(glow)
	if not materials.has(key):
		var mat = StandardMaterial3D.new()
		mat.albedo_color = color
		mat.metallic = .55
		mat.roughness = .39
		if glow>0:
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = glow
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		materials[key] = mat
	node.mesh = forms[kind]
	node.material_override = materials[key]
	node.position = p
	node.scale = size
	if glow>0: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func line(parent,a,b,r,col,glow=0.0):
	if a.distance_to(b)<0.001: return
	var part = shape(parent,"rod",(a+b)*.5,Vector3(r,a.distance_to(b),r),col,glow)
	part.quaternion = Quaternion(Vector3.UP,a.direction_to(b))

func decal(parent,element,radius,form,alt=0.063):
	var node = MeshInstance3D.new()
	var mat = ShaderMaterial.new()
	mat.shader = Sigil
	var tint = Book.color(element)
	if element=="oil": tint = Color("542f22")
	if element=="shadow": tint = Color.BLACK
	mat.set_shader_parameter("tint",tint)
	mat.set_shader_parameter("form",form)
	mat.set_shader_parameter("seed_value",randf()*20)
	mat.render_priority = 1+int(form) if form<4 else 0
	if not forms.has("plane"): forms.plane = PlaneMesh.new()
	node.mesh = forms.plane
	node.material_override = mat
	node.position.y = alt
	node.scale = Vector3(radius,1,radius)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func actor(kind):
	var body = Figure.new()
	add_child(body)
	body.setup(kind)
	decal(body,"shadow",1.4 if kind in ["bishop","warden"] else .96,4.,.046)
	return body

func jewel(parent,p,r,col):
	var node = cluster(parent,p)
	for s in [-1,1]:
		var shard = shape(node,"gem",Vector3(0,s*r*.55,0),Vector3(r*1.38,r*1.1,r*1.38),col,1.9)
		if s<0: shard.rotation.x = PI
	return node

func make_seal(p):
	var base = cluster(self,at(p))
	for i in 4:
		var d = 2.55-i*.37
		shape(base,"disc",Vector3.UP*(.08+i*.13),Vector3(d,.14,d),GOLD if i%2 else DARK)
	var crown = cluster(base,Vector3.UP*1.82)
	crown.name = "Crown"
	jewel(crown,Vector3.ZERO,.63,CORAL)
	for i in 3:
		var ring = shape(crown,"ring",Vector3.ZERO,Vector3.ONE*(1.05+.14*i),GOLD if i<2 else BRONZE)
		ring.rotation=Vector3(PI*.5,.85*i,.27*i)
	for i in 6:
		var d = Vector3.BACK.rotated(Vector3.UP,i*TAU/6)
		shape(base,"gem",d*1.05+Vector3.UP*.72,Vector3(.24,1.44,.24),GOLD)
	decal(base,"warning",2.25,2.)
	return base

func make_gate():
	var base = cluster(self,at(run.map.exit_pos))
	for side in [-1,1]:
		var foot = Vector3(side*1.95,0,0)
		for i in 5:
			var d = 1.1-i*.12
			shape(base,"disc",foot+Vector3.UP*(.15+i*.23),Vector3(d,.26,d),DARK if i%2==0 else GOLD)
		shape(base,"cone",foot+Vector3.UP*2.6,Vector3(.58,4.4,.58),BRONZE)
		jewel(base,foot+Vector3.UP*3.65,.28,GOLD)
	for i in 2:
		shape(base,"ring",Vector3.UP*2.1,Vector3.ONE*(2.0+i*.22),GOLD if i==0 else DARK).rotation.x=PI/2
	gate = cluster(base,Vector3.ZERO)
	decal(gate,"star",2.45,2)
	var portal = decal(gate,"star",2,3)
	portal.position.y=2.08
	portal.rotation.x=PI/2
	for i in 12:
		jewel(gate,Vector3.UP*2.1+Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/12)*2.1,.125,Book.color("star"))

func hazard(index):
	var h = run.map.hazards[index]
	var base = cluster(self,at(h.p))
	base.rotation.y = atan2(h.dir.x,h.dir.y)
	if h.kind=="gap":
		shape(base,"cube",Vector3(0,-.16,0),Vector3(6,.28,4.06),Color("66acc0"),.4)
		for i in 9: shape(base,"cube",Vector3(0,.012,i*.5-2),Vector3(5.98,.035,.06),MINT,1.4)
	else:
		for i in 14:
			var origin = Vector3(i*.43-2.82,0,sin(i)*.42)
			if h.kind=="briar":
				for sign_x in [-1,1]:
					var top = origin+Vector3(sign_x*.63,1.48+.35*cos(i*5.3),sin(i)*.56)
					line(base,origin,top,.23,Color("542728"))
					shape(base,"gem",top,Vector3(.23,.72,.23),Color("b94e4d")).rotation.z=-sign_x*.53
					shape(base,"gem",top*.7,Vector3(.22,.62,.19),Color("7c9839")).rotation.z=sign_x
			else:
				shape(base,"gem",origin+Vector3.UP*.8,Vector3(.8,1.75,.9),Color("ff4d13"),1.5)
				shape(base,"gem",origin+Vector3.UP*.33+Vector3.BACK*.12,Vector3(.61,1.05,.83),Color("ffc338"),2)
	set_meta("hazard%d"%index,base)

func vessel(jar):
	var body = cluster(self,at(jar.p))
	var color = Book.color(jar.type)
	shape(body,"ball",Vector3.UP*.66,Vector3(1.,1.12,1.),color,1.1)
	for y in [.16,.85]:
		shape(body,"disc",Vector3.UP*y,Vector3(1.02,.13,1.02),BRONZE)
		shape(body,"disc",Vector3.UP*(y+.07),Vector3(1.06,.035,1.06),GOLD)
	for i in 4:
		var pos = Vector3.BACK.rotated(Vector3.UP,TAU*.25*i)*.47
		line(body,pos+Vector3.UP*.15,pos+Vector3.UP*.85,.095,DARK)
	shape(body,"disc",Vector3.UP*1.14,Vector3(.45,.33,.45),GOLD)
	shape(body,"disc",Vector3.UP*1.35,Vector3(.52,.12,.52),DARK)
	return body

func treasure(d):
	var body = cluster(self,at(d.p))
	if d.chest:
		shape(body,"cube",Vector3.UP*.49,Vector3(1.65,.95,1.01),BRONZE)
		for x in [-.63,0,.63]: shape(body,"cube",Vector3(x,.49,0),Vector3(.11,1.02,1.09),GOLD)
		shape(body,"cube",Vector3.UP*.6,Vector3(1.72,.10,1.12),GOLD,1.5)
	var gem = jewel(body,Vector3.UP,.33,Book.color(Book.LOOT[d.item][2]))
	gem.name = "Prize"
	decal(body,"star",1.23,2)
	return body

func fx(style,source,target,element,r,seconds):
	if run.pos.distance_to(target)>19: return
	var col = Book.color(element)
	var root = cluster(self,at(target))
	var a = at(source-target,1.24)
	var b = Vector3.UP*.95
	if style=="ray":
		var n = 9 if element=="lightning" else 4
		var last = a
		for i in n:
			var t = float(i+1)/n
			var next = a.lerp(b,t)
			if element=="lightning" and i<n-1: next += Vector3(randf()-.5,randf()-.5,randf()-.5)*.86
			elif element!="blink": next.y+=sin(PI*t)*.33
			line(root,last,next,r*1.65,col,2.65)
			last = next
		shape(root,"ball",b,Vector3.ONE*r*5,col,3)
	elif style=="meteor":
		shape(root,"ball",Vector3.ZERO,Vector3.ONE*2.1,col,2.)
		for i in 7:
			shape(root,"gem",Vector3(randf()-.5,1.85,randf()-.5),Vector3(.74,4.9,.74),GOLD,2.0)
	else:
		decal(root,element,r,3.0,.14)
		for i in (7 if quiet else 14):
			var dir = Vector3.BACK.rotated(Vector3.UP,i*2.4)
			var spike = element in ["earth","ice","nature","fire"]
			var width = .21 if spike else .095
			var shard = shape(root,"gem",dir*r*randf_range(.33,.95),Vector3(width,randf_range(.68,1.76) if spike else .46,width),col,1.85)
			shard.rotation.z = -dir.x*.85
			shard.rotation.x = dir.z*.85
		if not quiet:
			var flash = flashes.pop_front()
			flash.position = at(target,1.65)
			flash.light_color = col
			flash.light_energy = minf(6,r*1.7)
			flashes.append(flash)
			if r>=3.5: shake = .11
	active.append({"node":root,"age":0.0,"life":seconds,"style":style,"r":r})

func update_fx(dt):
	for flash in flashes: flash.light_energy = maxf(0,flash.light_energy-dt*15)
	for i in range(active.size()-1,-1,-1):
		var f = active[i]
		f.age+=dt
		var t = f.age/f.life
		if t>=1:
			f.node.queue_free()
			active.remove_at(i)
			continue
		match f.style:
			"burst":
				var size = 1.-pow(1.-t,3)
				f.node.scale = Vector3(size+.01,1,size+.01)
				f.node.rotation.y=t*.82
				f.node.get_child(0).material_override.set_shader_parameter("intensity",1.-t*t)
				for j in range(1,f.node.get_child_count()):
					var chip = f.node.get_child(j)
					chip.position.y = sin(PI*t)*(.8+.25*(j%5))
					chip.scale *= pow(1.-t,dt*8)
			"meteor": f.node.position.y = 13.0*(1.-t*t)
			"ray":
				for child in f.node.get_children():
					child.scale.x *= pow(1.-t,dt*24)
					child.scale.z = child.scale.x

func track(id,body):
	rendering[id] = body
	return body

func tick(dt):
	var p = run.pos
	eye = eye.lerp(p,1.-exp(-dt*12.))
	shake = maxf(0,shake-dt)
	var look = at(eye,.6) + Vector3(sin(run.time*120),0,cos(run.time*153))*shake
	camera.position = look+Vector3(0,17,14)*zoom
	camera.look_at(look)
	hero.position = at(p)
	hero.rotation.y = lerp_angle(hero.rotation.y,atan2(-run.facing.x,-run.facing.y),minf(1,dt*18))
	hero.animate(dt,run.moving,run.casting,run.hurt)
	hero.adorn(run.gear)
	halo.visible = run.shield>0 or run.immune>.42 or run.haste>0
	gate.visible = run.gate_open
	for i in run.map.hazards.size():
		var h = run.map.hazards[i]
		var base = get_meta("hazard%d"%i)
		base.visible = h.off if h.kind=="gap" else not h.off
		if h.kind=="flame" and base.visible:
			for child in base.get_children():
				child.scale.y=1.3+.55*sin(run.time*9.+child.get_index()*4.)
	var seen = {}
	for f in run.fields:
		if p.distance_to(f.p)>20: continue
		seen[f.id]=true
		if not rendering.has(f.id):
			var mark = track(f.id,decal(self,f.type,f.r,0.,.052+f.id%10*.001))
			mark.position = at(f.p,mark.position.y)
		rendering[f.id].scale=Vector3(f.r,1,f.r)
	for jar in run.jars:
		if jar.p.distance_to(p)>18: continue
		seen[jar.id] = true
		var node = rendering[jar.id] if rendering.has(jar.id) else track(jar.id,vessel(jar))
		node.position = at(jar.p,.38 if jar.travel>0 else 0.)
		if jar.travel>0: node.rotate_x(dt*11.)
	for d in run.drops:
		if d.p.distance_to(p)>18: continue
		seen[d.id] = true
		var body = rendering[d.id] if rendering.has(d.id) else track(d.id,treasure(d))
		var prize = body.get_node("Prize")
		prize.rotation.y = run.time*2
		prize.position.y=(1.77 if d.chest else .94)+sin(run.time*3)*.16
	for shot in run.missiles:
		seen[shot.id] = true
		var missile
		if not rendering.has(shot.id):
			missile = track(shot.id,jewel(self,Vector3.ZERO,.32,CORAL))
			shape(missile,"ball",Vector3.UP*.04,Vector3.ONE*.41,Color("ffcf79"),2.6)
		else: missile=rendering[shot.id]
		missile.position=at(shot.p,.95)
		missile.rotation=Vector3(run.time*6,0,.75)
	for e in run.foes:
		if e.p.distance_to(p)>19: continue
		seen[e.id]=true
		if e.kind=="seal":
			var base = rendering[e.id] if rendering.has(e.id) else track(e.id,make_seal(e.p))
			base.get_node("Crown").rotation.y=run.time*1.2
			base.get_node("Crown").position.y=1.86+.23*sin(run.time*2.4)
			continue
		var body = rendering[e.id] if rendering.has(e.id) else track(e.id,actor(e.kind))
		body.position=at(e.p)
		body.rotation.y=lerp_angle(body.rotation.y,atan2(-e.dir.x,-e.dir.y),minf(1,dt*17))
		body.animate(dt if e.ice<=0 else 0.,e.walk,e.cast,e.hurt,e.windup)
		if body.has_method("afflict"): body.afflict(e)
		if e.elite and e.kind!="bishop":
			body.scale=Vector3.ONE*1.37
		if e.windup>0:
			var key = -e.id
			var radius = {"warden":3.1,"bishop":3.2,"cantor":.99}.get(e.kind,1.55)
			if e.elite: radius = 1.2 if run.special(e)=="fan" else 3.2
			seen[key]=true
			var tele = rendering[key] if rendering.has(key) else track(key,decal(self,"warning",radius,1.,.12))
			tele.position=at(e.aim,.12)
			tele.scale=Vector3(radius,1,radius)
			var windup_duration = 1.03-e.phase*.13 if e.elite else run.STATS[e.kind][4]
			tele.material_override.set_shader_parameter("progress",1.-e.windup/windup_duration)
	for key in rendering.keys():
		if not seen.has(key):
			rendering[key].queue_free()
			rendering.erase(key)
	update_fx(dt)
