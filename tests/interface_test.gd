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
	game.command("new")
	check(game.screen=="intro","Campaign did not begin")
	game.command("guide")
	game.back()
	check(game.screen=="intro","Lost introduction after controls")
	game.command("play")
	for i in 3: await process_frame
	var session=game.run
	var t=session.time
	check(t>0 and game.stage.hero!=null,"No stage progress")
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
	game.command("options")
	for fps in [30,120,60]:
		game.command("fps/"+str(fps))
		check(Engine.max_fps==fps,"Engine cap mismatch")
	game.command("quiet/toggle")
	check(game.stage.quiet,"Motion setting ignored")
	game.back()
	game.command("home")
	await process_frame
	game.command("new")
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
	game.command("home")
	await process_frame
	print("Interface | six stages, pause, resume, revive, higher tide | %d failures"%errors)
	quit(1 if errors else 0)
