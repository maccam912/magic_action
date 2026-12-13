extends Node

const Session = preload("res://game/run.gd")
const Stage = preload("res://game/stage.gd")
const Display = preload("res://game/hud.gd")
const Sound = preload("res://game/sound.gd")
const SAVE = "user://tide.dat"
const PREFS = "user://options.cfg"
var run
var stage
var sound
var ui
var screen = "title"
var previous = "title"
var opts = {"fps":60,"volume":75,"quiet":false,"scale":1.0,"auto":true,"zoom":1.0,"counter":false,"view":0}
var saved = {}
var touch = false
var stick_id = -1
var origin = Vector2.ZERO
var stick = Vector2.ZERO
var holds = {}
var moving_to = Vector2.INF
var book_tab = 0
var selected = 0
var selected_place = 0
var relic = -1
var save_time = 0.0
var stick_time = 0
var dragged = false
var practice = false
var active = false
var loading_chapter = 0

func _ready():
	touch = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if OS.has_feature("mobile"): opts.scale = .82
	practice = practice or "--test" in OS.get_cmdline_user_args()
	sound = Sound.new()
	add_child(sound)
	sound.start()
	var config = ConfigFile.new()
	if not practice and config.load(PREFS)==OK:
		for key in opts: opts[key]=config.get_value("game",key,opts[key])
	apply_settings()
	if not practice:
		for path in [SAVE,SAVE+".bak"]:
			if not FileAccess.file_exists(path): continue
			var file = FileAccess.open(path,FileAccess.READ)
			if not file or file.get_length()<4: continue
			var state = file.get_var()
			if valid(state):
				saved=state
				break
	var layer = CanvasLayer.new()
	add_child(layer)
	ui = Display.new()
	ui.app = self
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	active = true

func valid(state):
	if not state is Dictionary or state.get("schema",0) not in [1,2] or not state.has("hazards"): return false
	for key in Session.SAVED:
		if not state.has(key): return false
	if state.chapter not in range(6) or state.bar.size()!=4: return false
	var count=24 if state.schema==1 else Session.Book.SPELLS.size()
	if state.cooldown.size()!=count: return false
	for spell in state.bar:
		if spell not in range(count): return false
	if state.schema==2:
		for key in ["visited","blessings","pin","slowed"]:
			if not state.has(key): return false
		var plan = Session.Atlas.PLANS[state.chapter]
		if state.pin not in range(-1,plan[0].size()): return false
		if state.hazards.size()!=plan[1].filter(func(link): return link.size()==5).size(): return false
	return true

func apply_settings():
	Engine.max_fps = opts.fps
	sound.volume(opts.volume*.01)
	get_viewport().scaling_3d_scale = opts.scale
	if stage:
		stage.quiet = opts.quiet
		stage.zoom = opts.zoom
		stage.view_mode = opts.view

func remember():
	apply_settings()
	if practice: return
	var prefs = ConfigFile.new()
	for key in opts: prefs.set_value("game",key,opts[key])
	prefs.save(PREFS)

func save_game():
	if not run: return
	save_time = 0
	saved = run.state()
	if practice: return
	var file = FileAccess.open(SAVE+".tmp",FileAccess.WRITE)
	if not file:
		ui.notify("Could not write save")
		return
	file.store_var(saved)
	file.flush()
	var error = file.get_error()
	file.close()
	if error!=OK:
		ui.notify("Could not write save")
		return
	var directory = DirAccess.open("user://")
	if directory.file_exists("tide.dat"):
		directory.rename("tide.dat","tide.dat.bak")
	if directory.rename("tide.dat.tmp","tide.dat") != OK: ui.notify("Could not finish save")

