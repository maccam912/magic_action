extends SceneTree

const Run = preload("res://game/run.gd")
var failures = 0
var checks = 0

func expect(value, message):
	checks+=1
	if not value:
		failures += 1
		push_error(message)

func _initialize():
	var game = Run.new()
	game.slot(2,18)
	expect(game.bar==[0,1,2,3],"Locked spell bound early")
	for id in 24:
		game.level=10
		game.start(1)
		game.slot(0,id)
		game.cast(0)
		var initial=game.cooldown[id]
		expect(initial>0 and game.bar[0]==id,"Spell failed to cast %s"%id)
		game.slot(1,id)
		game.cast(1)
		expect(game.cooldown[id]==initial and game.bar.count(id)==1,"Slot swap escaped recharge")
		for i in 104: game.step(1./30.,Vector2.ZERO,false)
		expect(game.jobs.is_empty(),"Spell left an unfinished pulse %s"%id)
		expect(game.pos.is_finite() and game.hp<=game.max_hp(),"Invalid caster state")
	game = Run.new()
	game.foes.clear()
	game.fields.clear()
	game.jars.clear()
	game.pos=Vector2.ZERO
	var e=game.spawn("warden",Vector2(0,-1),0)
	game.cast(1)
	expect(e.wet>0,"Rain missed")
	game.cast(2)
	expect(e.hp==10. and e.stun>0,"Wet chain lightning should double")
	game.impact(e,"ice",1)
	expect(e.ice>0,"Wet freeze failed")
	game.impact(e,"wind",1)
	expect(e.hp<=0,"Shatter failed")
	game.foes.clear()
	game.fields.clear()
	var p = Vector2(-2,0)
	e=game.spawn("warden",p,0)
	game.field(p,"oil",3.,-1.)
	game.area(p,"fire",1,1)
	expect(e.hp<90 and game.fields[0].type=="burn","Ignition failed")
	game.area(p,"water",1,1)
	expect(game.fields.any(func(f): return f.type=="steam"),"Water should douse fire")
	game.foes.clear()
	e=game.spawn("warden",Vector2(6,3.5),0)
	game.area(Vector2(6,1),"wind",1,4,5.6)
	expect(e.hp<100 and game.walkable(e.p,.32),"Crushed enemy trapped inside pillar")
	game.foes.clear()
	e=game.spawn("warden",Vector2(10,0),0)
	game.area(Vector2(7,0),"wind",1,4,5.6)
	expect(e.hp<=0,"Gale must push foes over the edge")
	game.start(0)
	game.pos = Vector2(-10,-9)
	expect(game.guide().y>=-9,"Arrow leads off a corner over water")
	for i in 6:
		game.start(i)
		for h in game.map.hazards:
			game.pos=h.p-h.dir*2.7
			game.refresh()
			var spell = {"gap":4,"flame":1,"briar":0}[h.kind]
			game.slot(0,spell)
			game.cast(0)
			expect(h.off and game.walkable(h.p),"Blocked crossing in %d"%i)
		var restored = Run.new()
		restored.restore(bytes_to_var(var_to_bytes(game.state())))
		expect(restored.map.hazards==game.map.hazards and restored.foes==game.foes,"District snapshot did not round trip")
	game.start(3)
	var jar = game.jars.front()
	game.pos=jar.p+Vector2(0,1)
	game.area(game.pos,"wind",1,3.,4)
	expect(jar.v.length()>0,"Wind ignored a vessel")
	for frame in 24: game.step(1./30.,Vector2.ZERO,false)
	expect(not game.jars.has(jar),"Thrown vessel never broke")
	for item in 12:
		game.collect({"p":game.pos,"rank":item+1,"item":item})
		game.equip(item)
		expect(game.gear[Run.Book.LOOT[item][1]]==item,"Relic equip failed")
	game.level=10
	game.slot(0,10)
	game.cast(0)
	var data = bytes_to_var(var_to_bytes(game.state()))
	game.hp=0
	game.aim(Vector2.ZERO)
	game.revive()
	expect(game.hp==game.max_hp() and game.pos==game.home and game.focus_time<=0,"Invalid revive")
	game.restore(data)
	expect(game.state()==data and not game.jobs.is_empty(),"Reload lost progression or pending spell")
	print("Spellcraft | %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)
