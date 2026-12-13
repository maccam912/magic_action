extends RefCounted

const Atlas = preload("res://game/atlas.gd")
const Book = preload("res://game/grimoire.gd")
const GUARDIANS = ["Keeper of Chains","The Thorn Bride","Cinder Saint","Precentor of Salt","The Empty Knight","The Drowned Bishop"]
const WILD = ["crab","hart","drake","manta","weaver","bishop"]
const WARD = ["lightning","fire","water","ice","earth","void"]
const COUNTERS = {
	"embers":["water","ice","wind"],"web":["fire","wind"],"surge":["earth","ice"],"thorn":["fire","void"]
}
const STATS = {
	# HP, walking speed, reach, damage, windup, interval
	"thrall":[51,2.7,1.8,13,0.62,1.15],
	"hound":[35,4.6,1.65,10,0.4,1.05],
	"cantor":[49,2.0,8.0,12,0.78,1.75],
	"warden":[138,1.85,3.1,24,1.05,1.9],
	"bishop":[1860,2.3,9.0,26,1.15,1.45],
	"seal":[134,0,0,0,0,0],
	"crab":[104,2.95,3.4,18,.88,1.4],
	"hart":[95,3.55,9.1,19,.95,2.1],
	"drake":[112,2.7,8.4,17,1.15,2.15],
	"manta":[86,3.05,9.4,16,.85,1.85],
	"weaver":[95,3.35,8.5,16,.76,2.0],
}
signal effect(style, source, target, element, radius, seconds)
signal words(at, message, element)
signal sound(cue)
signal notice(message)
signal checkpoint
signal discover(location)
signal victory(label)
var visited=[]
var blessings=[]
var pin=-1
var goal_id=-1
var slowed=0.
var stride=0.
var trail=0.
var in_danger=false
var legacy=false

var map
var chapter = 0
var cycle = 0
var level = 1
var xp = 0
var kills = 0
var deaths = 0
var bar = [0,1,2,3]
var gear = [-1,-1,-1]
var loot = {}
var pos = Vector2(0,5)
var home = pos
var facing = Vector2.UP
var moving = false
var hp = 120.0
var shield = 0.0
var haste = 0.0
var hurt = 0.0
var casting = 0.0
var immune = 0.0
var safe = 0.0
var time = 0.0
var blink_cd = 0.0
var bolt_cd = 0.0
var cooldown = []
var foes = []
var fields = []
var jars = []
var missiles = []
var drops = []
var jobs = []
var uid = 0
var won = false
var boss_dead = false
var last_reaction = -1.0
var last_kill = -1.0
var manual = Vector2.INF
var focus = -1
var focus_time = 0.0
var gate_open = false
var room = 0

func _init(index = 0):
	start(index)

func start(index: int):
	chapter = index
	legacy=false
	map = Atlas.new(index)
	for a in [foes,fields,missiles,drops,jobs,jars]: a.clear()
	uid = 0
	won = false
	gate_open = false
	boss_dead = false
	pos = Vector2(0,5)
	home = pos
	facing = Vector2.UP
	hp = max_hp()
	time = 0.0
	safe = 0.0
	focus = -1
	last_reaction = -1.0
	last_kill = -1.0
	room = 0
	visited=[0]
	pin=-1
	goal_id=-1
	trail=0.
	in_danger=false
	refresh()
	var rng = RandomNumberGenerator.new()
	rng.seed = 9204 + chapter*71 + cycle
	# Each region has a native creature, a visiting species and human remnants.
	var visitor=["hound","crab","hart","drake","manta","weaver"][chapter]
	var native=WILD[chapter]
	for i in map.rooms.size():
		var c=map.rooms[i]
		var last=i==map.rooms.size()-1
		var sealed_room=i in map.seals
		var sanctuary=i in map.hidden
		var pack=[]
		if last:
			var e=spawn(native,c+Vector2(0,-2),i)
			e.elite=true
			e.max=[645.,1030.,1550.,2100.,2750.,5140.][chapter]*(1.+.9*cycle)
			e.hp=e.max
			pack=["thrall","cantor"] if chapter<3 else ["hound","hound","cantor"]
		elif i==0:
			pack=[]
		elif sealed_room:
			var seal=spawn("seal",c+Vector2(0,-2),i)
			var keeper=spawn(native if chapter<5 else visitor,c+Vector2(-2,1.8),i)
			keeper.keeper=true
			keeper.max*=1.3
			keeper.hp=keeper.max
			seal.guard=keeper.id
			pack=[visitor,"cantor","thrall"]
			if chapter>1: pack.append("warden")
			if chapter>3: pack.append("hound")
		elif sanctuary:
			pack=["warden",visitor] if chapter<5 else ["weaver","drake"]
		else:
			pack=[[visitor,"hound","hound"],["cantor","thrall","warden"],["thrall",visitor,"cantor"]][(i+chapter)%3]
			if i%3!=0 and chapter<5: pack.append(native)
		var spin=rng.randf_range(0.,TAU)
		for j in pack.size():
			var radius=rng.randf_range(3.4,6.8)
			var loc=c+Vector2.RIGHT.rotated(spin+j*TAU/pack.size())*radius
			spawn(pack[j],loc,i)
		if i:
			var wet=(i+chapter)%2==0
			field(c+Vector2.RIGHT.rotated(spin)*2.3,"water" if wet else "oil",rng.randf_range(2.5,4.3),-1)
			if sealed_room or last:
				field(c+Vector2.LEFT.rotated(spin)*5.5,"oil" if wet else "water",2.45,-1)
				jars.append({"id":next_id(),"p":c+Vector2(-3 if i%2 else 3,4.5),"type":["fire","nature","fire","water","ice","lightning"][chapter],"v":Vector2.ZERO,"travel":0.})
		if i and not last and not sealed_room and not sanctuary:
			drop(c+Vector2(0,1),true,rng.randi_range(0,11))
	# Roaming packs hold sections of trail. Others are deliberately quiet.
	for i in map.paths.size():
		var path=map.paths[i]
		var barrier=map.links[i]
		var first=i==0 and chapter==0
		var count=2 if first or (i+chapter)%3 else 3
		if i%4==3 and not first: continue
		var t=.35 if i%2==0 else .68
		var point=path[roundi((path.size()-1)*t)]
		var dir=path[0].direction_to(path[-1])
		if i==0: point=path[6]
		for j in count:
			var kind=[visitor,"thrall","hound","cantor","warden"][(i+j+chapter)%5]
			if first: kind="crab" if j==1 else "thrall"
			elif j==0 and i%2==0 and chapter<5: kind=native
			var at=point+dir.orthogonal()*(j-1)*1.65
			if not walkable(at,.45): at=point
			if not walkable(at,.45): continue
			var e=spawn(kind,at,barrier[0])
			e.patrol=dir
		if i%3==0: field(point,"water" if chapter!=2 else "oil",2.7,-1)

