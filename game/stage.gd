extends Node3D

const Book = preload("res://game/grimoire.gd")
const Sigil = preload("res://shaders/sigil.gdshader")
const Horizon = preload("res://game/horizon.gd")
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
var world
var horizon
var view_mode = 0
var pitch_mix = 1.
var threat_linger = 0.
var relief: Texture2D
var grid_uv: Vector4
var springs = {}
var crossings = []
var perspective = 0.
var eye_height = 0.
var framing = Vector2.ZERO
var aim_pos = Vector3.ZERO

func at(p, altitude=0.0):
	return Vector3(p.x,run.map.height(p)+altitude,p.y)

func build(session):
	run = session
	var terrain=run.map
	var heightmap=Image.create_from_data(terrain.pitch,terrain.rows,false,Image.FORMAT_RF,terrain.elevations.to_byte_array())
	relief=ImageTexture.create_from_image(heightmap)
	grid_uv=Vector4(terrain.bounds.position.x-terrain.STEP*.5,terrain.bounds.position.y-terrain.STEP*.5,
		1./(terrain.pitch*terrain.STEP),1./(terrain.rows*terrain.STEP))
	world = World.new()
	add_child(world)
	world.build(run.chapter,terrain,1203+run.chapter)
	horizon=Horizon.new()
	add_child(horizon)
	horizon.build(run.chapter,terrain,world.environment)
	camera = Camera3D.new()
	camera.fov = 45
	camera.far=1100.
	camera.near=.22
	add_child(camera)
	camera.current = true
	eye = run.pos
	eye_height=run.map.height(eye)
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
	for place in terrain.hidden: make_spring(place)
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
	mat.set_shader_parameter("relief",relief)
	mat.set_shader_parameter("lookup",grid_uv)
	mat.set_shader_parameter("lift",alt)
	mat.set_shader_parameter("hostile",element in run.COUNTERS)
	mat.set_shader_parameter("form",form)
	mat.set_shader_parameter("seed_value",randf()*20)
	mat.render_priority = 1+int(form) if form<4 else 0
	if not forms.has("plane"):
		forms.plane=PlaneMesh.new()
		forms.plane.subdivide_width=14
		forms.plane.subdivide_depth=14
	node.mesh = forms.plane
	node.material_override = mat
	node.position.y = alt
	node.scale = Vector3(radius,1,radius)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin=2.
	parent.add_child(node)
	return node

func actor(kind):
	var body = Figure.new()
	add_child(body)
	body.setup(kind)
	decal(body,"shadow",1.42 if kind in ["bishop","warden","crab","hart","weaver","manta","drake"] else .96,4.,.063)
	return body

func jewel(parent,p,r,col):
	var node = cluster(parent,p)
	for s in [-1,1]:
		var shard = shape(node,"gem",Vector3(0,s*r*.55,0),Vector3(r*1.38,r*1.1,r*1.38),col,1.9)
		if s<0: shard.rotation.x = PI
	return node

func make_spring(place):
	var p=run.map.rooms[place]
	var base=cluster(self,at(p))
	springs[place]=base
	for j in 3:
		var r=3.9-j*.52
		shape(base,"disc",Vector3.UP*(j*.14-.08),Vector3(r,.35,r),[DARK,BRONZE,DARK][j])
	shape(base,"disc",Vector3.UP*.4,Vector3(2.64,.15,2.64),Color("28798a"),1.5)
	var heart=cluster(base,Vector3.UP*1.79)
	heart.name="Water"
	for side in [-1,1]:
		var hoop=shape(heart,"ring",Vector3.ZERO,Vector3.ONE*1.05,GOLD)
		hoop.rotation=Vector3(1.1,side*.68,0)
	jewel(heart,Vector3.ZERO,.4,MINT)
	for j in 9:
		var angle=j*TAU/9.
		var delta=Vector2.RIGHT.rotated(angle)*2.1
		var height=.6+.34*cos(3.*angle)+.5
		var foot=at(p+delta)-base.position
		shape(base,"gem",foot+Vector3.UP*(height*.5),Vector3(.46,height,.46),BRONZE)
		jewel(base,foot+Vector3.UP*height,.105,MINT)
	decal(base,"heal",3.45,2)
	var beacon=cluster(base,Vector3.ZERO)
	beacon.name="Signal"
	for j in 7:
		var orbit=Vector3.FORWARD.rotated(Vector3.UP,j*2.4)
		jewel(beacon,orbit*(.38+j*.14)+Vector3.UP*(3.+j*.56),.113,MINT)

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
	portal.material_override.set_shader_parameter("grounded",false)
	portal.position.y=2.08
	portal.rotation.x=PI/2
	for i in 12:
		jewel(gate,Vector3.UP*2.1+Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/12)*2.1,.125,Book.color("star"))

