extends SceneTree
# Run with godot --script tools/gallery.gd -- --test
var app
func _initialize():
	go.call_deferred()

func capture(label):
	app.ui.age=1.
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/"+label+".png")

func go():
	if not "--test" in OS.get_cmdline_user_args():
		quit(1)
		return
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	await capture("title")
	app.command("new")
	await capture("intro")
	app.command("guide")
	await capture("guide")
	app.command("back")
	app.command("play")
	await capture("play")
	app.command("book")
	await capture("book")
	app.command("back")
	app.command("pause")
	await capture("pause")
	app.command("options")
	await capture("options")
	app.command("back")
	app.touch=true
	app.command("play")
	var run=app.run
	run.pos = Vector2(0,-22)
	app.stage.eye=run.pos
	run.time=20
	await capture("touch")
	run.cast(1)
	run.cast(2)
	await capture("spell")
	app.command("book")
	app.command("loot")
	await capture("empty")
	for j in 12: run.collect({"item":j,"rank":j+1,"p":run.pos})
	app.command("loot")
	await capture("loot")
	app.command("back")
	run.start(5)
	run.pos=Vector2(0,-80)
	run.foes=run.foes.filter(func(e): return e.kind!="seal")
	app.load_stage()
	app.ui.age=1.
	await capture("bishop")
	run.won=true
	await capture("end")
	app.command("home")
	await capture("saved")
	quit()