func refresh():
	slowed=0.
	stride=0.
	manual = Vector2.INF
	focus = -1
	focus_time = 0.
	moving = false
	cooldown.resize(Book.SPELLS.size())
	cooldown.fill(0.0)
	blink_cd = 0.0
	bolt_cd = 0.3
	immune = 1.2
	shield = 0.0
	haste = 0.0
	casting = 0.0
	hurt = 0.0

func next_id():
	uid += 1
	return uid

func spawn(kind: String, p: Vector2, origin: int):
	var health = STATS[kind][0]*(1.0+0.42*chapter)*(1.0+0.88*cycle)
	if kind=="seal": health *= 1.5
	var e = {"id":next_id(),"kind":kind,"p":p,"room":origin,"hp":health,"max":health,
		"dir":Vector2.DOWN,"walk":false,"hurt":0.0,"cd":0.5,"cast":0.0,"windup":0.0,
		"aim":p,"root":0.0,"cold":0.0,"ice":0.0,"wet":0.0,"burn":0.0,"stun":0.0,
		"blind":0.0,"awake":false,"elite":false,"phase":0,"count":0,"tick":0.0,"weak":0.0,
		"base":p,"patrol":Vector2.ZERO,"guard":-1,"keeper":false,"dash":0.,"dash_hit":false,"dash_len":0.}
	foes.append(e)
	return e

func field(p: Vector2, type: String, radius: float, life: float):
	for f in fields:
		if f.type == type and f.p.distance_to(p)<1.5:
			if f.life >= 0: f.life = max(life, f.life) if life>=0 else -1.
			f.r = max(f.r,radius)
			return
	fields.append({"id":next_id(),"p":p,"type":type,"r":radius,"life":life,"tick":0.0})

func drop(p: Vector2, chest: bool, item = -1):
	drops.append({"id":next_id(),"p":p,"item":item if item>=0 else (kills*7+chapter*3+uid)%12,"chest":chest,"rank":level+int(chest)})

func equip(item: int):
	if not loot.has(item): return
	var old = max_hp()
	gear[Book.LOOT[item][1]] = item
	hp = clampf(hp+max_hp()-old,1.0,max_hp())

func collect(d):
	var item = d.item
	var slot = Book.LOOT[item][1]
	var old = max_hp()
	loot[item] = maxi(loot.get(item,0),d.rank)
	var use = gear[slot] < 0 or loot[gear[slot]] < loot[item] or gear[slot]==item
	if use: gear[slot] = item
	hp = minf(max_hp(),hp+max_hp()-old+12)
	sound.emit("loot")
	effect.emit("burst",d.p,d.p,"star",1.5,0.5)
	notice.emit("%s   ·   %s  %d" % [Book.LOOT[item][0],"Equipped" if use else "Stored",loot[item]])

func bonus(slot):
	return Book.scale_for(loot[gear[slot]]) if gear[slot] >= 0 else 0

func max_hp():
	return 120.0 + (level-1)*11 + bonus(1)*1.5 + blessings.size()*6.

func power():
	return (1.0 + (level-1)*0.12)*(1.0+0.01*bonus(0))

func needed():
	return 110 + level*52

func gain(value):
	xp += value
	while xp >= needed():
		xp -= needed()
		level += 1
		hp = max_hp()
		sound.emit("level")
		var names = []
		for spell in Book.SPELLS:
			if spell[2] == level: names.append(spell[0])
		notice.emit("Level %d   ·   "%level + (" & ".join(names) if names else "Strength restored"))
		effect.emit("burst",pos,pos,"star",3.6,0.85)

func walkable(p: Vector2, margin := 0.0):
	return map.walkable(p,margin)

func slide(start_pos, delta, margin = 0.3):
	var dest = start_pos+delta
	if walkable(dest,margin): return dest
	for offset in [Vector2(delta.x,0),Vector2(0,delta.y)]:
		if offset.length_squared()>0 and walkable(start_pos+offset,margin):
			return start_pos+offset
	return start_pos

func subject(p: Vector2, dist = 10.0):
	var best = null
	var score = INF
	for e in foes:
		if e.hp<=0 or e.p.distance_to(pos)>dist: continue
		if e.elite and seals_left(): continue
		if e.id == focus and focus_time>0 and p==pos: return e
		var cost = e.p.distance_squared_to(p)
		if e.guard>=0 and p==pos: cost+=30.
		if cost < score:
			best = e
			score = cost
	return best