func start_game(resume = false):
	run = Session.new()
	if resume: run.restore(saved)
	run.sound.connect(sound.play)
	run.discover.connect(ui.arrival)
	run.victory.connect(ui.triumph)
	run.words.connect(ui.words)
	run.notice.connect(ui.notify)
	run.checkpoint.connect(_checkpoint)
	load_stage()
	if run.hp<=0: open("dead")
	elif run.won: open("win")
	elif resume:
		open("play")
		if run.legacy: ui.notify("New coastlines   ·   Journey restored")
	else: open("intro")
	save_game()

func _checkpoint():
	sound.play("bell")
	save_time = 10.

func load_stage():
	if stage:
		remove_child(stage)
		stage.queue_free()
	stage = Stage.new()
	add_child(stage)
	apply_settings()
	stage.build(run)
	sound.region(run.chapter)
	ui.banner = ""
	ui.popups.clear()
	ui.toasts.clear()

func relocate():
	stage.eye = run.pos
	stage.eye_height = run.map.height(run.pos)
	stage.threat_linger = 0.
	stage.tick(0.)
	ui.popups.clear()
	open("play")
	save_game()

func open(page):
	screen = page
	stop_controls()
	ui.hot.clear()
	ui.age = 0.
	ui.queue_redraw()
	if screen in ["pause","win","dead"]: save_game()

func stop_controls():
	moving_to = Vector2.INF
	stick_id = -1
	stick = Vector2.ZERO
	holds.clear()

func quit_game():
	save_game()
	get_tree().quit()

func back():
	match screen:
		"title": quit_game()
		"play": open("pause")
		"pause": open("play")
		"intro","win","dead": command("home")
		"options","book","guide","map": open(previous)
		"confirm": open("title")

func command(id:String):
	if id=="": return
	if id.begins_with("cast"):
		if screen=="play": run.cast(int(id.right(1)))
		return
	if id=="blink":
		if screen=="play": run.blink(move_vector())
		return
	sound.play("ui")
	match id:
		"new":
			if saved: open("confirm")
			else: start_game()
		"begin": start_game()
		"resume": start_game(true)
		"leave": quit_game()
		"pause","play": open(id)
		"options","book","guide","map":
			previous = screen
			if id=="map":
				selected_place=run.map.nearest_room(run.destination())
			if id=="book":
				book_tab = 0
				selected = run.bar[0]
				relic = -1
			open(id)
		"back": back()
		"next":
			if run.chapter==5:
				run.cycle += 1
				run.start(0)
			else: run.start(run.chapter+1)
			load_stage()
			open("intro")
			save_game()
		"home":
			save_game()
			if stage:
				stage.queue_free()
				stage = null
			run = null
			sound.region(0)
			ui.chart_land=null
			open("title")
		"revive":
			run.revive()
			relocate()
		"view":
			opts.view=(opts.view+1)%3
			remember()
			ui.notify("Camera   ·   "+ui.VIEWS[opts.view] if not opts.quiet else "Reduced motion keeps the overhead view")
		"pin":
			run.pin=-1 if run.pin==selected_place else selected_place
			open("play")
			save_game()
		"travel":
			if run.can_travel(selected_place):
				run.travel(selected_place)
				relocate()
		"spells": book_tab = 0
		"loot":
			book_tab = 1
			if relic<0 and run.loot: relic=run.loot.keys()[0]
		"equip":
			run.equip(relic)
			save_game()
		_:
			var key = id.get_slice("/",0)
			var value = id.get_slice("/",1)
			match key:
				"spell": selected = int(value)
				"relic": relic = int(value)
				"slot":
					run.slot(int(value),selected)
					save_game()
				"site": selected_place=int(value)
				"fps","volume","view": opts[key]=int(value)
				"zoom","scale": opts[key]=float(value)
				"quiet","auto","counter": opts[key]=not opts[key]
			if key in opts: remember()

