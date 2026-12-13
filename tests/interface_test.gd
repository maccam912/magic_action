extends SceneTree

var errors = 0

func _initialize():
	go.call_deferred()

func check(ok, message):
	if not ok:
		errors += 1
		push_error(message)

func go():
	var game = load("res://main.tscn").instantiate()
	game.practice = true
	root.add_child(game)
	game.touch=true
	game.activate("new")
	check(game.screen=="loading","No transition before terrain build")
	for i in 3: await process_frame
	check(game.screen=="intro","Campaign did not begin")
	game.command("guide")
	game.back()
	check(game.screen=="intro","Lost introduction after controls")
	game.command("play")
	for i in 3: await process_frame
	var session=game.run
	var t=session.time
	check(t>0 and game.stage.hero!=null,"No stage progress")
	check(game.stage.perspective>.9,"A patrol blocked the starting view")
	var ground=session.pos+Vector2(1,-2)
	var screen=game.stage.camera.unproject_position(game.stage.at(ground))
	check(game.project_point(screen).distance_to(ground)<.2,"Camera missed the terrain")
	game.command("map")
	game.command("site/"+str(session.map.hidden.front()))
	for i in 2: await process_frame
	check(game.screen=="map" and session.time==t,"Map did not pause play")
	game.command("pin")
	check(game.screen=="play" and session.pin==session.map.hidden.front(),"Pin failed")
	game.command("map")
	check(game.selected_place==session.pin,"Lost pin on return to chart")
	game.command("site/0")
	game.command("travel")
	check(game.screen=="play" and session.pin==-1 and session.pos==session.map.rooms.front(),"Travel failed")
	game.command("view")
	check(game.stage.view_mode==1,"Camera shortcut failed")
	game.command("book")
	game.command("spell/4")
	game.command("slot/0")
	for i in 2: await process_frame
	check(session.time==t and session.bar[0]==4,"Binding did not pause")
	game.back()
	game.command("cast0")
	game.command("blink")
	check(session.cooldown[4]>0 and session.blink_cd>0,"Tap commands ignored")
	game.command("pause")
	game.command("map")
	game.back()
	check(game.screen=="pause","Map lost pause menu")
	game.command("options")
	for fps in [30,120,60]:
		game.command("fps/"+str(fps))
		check(Engine.max_fps==fps,"Engine cap mismatch")
	game.command("quiet/toggle")
	check(game.stage.quiet,"Motion setting ignored")
	game.back()
	game.command("home")
	await process_frame
	game.activate("new")
	check(game.screen=="confirm","Existing journey lacks confirmation")
	game.back()
	game.command("resume")
	check(game.run.bar[0]==4 and game.run.pos==session.pos,"Resume lost spell or position")
	game.run.hp=0
	for i in 2: await process_frame
	check(game.screen=="dead","Death menu missing")
	game.command("revive")
	check(game.run.hp>0 and game.screen=="play","Revive failed")
	for chapter in 6:
		check(game.run.chapter==chapter,"Wrong district index")
		game.run.won=true
		for i in 2: await process_frame
		check(game.screen=="win","End of district missing")
		game.command("next")
		game.command("play")
		await process_frame
	check(game.run.chapter==0 and game.run.cycle==1 and game.run.bar[0]==4,"Higher tide lost build")
	var old=game.run.state()
	old.schema=1
	old.cooldown.resize(24)
	old.level=7
	old.loot={1:3}
	old.gear=[1,-1,-1]
	old.pos=Vector2(7,-22)
	old.foes=old.foes.filter(func(e): return e.kind!="seal" or e.room==1)
	for k in ["visited","pin","blessings","slowed"]: old.erase(k)
	check(game.valid(old),"Original save rejected")
	var migrated=game.Session.new()
	migrated.restore(old)
	check(migrated.level==7 and migrated.gear==old.gear and migrated.loot==old.loot and migrated.bar==old.bar,"Lost old build")
	check(migrated.seals_left().size()==1 and migrated.pos==migrated.home and migrated.walkable(migrated.pos),"Lost original seal progress")
	check(game.valid(migrated.state()),"Upgraded save rejected")
	game.command("home")
	await process_frame
	print("Interface | six stages, pause, resume, revive, higher tide | %d failures"%errors)
	quit(1 if errors else 0)