func aim(world_point):
	for jar in jars:
		if world_point.distance_to(jar.p)<1.1 and pos.distance_to(jar.p)<11:
			focus = -1
			manual = jar.p
			focus_time = 3.0
			return
	var e = subject(world_point,12)
	if e != null and e.p.distance_to(world_point)<2.5:
		focus = e.id
		focus_time = 4.0
		manual = Vector2.INF
	else:
		focus = -1
		manual = pos + (world_point-pos).limit_length(10.0)
		focus_time = 2.5

func point():
	if focus_time>0 and manual != Vector2.INF: return pos+(manual-pos).limit_length(10.)
	var e = subject(pos,10.8)
	if e != null: return e.p
	for h in map.hazards:
		if not h.off and pos.distance_to(h.p)<6.5: return h.p
	return pos+facing*4.7

func blink(dir: Vector2):
	if blink_cd>0 or hp<=0 or won: return
	var start_pos = pos
	var v = dir.normalized() if dir.length()>.1 else facing
	for step in range(32,0,-1):
		var dest = pos+v*step*0.2
		if walkable(dest,0.3):
			pos = dest
			break
	if pos == start_pos: return
	facing = v
	blink_cd = 1.2 if 11 in gear else 2.4
	immune = 0.48
	sound.emit("blink")
	effect.emit("ray",start_pos,pos,"blink",0.22,0.36)
	effect.emit("burst",pos,pos,"blink",1.4,0.32)
	if 7 in gear: area(start_pos,"void",46,3.6)

func learned(spell:int)->bool:
	if spell<0 or spell>=Book.SPELLS.size(): return false
	if spell>=Book.SPRING_START: return spell-Book.SPRING_START<blessings.size()
	return Book.SPELLS[spell][2]<=level

func slot(index: int, spell: int):
	if not learned(spell): return
	var previous = bar.find(spell)
	if previous>=0: bar[previous] = bar[index]
	bar[index] = spell

func cast(index: int):
	if hp<=0 or won: return
	var id = bar[index]
	if cooldown[id]>0: return
	var school = Book.school(id)
	var dest = point()
	if manual!=Vector2.INF: focus_time=0.0
	cooldown[id] = Book.SPELLS[id][1]
	casting = 0.32
	if pos.distance_to(dest)>0.05: facing = pos.direction_to(dest)
	sound.emit(school)
	effect.emit("ray",pos,dest,school,0.12,0.24)
	for h in map.hazards:
		if h.off or minf(h.p.distance_to(pos),h.p.distance_to(dest))>5.5: continue
		var works = {"briar":["fire","wind"],"flame":["water","ice","wind"],"gap":["earth","ice"]}
		if school in works[h.kind]:
			h.off = true
			effect.emit("burst",h.p,h.p,school,3.3,0.65)
			words.emit(h.p,{"gap":"Bridge","briar":"Cleared","flame":"Doused"}[h.kind],school)
	if 1 in gear and school=="water": heal(max_hp()*0.08)
	if 3 in gear and school=="wind": blink_cd = 0
	if 0 in gear and school=="fire": delay(dest,"fire",26,3.5,0.5)
	if 2 in gear and school=="lightning": delay(dest,"lightning",30,4.0,0.35)
	match id:
		0: area(dest,"fire",45,3.3)
		1: area(dest,"water",16,5.3)
		2: chain(dest)
		3: area(pos,"wind",32,6.2,5.6)
		4: area(dest,"ice",34,4.1)
		5:
			for i in range(1,5):
				delay(pos + facing*2.4*i,"earth",29,2.1,0.07*i)
		6: area(dest,"nature",46,4.1)
		7: area(dest,"void",36,5.2,-4.6)
		8:
			effect.emit("meteor",pos,dest,"fire",4.6,0.72)
			delay(dest,"fire",115,4.6,0.72)
		9:
			for i in 4: delay(pos+facing*(1.5+2.6*i),"water",18,2.5,0.14*i,2.4)
		10,12,22:
			for i in (3 if id==22 else 4):
				delay(dest,school,26 if id!=22 else 42,4.5,i*0.72)
		11:
			haste = 4.2
			missiles.clear()
			area(pos,"wind",24,5.5,2.6)
		13,20:
			shield = max_hp()*(0.42 if id==13 else 0.21)
			if id==20:
				for e in foes:
					if pos.distance_to(e.p)<5: e.wet = 2.0
			area(pos,school,50,5.0)
		14:
			heal(0.22*max_hp())
			field(pos,"heal",3.8,5.0)
			area(pos,"nature",24,4.6)
		15:
			for e in foes:
				if pos.distance_to(e.p)<=6.5:
					heal(0.07*max_hp())
					effect.emit("ray",e.p,pos,"void",0.08,0.45)
			area(pos,"void",48,6.5)
		16,18,21:
			for i in (3 if id==21 else 6):
				var r = 2.6+i*2.1 if id==21 else (4.2 if id==16 else 3.4)
				delay(pos,school,38 if id==21 else 24,r,i*0.65,0,"hunt" if id==18 else "follow")
		17:
			heal(0.17*max_hp())
			missiles.clear()
			area(pos,"water",42,8.6)
		19:
			area(dest,"wind",27,5.6,-4.5)
			delay(dest,"wind",35,4.8,0.68,6)
		23: area(dest,"void",72,6.6,0,true)
		24:
			var count=0
			for e in foes:
				if e.hp<=0. or e.burn<=0. or e.p.distance_squared_to(pos)>196.: continue
				count+=1
				delay(e.p,"fire",36,3.25,count*.12)
				if count==5: break
			area(dest,"fire",64,4.1)
		25: area(dest,"water",51,7.5,-6.4)
		26:
			area(dest,"lightning",52,3.25)
			for f in fields.duplicate():
				if f.p.distance_squared_to(pos)>196.: continue
				if f.type=="surge":
					fields.erase(f)
				elif f.type=="water":
					effect.emit("ray",pos,f.p,"lightning",.10,.32)
					for e in foes:
						if e.p.distance_to(f.p)<f.r: e.wet=2.
					area(f.p,"lightning",42,f.r)
		27:
			var reflected=0
			for shot in missiles.duplicate():
				if shot.p.distance_squared_to(pos)>144.: continue
				missiles.erase(shot)
				if reflected<6: effect.emit("ray",shot.p,dest,"wind",.11,.4)
				reflected+=1
			area(dest,"wind",54+mini(6,reflected)*26,4.6,3.5)
		28:
			for i in 5:
				var p=pos+facing*(i*2.24+1.)
				if walkable(p): field(p,"frost",2.12,4.)
				delay(p,"ice",19,2.18,i*.075)
				delay(p,"ice",23,2.18,.94-i*.07)
		29:
			var count=0
			for e in foes:
				if e.hp>0. and e.p.distance_squared_to(pos)<=49.: count+=1
			shield=maxf(shield,max_hp()*minf(.6,.12*count))
			area(pos,"earth",49,7.,7.8)
		30:
			for f in fields.duplicate():
				if f.type in COUNTERS and f.p.distance_squared_to(pos)<144.:
					fields.erase(f)
					heal(max_hp()*.12)
					field(f.p,"heal",f.r,6.)
					area(f.p,"nature",55,f.r)
			area(dest,"nature",52,4.5)
		31:
			for key in bar:
				if key!=id: cooldown[key]=0.
			blink_cd=0.
			for e in foes:
				if e.p.distance_squared_to(pos)>64.: continue
				e.weak=4.
				if not e.elite:
					e.windup=0.
					e.stun=2.
			area(pos,"void",32,8.)