func move_vector():
	var axis = Vector2(float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if axis.length()>0 or stick_id>=0:
		moving_to = Vector2.INF
		return (axis+stick).limit_length(1.)
	if moving_to!=Vector2.INF and run:
		if run.pos.distance_to(moving_to)<.25: moving_to=Vector2.INF
		else: return run.pos.direction_to(moving_to)
	return Vector2.ZERO

func project_point(p):
	return stage.ground_point(p)

# Give the input immediate visual feedback before generating a new island.
# Commands used by the simulation and gallery can still run synchronously.
func activate(action:String):
	if screen=="loading": return
	if action in ["resume","begin","next"] or (action=="new" and not saved):
		loading_chapter=0
		if action=="resume": loading_chapter=saved.chapter
		if action=="next": loading_chapter=(run.chapter+1)%6
		open("loading")
		await get_tree().process_frame
		await get_tree().process_frame
	command(action)

func press(index,p):
	if not ui.hot: return
	var action = ui.hit(p)
	if action:
		if action.begins_with("cast"): holds[index] = action
		activate(action)
		return
	if screen!="play": return
	if index>=0 and p.x<ui.size.x*.43 and stick_id<0:
		origin = p
		stick_time = Time.get_ticks_msec()
		dragged = false
		stick_id = index
		stick = Vector2.ZERO
	elif index==-2: moving_to = project_point(p)
	else:
		run.aim(project_point(p))
		holds[index]="staff"

func release(index):
	holds.erase(index)
	if index>=0 and stick_id==index:
		if not dragged and screen=="play" and Time.get_ticks_msec()-stick_time<290:
			run.aim(project_point(origin))
		stick_id = -1
		stick = Vector2.ZERO

func _input(event):
	if not active: return
	if event is InputEventScreenTouch:
		touch = true
		if event.pressed: press(event.index,event.position)
		else: release(event.index)
	elif event is InputEventScreenDrag and event.index==stick_id:
		if event.position.distance_to(origin)>9.: dragged = true
		if dragged: stick = ((event.position-origin)/62).limit_length(1.)
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			if event.pressed: press(-event.button_index,event.position)
			else: release(-event.button_index)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT and screen=="play":
		moving_to=project_point(event.position)
	elif event is InputEventKey and not event.echo:
		var key = event.keycode
		if not event.pressed:
			release(-100-key)
			return
		if key==KEY_ESCAPE:
			back()
			return
		if key in [KEY_TAB,KEY_B,KEY_I] and screen in ["play","book","pause"]:
			if screen=="book": back()
			else:
				command("book")
				if key==KEY_I: command("loot")
			return
		if key==KEY_M and screen in ["play","map","pause"]:
			if screen=="map": back()
			else: command("map")
			return
		if key==KEY_ENTER:
			var action = {"title":"resume" if saved else "new","intro":"play","win":"next","pause":"play","dead":"revive"}.get(screen,"")
			activate(action)
			return
		if screen!="play": return
		if key in [KEY_SPACE,KEY_SHIFT]: command("blink")
		if key==KEY_P: command("pause")
		if key==KEY_V: command("view")
		var keys = [KEY_1,KEY_2,KEY_3,KEY_4,KEY_Q,KEY_E,KEY_R,KEY_F]
		if key in keys:
			var action = "cast"+str(keys.find(key)%4)
			holds[-100-key] = action
			command(action)

func _process(dt):
	if not active: return
	if screen=="play":
		for action in holds.values():
			if action.begins_with("cast"): run.cast(int(action.right(1)))
		var left = minf(dt,.10)
		while left>0.00001:
			var delta = minf(1./60.,left)
			run.step(delta,move_vector(),opts.auto or "staff" in holds.values())
			left -= delta
		stage.tick(minf(.1,dt))
		if run.won: open("win")
		elif run.hp<=0: open("dead")
		save_time += dt
		if save_time>8.: save_game()
	elif screen=="intro":
		stage.hero.animate(minf(dt,.1),false,0.,0.)
	ui.tick(minf(.1,dt))

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST: quit_game()
	if not active: return
	if what==NOTIFICATION_WM_GO_BACK_REQUEST: back()
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if screen=="play" and not practice: open("pause")
		else: save_game()
