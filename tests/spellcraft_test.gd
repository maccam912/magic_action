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
	game.slot(2,24)
	expect(game.bar==[0,1,2,3],"Missing spring unlock check")
	game.blessings=range(8)
	for id in Run.Book.SPELLS.size():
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
	_test_knockback(game)
	game.start(0)
	# A pin on the far jetty requires a detour around open water.
	game.pin=game.map.hidden.back()
	var next=game.guide()
	expect(next!=game.destination() and next!=game.pos,"Guide ignored the headland")
	for step in 20:
		expect(game.walkable(game.pos.lerp(next,(step+1)/20.),.3),"Arrow leads off the trail")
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

func _test_knockback(game):
	game.foes.clear()
	game.fields.clear()
	# Approach an actual solid prop from its clearing, then force a collision.
	var rock=game.map.blocks.front()
	var center=Vector2(rock.x,rock.z)
	var inward=center.direction_to(game.map.rooms[game.map.nearest_room(center)])
	var start=center+inward*(rock.y+1.8)
	expect(game.walkable(start,.32) and not game.walkable(center),"Missing solid prop")
	var e=game.spawn("warden",start,0)
	game.area(start+inward,"wind",1,4,5.6)
	expect(e.hp>0 and e.hp<100 and game.walkable(e.p,.32),"Crush must hurt but stop at the rock")
	# Find the southern shoreline, independent of the shape of the coast.
	var edge=game.map.rooms.front()
	while game.map.contains(edge):
		edge+=Vector2.DOWN*.25
	start=edge+Vector2.UP*1.5
	expect(game.walkable(start,.32),"Missing ledge for knockback")
	e=game.spawn("warden",start,0)
	game.area(start+Vector2.UP,"wind",1,4,5.6)
	expect(e.hp<=0,"Gale must push foes over the edge")