func delay(p,school,damage,radius,wait,push = 0,mode = ""):
	jobs.append({"p":p,"school":school,"dmg":damage,"r":radius,"wait":wait,"push":push,"mode":mode})

func shatter(jar):
	if not jars.has(jar): return
	jars.erase(jar)
	sound.emit(jar.type)
	effect.emit("burst",jar.p,jar.p,jar.type,2.3,0.36)
	react(jar.p,"Vessel burst",jar.type)
	# Release on the next beat to allow separate vessels to chain in sequence.
	delay(jar.p,jar.type,100,4.8,0.12)
	match jar.type:
		"fire": field(jar.p,"burn",3.4,5.0)
		"water","ice": field(jar.p,"water",4.8,5.0)
		"nature": field(jar.p,"heal",3.8,5.0)

func chain(p):
	for jar in jars.duplicate():
		if jar.p.distance_to(p)<1.6: shatter(jar)
	var hit = []
	var source = pos
	for i in 6:
		var best = null
		var dist = 3.0 if i==0 else 5.0
		for e in foes:
			if e.id in hit or e.hp<=0: continue
			if e.p.distance_to(p)<dist:
				best = e
				dist = e.p.distance_to(p)
		if best == null: break
		hit.append(best.id)
		p = best.p
		effect.emit("ray",source,p,"lightning",0.15,0.45)
		impact(best,"lightning",56-i*3)
		source = p
	if not hit: area(p,"lightning",48,2.2)

func area(p,school,damage,radius,push = 0,execute = false):
	effect.emit("burst",p,p,school,radius,0.52)
	for jar in jars.duplicate():
		var distance = p.distance_to(jar.p)
		if distance > radius: continue
		if push!=0:
			var dir = p.direction_to(jar.p) if distance>0.1 else facing
			jar.v = dir*sign(push)*15.
			jar.travel = minf(distance,absf(push)) if push<0 else absf(push)*1.32
		elif school not in ["water","star"]: shatter(jar)
	var soaked_ground = false
	for f in fields.duplicate():
		if f.p.distance_to(p)>radius+f.r*0.4: continue
		if school in COUNTERS.get(f.type,[]):
			fields.erase(f)
			react(f.p,"Dispelled",school)
			continue
		if f.type == "oil" and school=="fire":
			fields.erase(f)
			field(f.p,"burn",f.r+1,5.0)
			effect.emit("burst",f.p,f.p,"fire",f.r+1,0.55)
			react(f.p,"Flashover","fire")
			for e in foes:
				if f.p.distance_to(e.p)<f.r+1: damage_foe(e,52*power(),"fire")
		elif (school=="fire" and f.type=="water") or (school=="water" and f.type=="burn"):
			fields.erase(f)
			field(f.p,"steam",f.r,4.0)
			soaked_ground = true
		elif school=="ice" and f.type=="water":
			fields.erase(f)
			field(f.p,"frost",f.r,5.0)
	if school=="water" and not soaked_ground: field(p,"water",minf(4.8,radius),7.0)
	for e in foes:
		if e.hp <= 0 or p.distance_to(e.p)>radius: continue
		if execute:
			e.weak = 5.0
			if e.hp/e.max<0.35 and not e.elite: damage_foe(e,e.hp,"void")
		impact(e,school,damage)
		if push != 0 and e.hp>0 and e.kind != "seal" and not e.elite:
			var dir = p.direction_to(e.p)
			if dir == Vector2.ZERO: dir = facing
			var length = push if push>0 else -min(abs(push),p.distance_to(e.p))
			if e.kind in ["warden","crab"]: length *= 0.60
			var start_pos = e.p
			for i in 18:
				var to = e.p+dir*length/18.0
				if not walkable(to,.32):
					var wall = false
					for b in map.blocks:
						if Vector2(b.x,b.z).distance_to(to)<b.y+.32: wall = true
					for h in map.hazards:
						if not h.off and h.kind=="briar" and map.crossing(to,h): wall = true
					damage_foe(e,42*power() if wall else (e.hp+1)*2,"wind")
					react(e.p,"Crush" if wall else "Cast away","wind")
					break
				e.p = to
			e.stun = 0.58
			e.windup = 0
			effect.emit("ray",start_pos,e.p,school,0.08,0.24)