func hazard(index):
	var h = run.map.hazards[index]
	var base = cluster(self,at(h.p))
	base.rotation.y = atan2(h.dir.x,h.dir.y)
	if h.kind=="gap":
		shape(base,"cube",Vector3(0,-.16,0),Vector3(7.6,.28,4.21),Color("66acc0"),.4)
		for i in 9: shape(base,"cube",Vector3(0,.012,i*.5-2),Vector3(7.58,.035,.06),MINT,1.4)
	else:
		for i in 18:
			var origin = Vector3(i*.43-3.65,0,sin(i)*.42)
			if h.kind=="briar":
				for sign_x in [-1,1]:
					var top = origin+Vector3(sign_x*.63,1.48+.35*cos(i*5.3),sin(i)*.56)
					line(base,origin,top,.23,Color("542728"))
					shape(base,"gem",top,Vector3(.23,.72,.23),Color("b94e4d")).rotation.z=-sign_x*.53
					shape(base,"gem",top*.7,Vector3(.22,.62,.19),Color("7c9839")).rotation.z=sign_x
			else:
				shape(base,"gem",origin+Vector3.UP*.8,Vector3(.8,1.75,.9),Color("ff4d13"),1.5)
				shape(base,"gem",origin+Vector3.UP*.33+Vector3.BACK*.12,Vector3(.61,1.05,.83),Color("ffc338"),2)
	crossings.append({"node":base, "open":float(h.off)})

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
	const Magic = preload("res://game/spell_fx.gd")
	if run.pos.distance_to(target)>19: return
	var origin = at(source,1.24)
	if source==run.pos and style=="ray":
		origin+=Vector3(.66,.5,-.29).rotated(Vector3.UP,hero.rotation.y)
	var node = Magic.make(self,style,origin,at(target),element,r)
	if style=="burst" and not quiet:
		var flash = flashes.pop_front()
		flash.position = at(target,1.65)
		flash.light_color = Book.color(element)
		flash.light_energy = minf(3.6,r*.9)
		flashes.append(flash)
		if r>=4.5 and element in ["earth","fire","warning"]:
			shake = maxf(shake,.047)
	active.append({"node":node,"age":0.0,"life":seconds})

func update_fx(dt):
	for flash in flashes: flash.light_energy = maxf(0,flash.light_energy-dt*14)
	for i in range(active.size()-1,-1,-1):
		var f = active[i]
		f.age+=dt
		var t = f.age/f.life
		if t>=1:
			f.node.queue_free()
			active.remove_at(i)
			continue
		f.node.material_override.set_shader_parameter(&"progress",t)

func track(id,body):
	rendering[id] = body
	return body

# The lens eases out of the landscape view before enemies enter staff range.
# Height is filtered independently so running over cobbles never shakes the camera.
func frame_camera(dt):
	var danger=run.in_danger
	var group=Vector2.ZERO
	var weight=0.
	for e in run.foes:
		var diff=e.p-run.pos
		if diff.length_squared()>=255. or e.hp<=0: continue
		danger=true
		var priority=(4. if e.elite or e.kind=="seal" else 1.)*(1.-smoothstep(10.,16.,diff.length()))
		group+=diff*priority
		weight+=priority
	# Look slightly into the fight so tall guardians and wards clear the HUD.
	var bias=Vector2.ZERO if quiet else (group*.39/maxf(weight,1.)).limit_length(3.14)
	framing=bias if dt==0 else framing.lerp(bias,1.-exp(-dt*4.))
	if danger or run.hurt>0. or run.missiles: threat_linger=1.9
	else: threat_linger=maxf(0.,threat_linger-dt)
	var target=1.0
	if view_mode==1 or quiet: target=0.
	elif threat_linger>0.: target=0.
	elif run.moving and view_mode!=2:
		target=clampf(.51-.35*run.facing.y,.15,.86)
	if dt==0: pitch_mix=target
	else: pitch_mix=lerpf(pitch_mix,target,1.-exp(-dt*(4.5 if danger else 1.95)))
	perspective=smoothstep(0.,1.,pitch_mix)
	eye=eye.lerp(run.pos,1.-exp(-dt*12.))
	eye_height=lerpf(eye_height,run.map.height(eye),1.-exp(-dt*7.))
	shake=maxf(0.,shake-dt)
	var near_tower=1.-smoothstep(25.,78.,run.pos.distance_to(run.map.exit_pos))
	var elevation=deg_to_rad(lerpf(46.,20.-4.*near_tower,perspective))
	var distance=lerpf(23.8,13.25+1.4*near_tower,perspective)*zoom
	camera.fov=lerpf(43.,55.,perspective)
	aim_pos=Vector3(eye.x+framing.x,eye_height+.85,eye.y+framing.y)
	camera.position=aim_pos+Vector3(0,sin(elevation),cos(elevation))*distance
	camera.position+=Vector3(sin(run.time*120),0,cos(run.time*153))*shake
	camera.rotation=Vector3(-elevation+deg_to_rad(9.8)*perspective,0,0)

