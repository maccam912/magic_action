extends SceneTree
## Isolate the positional mechanics of each spring spell from the starter bar.
const Run = preload("res://game/run.gd")
var failures = 0
var game = Run.new()
var target

func check(ok, message):
	if not ok:
		failures+=1
		push_error(message)

func prepare(spell):
	for objects in [game.foes,game.fields,game.missiles,game.jobs]: objects.clear()
	game.refresh()
	game.pos=Vector2.ZERO
	game.hp=game.max_hp()
	target=game.spawn("warden",Vector2(0,-4),0)
	game.slot(0,spell)
	check(game.bar[0]==spell,"Spring spell not learned")

func _initialize():
	for i in 8:
		check(not game.learned(24+i),"New spell learned without a spring")
		game.blessings.append(i*100+1)
		check(game.learned(24+i),"Spring reward missed")
	prepare(24)
	target.burn=1.
	game.cast(0)
	check(game.jobs.size()==1 and game.jobs[0].p==target.p,"Wildfire did not spread")
	prepare(25)
	var follower=game.spawn("warden",Vector2(1,-4),0)
	game.cast(0)
	check(follower.wet>0 and follower.p.distance_to(target.p)<.5,"Riptide missed")
	prepare(26)
	var other=game.spawn("warden",Vector2(5,1),0)
	game.field(other.p,"water",2.,-1.)
	game.field(other.p,"surge",2.,1.)
	game.cast(0)
	check(game.fields.size()==1 and other.stun>0 and other.hp<60,"Ley Storm missed the pool")
	prepare(27)
	for i in 3: game.shoot(Vector2(3,i),Vector2.LEFT,10)
	game.cast(0)
	check(game.missiles.is_empty() and target.hp<10,"Reversal failed to turn shots")
	prepare(28)
	game.cast(0)
	for i in 33: game.step(1./30.,Vector2.ZERO,false)
	check(target.ice>0. and game.fields[0].type=="frost","Ice Road did not freeze on return")
	prepare(29)
	game.cast(0)
	check(game.shield>0. and target.p.y< -6.,"Bulwark failed to repel the crowd")
	prepare(30)
	game.hp=30.
	game.field(game.pos,"web",2.,4.)
	game.cast(0)
	check(game.hp>30. and game.fields.front().type=="heal","Reclaim left an active web")
	prepare(31)
	target.windup=.6
	game.blink_cd=1.
	game.cooldown[1]=4.
	game.cast(0)
	check(game.blink_cd==0. and game.cooldown[1]==0. and game.cooldown[31]>0.,"Time refund missed or unlimited")
	check(target.stun>0 and target.windup==0. and target.weak>0,"Time failed to interrupt")
	print("Spring spells | 8 spells | %d failures"%failures)
	quit(1 if failures else 0)