func react(p,label,school):
	if time-last_reaction<0.42: return
	last_reaction = time
	words.emit(p,label,school)

func impact(e,school,amount):
	if e.hp<=0: return
	if e.ice>0 and school in ["earth","wind","fire"]:
		e.ice = 0
		amount += 85
		react(e.p,"Shatter","ice")
		effect.emit("burst",e.p,e.p,"ice",2.9,0.42)
		for other in foes:
			if other.id != e.id and e.p.distance_to(other.p)<3.2: damage_foe(other,38*power(),"ice")
	match school:
		"fire":
			if e.wet>0:
				e.wet = 0
				e.blind = 3.2
				if not e.elite: e.windup = 0
				react(e.p,"Steam","steam")
				field(e.p,"steam",2.5,3.0)
			else: e.burn = 3.0
		"lightning":
			if e.wet>0:
				amount *= 2
				e.stun = 1.35
				if not e.elite: e.windup = 0
				react(e.p,"Conduction","lightning")
		"ice":
			if e.wet>0 or e.cold>0:
				e.ice = 4.4 if 4 in gear else 2.6
				if not e.elite: e.windup = 0
				e.wet = 0
				react(e.p,"Frozen","ice")
			e.cold = 3.0
		"nature": e.root = 4.4 if e.wet>0 else 2.4
		"water":
			e.wet = 5.0
			e.burn = 0
		"earth":
			e.stun = 0.75
			if not e.elite: e.windup = 0
	damage_foe(e, amount*power(), school)

func damage_foe(e,amount,school):
	if e.hp<=0: return
	if not e.elite: e.awake = true
	if e.guard>=0:
		if school==WARD[chapter]:
			react(e.p,"Ward broken",school)
			e.guard=-1
			amount+=45.*power()
			effect.emit("burst",e.p,e.p,school,3.65,.56)
		else: amount*=.24
	if e.kind=="crab" and e.weak<=0 and school not in ["earth","lightning"] and e.wet<=0:
		amount*=.72
	if e.kind=="drake" and e.wet>0: amount*=1.25
	if e.kind=="weaver" and school=="fire": amount*=1.42
	if e.kind=="manta" and school=="ice": amount*=1.55
	if e.elite:
		if seals_left(): return
		if school=="star": amount *= 0.55
		if chapter==2 and e.wet<=0 and school!="water":
			amount *= 0.45
			react(e.p,"Molten armour","fire")
		if chapter==4 and e.weak<=0 and school not in ["earth","void"] and e.ice<=0:
			amount *= 0.5
			react(e.p,"Glass armour","ice")
	e.hp -= amount*(1.4 if e.weak>0 else 1.0)
	e.hurt = 0.14
	if e.hp>0: return
	effect.emit("burst",e.p,e.p,school,1.8,0.35)
	if time-last_kill>0.14: sound.emit("kill")
	last_kill = time
	if e.keeper:
		for seal in foes:
			if seal.guard==e.id:
				seal.guard=-1
				react(seal.p,"Ward broken","star")
	if e.kind=="seal":
		goal_id=-1
		if e.room not in visited: visited.append(e.room)
		home = e.p
		drop(e.p,false)
		hp = max_hp()
		gain(36)
		checkpoint.emit()
		return
	kills += 1
	if e.elite:
		boss_dead = true
		victory.emit(GUARDIANS[chapter])
		sound.emit("win")
		missiles.clear()
		drop(e.p,true)
	elif kills%9==0 or e.keeper: drop(e.p,false)
	if 6 in gear: heal(max_hp()*0.05)
	gain(36 if e.elite else 23 if e.kind in WILD or e.kind=="warden" else 13)

func heal(amount):
	hp = minf(hp+amount,max_hp())

func damage(amount):
	if immune>0 or hp<=0: return
	amount *= (1.0+0.13*chapter+0.35*cycle)*(0.8 if 5 in gear else 1.0)
	hp = maxf(0,hp-maxf(0.0,amount-shield))
	shield = maxf(0,shield-amount)
	hurt = 0.14
	immune = 0.38
	safe = 0
	sound.emit("hurt")
	if 10 in gear: area(pos,"nature",22,3)

func revive():
	deaths += 1
	pos = home
	hp = max_hp()
	refresh()
	immune = 2.8
	missiles.clear()
	for e in foes:
		e.windup = 0
		e.cd = 1.0
		e.dash=0.

func seals_left():
	var found = []
	for e in foes:
		if e.kind == "seal" and e.hp>0: found.append(e.room)
	return found

func objective():
	var left = seals_left()
	if left:
		return Atlas.DISTRICTS[chapter][2] + "   %d / %d" % [map.seals.size()-left.size(),map.seals.size()]
	if not boss_dead: return "Defeat " + GUARDIANS[chapter]
	return "Enter the golden arch"