func ground_point(point:Vector2)->Vector2:
	var ray=camera.project_ray_origin(point)
	var dir=camera.project_ray_normal(point)
	var d=0.
	# Stop at the first slope intersected. Sky taps pick a point toward the horizon.
	for i in 45:
		var v=ray+dir*d
		var p=Vector2(v.x,v.z)
		var height=v.y-run.map.height(p)
		if absf(height)<.018: return p
		d+=clampf(height/maxf(.28,-dir.y),-.8,2.7)
		if d>62.: break
	return run.pos+Vector2(dir.x,dir.z).normalized()*18.

func tick(dt):
	var p=run.pos
	frame_camera(dt)
	hero.position=at(p)
	world.follow(hero.position,run.foes)
	for place in springs:
		var spring=springs[place]
		spring.visible=spring.position.distance_to(hero.position)<85.
		if not spring.visible: continue
		spring.get_node("Water").rotation.y=run.time*.78
		spring.get_node("Water").position.y=1.88+sin(run.time*2.)*.14
		var beam=spring.get_node("Signal")
		beam.visible=not run.explored(place)
		beam.rotation.y=run.time*.78
	hero.rotation.y = lerp_angle(hero.rotation.y,atan2(-run.facing.x,-run.facing.y),minf(1,dt*18))
	hero.animate(dt,run.moving,run.casting,run.hurt)
	hero.adorn(run.gear)
	halo.visible = run.shield>0 or run.immune>.42 or run.haste>0
	gate.visible = run.gate_open
	for i in run.map.hazards.size():
		var h = run.map.hazards[i]
		var crossing = crossings[i]
		var base = crossing.node
		crossing.open = move_toward(crossing.open,float(h.off),dt*3.6) if not quiet else float(h.off)
		var shown = smoothstep(0.,1.,crossing.open)
		base.visible = shown>0. if h.kind=="gap" else shown<1.
		if not base.visible: continue
		if h.kind=="gap":
			base.position.y=run.map.height(h.p)-1.35*(1.-shown)
		else:
			base.scale.y=maxf(.01,1.-shown)
			if h.kind=="flame" and p.distance_to(h.p)<46.:
				for child in base.get_children():
					child.scale.y=1.3+.55*sin(run.time*9.+child.get_index()*4.)
	var seen = {}
	for f in run.fields:
		if p.distance_to(f.p)>31: continue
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
		if e.p.distance_to(p)>35: continue
		seen[e.id]=true
		if e.kind=="seal":
			var base = rendering[e.id] if rendering.has(e.id) else track(e.id,make_seal(e.p))
			var thread=base.get_node_or_null("Thread")
			if e.guard>=0:
				if not thread:
					thread=shape(base,"rod",Vector3.ZERO,Vector3.ONE,Book.color(run.WARD[run.chapter]),1.48)
					thread.name="Thread"
				for guard in run.foes:
					if guard.id!=e.guard: continue
					var a=Vector3.UP*1.86
					var b=at(guard.p,1.28)-base.position
					thread.position=(a+b)*.5
					var width=.065+.023*sin(run.time*5.)
					thread.scale=Vector3(width,a.distance_to(b),width)
					thread.quaternion=Quaternion(Vector3.UP,a.direction_to(b))
					break
			elif thread: thread.visible=false
			base.get_node("Crown").rotation.y=run.time*1.2
			base.get_node("Crown").position.y=1.86+.23*sin(run.time*2.4)
			continue
		var body
		if not rendering.has(e.id):
			body=track(e.id,actor(e.kind))
			if e.elite:
				body.ascendant(run.chapter)
				if e.kind!="bishop": body.scale=Vector3.ONE*1.64
			if e.keeper: decal(body,run.WARD[run.chapter],1.69,2.,.090)
		else: body=rendering[e.id]
		body.position=at(e.p)
		body.rotation.y=lerp_angle(body.rotation.y,atan2(-e.dir.x,-e.dir.y),minf(1,dt*17))
		body.pose_dash(clampf(e.dash/maxf(1.,e.dash_len),0.,1.))
		body.animate(dt if e.ice<=0 else 0.,e.walk,e.cast,e.hurt,e.windup)
		body.afflict(e)
		if e.windup>0:
			var key = -e.id
			var radius=run.warning_radius(e)
			var attack=run.special(e)
			seen[key]=true
			var tele=rendering[key] if rendering.has(key) else track(key,decal(self,"warning",radius,1.,.113))
			if attack in ["rush","breath"]:
				var length=e.p.distance_to(e.aim) if attack=="rush" else 10.
				var dir=e.p.direction_to(e.aim)
				tele.position=at(e.p+dir*length*.5,.115)
				tele.rotation.y=atan2(dir.x,dir.y)
				tele.scale=Vector3(1.88 if attack=="breath" else 1.54,1,length*.54)
				tele.material_override.set_shader_parameter("lane",true)
			else:
				tele.material_override.set_shader_parameter("lane",false)
				tele.position=at(e.aim,.12)
				tele.scale=Vector3(radius,1,radius)
			tele.material_override.set_shader_parameter("progress",1.-e.windup/run.windup(e))
	for key in rendering.keys():
		if not seen.has(key):
			rendering[key].queue_free()
			rendering.erase(key)
	update_fx(dt)