func destination():
	if pin>=0: return map.rooms[pin]
	var goals=seals_left()
	if goals:
		if goal_id not in goals:
			goal_id=goals[0]
			for goal in goals:
				if pos.distance_squared_to(map.rooms[goal])<pos.distance_squared_to(map.rooms[goal_id]):
					goal_id=goal
		return map.rooms[goal_id]+Vector2(0,-2)
	if not boss_dead:
		for e in foes:
			if e.elite: return e.p
	return map.exit_pos

func guide():
	return map.waypoint(pos,destination())

func shrine_key(index:int)->int:
	return chapter*100+index

func explored(index:int)->bool:
	return shrine_key(index) in blessings

func can_travel(index:int)->bool:
	if in_danger or missiles or index not in visited: return false
	for e in foes:
		if e.kind!="seal" and e.hp>0 and e.p.distance_squared_to(pos)<144.: return false
	return index==0 or explored(index) or (index in map.seals and index not in seals_left())

func travel(index:int):
	if not can_travel(index): return
	pos=map.rooms[index]
	room=index
	home=pos
	hp=max_hp()
	missiles.clear()
	jobs.clear()
	refresh()
	pin=-1
	sound.emit("blink")
	discover.emit(map.names[index])

func _explore(dt):
	room=map.nearest_room(pos)
	if pin>=0 and pos.distance_to(map.rooms[pin])<(2.2 if pin in map.hidden else 4.): pin=-1
	var distance=pos.distance_to(map.rooms[room])
	if distance<11. and room not in visited:
		visited.append(room)
		discover.emit(map.names[room])
	if distance<2.4 and room in map.hidden and not explored(room):
		blessings.append(shrine_key(room))
		home=map.rooms[room]
		hp=max_hp()
		shield=max_hp()*.4
		effect.emit("burst",home,home,"heal",5.,.8)
		sound.emit("level")
		drop(home,true,(chapter*3+room)%12)
		gain(65)
		var reward=Book.SPRING_START+blessings.size()-1
		notice.emit(("Learned "+Book.SPELLS[reward][0] if reward<Book.SPELLS.size() else "Spring awakened")+"   ·   +6 max health")
		checkpoint.emit()
	in_danger=false
	for e in foes:
		if e.hp>0. and e.kind!="seal" and pos.distance_squared_to(e.p)<144. and (not e.elite or not seals_left()):
			in_danger=true
			break
	trail=move_toward(trail,0. if in_danger or casting>0. else 1.,dt*1.65)
	if moving:
		stride-=dt
		if stride<=0:
			sound.emit("stride")
			stride=.305-trail*.061

func step(dt: float, direction: Vector2, auto = true):
	if hp<=0 or won: return
	time += dt
	safe += dt
	casting = maxf(0,casting-dt)
	hurt = maxf(0,hurt-dt)
	immune -= dt
	focus_time -= dt
	haste -= dt
	blink_cd -= dt
	bolt_cd -= dt*(1.8 if haste>0 else 1.0)
	for i in cooldown.size():
		cooldown[i] = maxf(0,cooldown[i]-dt*(1.0+bonus(2)*0.01)*(1.17 if 9 in gear else 1.0))
	moving = direction.length() > 0.1
	slowed=maxf(0.,slowed-dt)
	_explore(dt)
	if moving:
		pos = slide(pos,direction.limit_length(1.0)*dt*(.5 if slowed>0 else 1.)*(9.2 if haste>0 else 6.35+2.3*trail))
		if casting<0.15: facing = direction.normalized()
	if safe>4.5: heal(dt*max_hp()*0.07)
	if auto and bolt_cd<=0:
		var target = subject(pos,8.2)
		if target != null:
			bolt_cd = 0.64
			casting = 0.24
			if target.p!=pos: facing = pos.direction_to(target.p)
			sound.emit("star")
			effect.emit("ray",pos,target.p,"star",0.066,0.20)
			if 8 in gear: area(target.p,"star",13,1.8)
			else: damage_foe(target,13*power(),"star")
	for h in map.hazards:
		if h.kind=="flame" and not h.off and map.crossing(pos,h): damage(24)
	for job in jobs.duplicate():
		job.wait -= dt
		if job.wait>0: continue
		if job.mode=="follow": job.p=pos
		if job.mode=="hunt":
			var e = subject(pos,10)
			job.p=e.p if e!=null else pos
			effect.emit("ray",pos,job.p,"lightning",0.13,0.3)
		area(job.p,job.school,job.dmg,job.r,job.push)
		jobs.erase(job)
	for f in fields.duplicate():
		if f.life >= 0:
			f.life -= dt
			if f.life<=0:
				fields.erase(f)
				continue
		if pos.distance_to(f.p)>17: continue
		f.tick -= dt
		if f.tick>0: continue
		f.tick = 0.45
		if pos.distance_to(f.p)<f.r:
			match f.type:
				"heal": heal(max_hp()*.03)
				"web": slowed=.86
				"surge": damage(10)
				"thorn","embers": damage(7)
		if f.type in COUNTERS: continue
		for e in foes:
			if e.hp<=0 or f.p.distance_to(e.p)>f.r: continue
			match f.type:
				"water": e.wet = 3.2
				"steam": e.blind = 0.8
				"burn": e.burn = 1.5
				"heal": e.root = 0.72
				"frost": e.cold = 1.2
	for e in foes:
		if e.hp>0 and (e.awake or pos.distance_to(e.p)<23 or e.burn>0):
			act(e,dt)
	foes = foes.filter(func(e): return e.hp>0)
	for jar in jars.duplicate():
		if jar.travel<=0: continue
		var delta = (jar.v*dt).limit_length(jar.travel)
		if walkable(jar.p+delta): jar.p += delta
		else: jar.travel=0.
		jar.travel -= delta.length()
		for e in foes:
			if e.p.distance_to(jar.p)<1.1: jar.travel=0.
		if jar.travel<=0.01: shatter(jar)
	for shot in missiles.duplicate():
		shot.p += shot.v*dt
		shot.life -= dt
		for jar in jars.duplicate():
			if jar.p.distance_to(shot.p)<0.71:
				shatter(jar)
				shot.life = 0
				break
		if shot.life<=0:
			missiles.erase(shot)
			continue
		if shot.p.distance_to(pos)<0.65:
			damage(shot.dmg)
			shot.life = 0
		for b in map.blocks:
			if shot.p.distance_to(Vector2(b.x,b.z))<b.y: shot.life=0
		if shot.life<=0: missiles.erase(shot)
	for d in drops.duplicate():
		if pos.distance_to(d.p)<2.35:
			collect(d)
			drops.erase(d)
	if not gate_open and not seals_left() and boss_dead:
		gate_open = true
		sound.emit("bell")
		notice.emit("The way is open")
	if gate_open and map.exit_pos.distance_to(pos)<2.0 and hp>0:
		won = true
		sound.emit("win")

func act(e,dt):
	e.walk = false
	for timer in ["hurt","cd","cast","cold","burn","ice","wet","root","stun","blind","weak","tick"]:
		e[timer] = maxf(0,e[timer]-dt)
	if e.burn>0 and e.tick<=0:
		e.tick = 0.45
		damage_foe(e,6*power(),"fire")
	if e.kind=="seal" or e.hp<=0: return
	var dist = e.p.distance_to(pos)
	if dist>22.0:
		e.awake=false
		e.windup=0.
		e.dash=0.
		return
	if e.dash>0.:
		if e.root>0. or e.stun>0. or e.ice>0.:
			e.dash=0.
			e.weak=3.2
			react(e.p,"Interrupted","nature")
			return
		var advance=minf(e.dash,dt*17.)
		var dest=e.p+e.dir*advance
		if not walkable(dest,.4):
			e.dash=0.
			e.weak=3.2
			e.stun=1.2
			damage_foe(e,40.*power(),"earth")
			effect.emit("burst",e.p,e.p,"earth",2.5,.38)
			return
		e.dash-=advance
		e.walk=true
		e.p=dest
		if not e.dash_hit and e.p.distance_to(pos)<1.5:
			damage(STATS[e.kind][3])
			e.dash_hit=true
		return
	if not e.awake and dist>10.5:
		if e.kind!="seal" and not e.elite and e.ice<=0. and e.root<=0.:
			var dest=e.base
			if e.patrol!=Vector2.ZERO:
				dest+=e.patrol*sin(time*.55+e.id)*3.4
			else: dest+=Vector2.RIGHT.rotated(time*.55+e.id)*1.05
			e.dir=e.p.direction_to(dest)
			var next=e.p.move_toward(dest,dt*(1.65 if e.patrol!=Vector2.ZERO else .7))
			if walkable(next,.32):
				e.walk=e.p.distance_to(next)>.001
				e.p=next
		return
	var boss = e.elite
	if boss and seals_left(): return
	if not e.awake and boss:
		sound.emit("bell")
		if chapter==2: notice.emit("Water cools molten armour")
		if chapter==4: notice.emit("Stone, frost or void can pierce glass")
	e.awake = true
	var stats = STATS[e.kind]
	if boss:
		if chapter==5 and e.hp/e.max < (0.7 - 0.36*e.phase) and e.phase<2:
			e.phase += 1
			sound.emit("bell")
			notice.emit(["","The choir answers","The final toll"][e.phase])
			for side in [-1,1]:
				spawn("cantor" if e.phase==1 else "hound",map.rooms.back()+Vector2(4*side,3),e.room)
		if chapter<5 and e.hp/e.max<0.5 and e.phase==0:
			e.phase = 1
			sound.emit("bell")
			if chapter==1 or chapter==3:
				for side in [-1,1]: spawn("hound",map.rooms.back()+Vector2(4*side,1),e.room)
		for t in ["ice","stun","blind","root"]: e[t] = minf(e[t],0.20)
		# Guardians cannot be kept in permanent hit stun by repeated status pulses.
		if e.windup>0 or e.cd<=0:
			e.ice = 0.
			e.stun = 0.
			e.blind = 0.
	if e.ice>0 or e.stun>0 or e.blind>0:
		e.windup = 0
		return
	if e.windup>0:
		e.windup -= dt
		if e.windup<=0:
			e.cd=(1.35 if boss else stats[5])-e.phase*.2
			e.cast=.32
			_release_attack(e)
		return
	var dir=e.p.direction_to(pos)
	if dir.length()>0: e.dir=dir
	if dist<=(10.3 if boss else stats[2]) and e.cd<=0:
		e.count+=1
		e.windup=windup(e)
		e.aim=pos
		match special(e):
			"slam","ring": e.aim=e.p
			"claw": e.aim=e.p+dir*1.35
			"rush": e.aim=e.p+dir*clampf(dist+2.,4.5,12.)
		if e.kind in WILD and e.kind!="bishop": sound.emit(e.kind)
		else: sound.emit("enemy")
		return
	if e.root>0: return
	var ranged=e.kind in ["cantor","manta","weaver","drake"]
	if dist<(3.1 if ranged else .85):
		if not ranged: return
		dir=-dir
	elif dist<stats[2]*.76:
		if ranged: dir=dir.orthogonal()*(.62 if e.id%2 else -.62)
		else: return
	var delta=stats[1]*dt*(.45 if e.cold>0 else 1.)
	var steer = Vector2.ZERO
	for other in foes:
		if other.id!=e.id and e.p.distance_squared_to(other.p)<1.5:
			steer += other.p.direction_to(e.p)*0.68
	var path = (dir + steer).normalized()
	var next = slide(e.p,path*delta,0.32)
	if next == e.p:
		for angle in [0.65,-0.65,1.25,-1.25,1.58]:
			var offset = path.rotated(angle)*delta
			if walkable(e.p+offset,0.32):
				next = e.p+offset
				break
	e.walk = next!=e.p
	e.p = next

func windup(e):
	return (1.12-e.phase*.125) if e.elite else STATS[e.kind][4]

func special(e):
	if not e.elite:
		return {"crab":"slam","warden":"slam","hart":"rush","drake":"breath","manta":"storm","weaver":"web","cantor":"bolt"}.get(e.kind,"claw")
	var patterns=[
		["strike","rush","ring","slam"],
		["rush","roots","fan","rush"],
		["breath","ring","strike","breath"],
		["storm","fan","ring","storm"],
		["web","rush","strike","fan"],
		["ring","strike","fan","storm","roots"]]
	var pattern=patterns[chapter]
	return pattern[(e.count-1)%pattern.size()]

func warning_radius(e):
	match special(e):
		"rush": return 1.48
		"bolt","fan": return 1.0
		"claw": return 1.55
		"slam": return 4.2 if e.elite else 3.25
		"web","storm": return 3.7 if e.elite else 2.6
		"ring": return 2.6
		_: return 3.2

func _release_attack(e):
	var radius=warning_radius(e)
	var amount=STATS[e.kind][3]+(4 if e.elite else 0)
	var dir=e.p.direction_to(e.aim)
	if dir==Vector2.ZERO: dir=e.dir
	match special(e):
		"rush":
			e.dash_len=e.p.distance_to(e.aim)
			e.dir=dir
			e.dash=e.dash_len
			e.dash_hit=false
		"ring":
			var count=8+chapter+3*e.phase
			for i in count:
				shoot(e.p,Vector2.RIGHT.rotated(TAU*i/count+e.count*.25),amount*.8)
		"fan","bolt":
			var width=(2+e.phase) if e.elite else 0
			for i in range(-width,width+1):
				shoot(e.p,dir.rotated(.21*i),amount)
		"breath":
			for i in range(1,5):
				var center=e.p+dir*2.4*i
				effect.emit("burst",center,center,"fire",1.8,.5)
				if walkable(center): field(center,"embers",1.8,3.3)
			if Geometry2D.get_closest_point_to_segment(pos,e.p,e.p+dir*10.).distance_to(pos)<1.8: damage(amount)
		"web","storm","roots":
			var type={"web":"web","storm":"surge","roots":"thorn"}[special(e)]
			effect.emit("burst",e.aim,e.aim,type,radius,.5)
			field(e.aim,type,radius,4.5)
			if e.aim.distance_to(pos)<radius:
				damage(amount)
				if type=="web": slowed=1.25
			if type=="surge":
				for f in fields.duplicate():
					if f.type=="water" and f.p.distance_to(e.aim)<radius+f.r:
						field(f.p,"surge",f.r,2.5)
		_:
			effect.emit("burst",e.aim,e.aim,"warning",radius,.37)
			if pos.distance_to(e.aim)<radius: damage(amount)
			if e.elite and e.phase>0:
				for i in 5: shoot(e.aim,Vector2.RIGHT.rotated(i*TAU/5),13)

func shoot(p,dir,amount):
	missiles.append({"id":next_id(),"p":p,"v":dir*6.7,"life":2.7,"dmg":amount})

# Only plain variants are restored. No objects, scripts or executable resources.
const SAVED = ["chapter","cycle","level","xp","kills","deaths","bar","gear","loot","pos","home","facing",
	"hp","shield","haste","time","blink_cd","cooldown","foes","fields","drops","jobs","uid","won","boss_dead","gate_open"]
func state() -> Dictionary:
	var data = {"schema":2,"hazards":map.hazards,"jars":jars,"visited":visited,"blessings":blessings,"pin":pin,"slowed":slowed}
	for key in SAVED: data[key] = get(key)
	return data.duplicate(true)

func restore(data):
	# Earlier saves have rectangular maps. Keep the build, district, kills and
	# broken seals, then place the player on safe land in the new landscape.
	if data.schema==1:
		blessings=[]
		for key in ["cycle","level","xp","kills","deaths","bar","gear","loot","won","boss_dead","gate_open"]:
			set(key,data[key])
		start(data.chapter)
		legacy=true
		won=data.won
		boss_dead=data.boss_dead
		gate_open=data.gate_open
		var old_seals=[2,3,3,3,4,2][chapter]
		var cleared=old_seals-data.foes.filter(func(e): return e.kind=="seal" and e.hp>0).size()
		if boss_dead: cleared=map.seals.size()
		for e in foes.duplicate():
			if e.kind=="seal" and cleared>0:
				cleared-=1
				visited.append(e.room)
				home=e.p
				foes.erase(e)
			if e.elite and boss_dead: foes.erase(e)
		if boss_dead: home=map.rooms.back()
		pos=home
		room=map.nearest_room(pos)
		return
	start(data.chapter)
	visited=data.visited
	blessings=data.blessings
	pin=data.pin
	slowed=data.slowed
	for key in SAVED: set(key,data[key])
	jars = data.get("jars",[])
	for i in map.hazards.size():
		map.hazards[i].off = data.hazards[i].off
	room = map.nearest_room(pos)
