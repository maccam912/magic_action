extends Control

const Book = preload("res://game/grimoire.gd")
const Atlas = preload("res://game/atlas.gd")
const ART = preload("res://art/ui/vesperwake.png")
const SERIF = preload("res://art/ui/cinzel.ttf")
const SANS = preload("res://art/ui/dmsans.ttf")
const INK = Color("08131c")
const PANEL = Color("0e202b")
const SKY = Color("91b8c6")
const BONE = Color("fff4d8")
const PAPER = Color("e2eae9")
const GOLD = Color("edc383")
const BRASS = Color("91683e")
const TEAL = Color("65e0cc")
const RED = Color("ff6d62")
const ROMAN = ["I","II","III","IV","V","VI"]
var app
var hot = []
var popups = []
var toasts = []
var age = 0.
var clock = 0.
var run
var mid
var w
var h
var inset = 26.
var hand

func tick(dt):
	clock += dt
	age += dt
	if app.screen=="play":
		for word in popups: word.t+=dt
		popups = popups.filter(func(word): return word.t<1.12)
		for toast in toasts: toast.t+=dt
		toasts = toasts.filter(func(toast): return toast.t<3.1)
	queue_redraw()

func notify(message):
	toasts.push_front({"s":message,"t":0.})
	if toasts.size()>2: toasts.pop_back()

func words(at,message,element):
	popups.append({"s":message,"t":0.,"p":at,"c":Book.color(element)})

func hit(p):
	for i in range(hot.size()-1,-1,-1):
		if hot[i][0].has_point(p): return hot[i][1]
	return ""

func _draw():
	hot.clear()
	run = app.run
	w = size.x
	h = size.y
	mid = size*.5
	hand = app.touch
	inset=48. if hand else 26.
	if app.screen in ["title","confirm"] or not app.stage: background()
	if app.screen=="play": hud()
	else:
		if app.screen!="title": draw_rect(Rect2(Vector2.ZERO,size),Color(INK,.74))
		match app.screen:
			"title": title()
			"options": options()
			"book": book()
			"pause": pause_view()
			"guide": guide()
			_: interlude()
	if age<.28 and not app.opts.quiet:
		draw_rect(Rect2(Vector2.ZERO,size),Color(INK,.48*(1.-age/.28)))

func line(a,b,c=GOLD,thickness=1.):
	draw_line(a,b,c,thickness,true)

func ring(p,radius,c=GOLD,thickness=1.,fraction=1.):
	if fraction>0.001: draw_arc(p,radius,-PI*.5,-PI*.5+TAU*fraction,72,c,thickness,true)

func diamond(at,r,c=GOLD,filled=true):
	var points = PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*r,at+Vector2.DOWN*r,at+Vector2.LEFT*r,at+Vector2.UP*r])
	if filled: draw_colored_polygon(points,c)
	else: draw_polyline(points,c,1.5,true)

# All coordinates specify a vertical center. Keep text at a predictable optical
# center when switching between the engraved display face and the UI face.
func txt(s,p,px=22,c=PAPER,align=0,font=SANS,limit=0):
	var text = str(s)
	var sz = int(px)
	var width = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	if limit>0 and width>limit:
		sz=int(float(sz)*limit/width)
		width = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	var x = p.x if align<0 else p.x-width if align>0 else p.x-width*.5
	var start = Vector2(x,p.y+(font.get_ascent(sz)-font.get_descent(sz))*.5).round()
	draw_string(font,start+Vector2(0,2),text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,Color(INK,c.a*.82))
	draw_string(font,start,text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,c)

func paragraph(s,p,px,width,c=PAPER,align=0):
	var current = ""
	for word in s.split(" "):
		var next = current+" "+word if current else word
		if SANS.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width and current:
			txt(current,p,px,c,align)
			p.y += int(px*1.35)
			current = word
		else: current = next
	txt(current,p,px,c,align)

func rule(p,width,c=GOLD):
	for x in [-1,1]:
		line(p+Vector2(12*x,0),p+Vector2(width*.5*x,0),Color(c,.57))
		diamond(p+Vector2((width*.5-5)*x,0),3,c)
	diamond(p,7,c,false)
	diamond(p,3,c)

func pane(r,fill=Color("091821fa"),edge=BRASS):
	draw_rect(r,fill)
	draw_rect(r,Color(edge,.68),false,1)
	draw_rect(r.grow(-5),Color(edge,.31),false,1)
	for dx in [0,1]:
		for dy in [0,1]:
			var corner = r.position+r.size*Vector2(dx,dy)
			line(corner,corner+Vector2(19*(1-2*dx),0),GOLD,2)
			line(corner,corner+Vector2(0,19*(1-2*dy)),GOLD,2)
			diamond(corner,3,GOLD)

func button(id,label,p,width=292,height=54,on=false,px=21):
	var rect = Rect2(p-Vector2(width,height)*.5,Vector2(width,height))
	var over = not hand and rect.has_point(get_local_mouse_position())
	var fill = Color("173946") if on else Color("0a1822ed")
	if over: fill=fill.lightened(.11)
	draw_rect(rect,fill)
	draw_rect(rect,GOLD if on or over else Color("7d7662"),false,1.5)
	if on:
		draw_rect(rect.grow(-4),Color(GOLD,.27),false,1.)
		for s in [-1,1]: diamond(p+Vector2((width*.5-15)*s,0),4,GOLD)
	txt(label,p,px,BONE if on or over else PAPER,0,SERIF if px>=21 else SANS,width-31)
	hot.append([rect,id])

func background():
	var v = ART.get_size()
	var ratio = maxf(size.x/v.x,size.y/v.y)
	if not app.opts.quiet: ratio *= 1.015+.009*sin(clock*.2)
	var span = v*ratio
	draw_texture_rect(ART,Rect2((size-span)*Vector2(.74,.46),span),false)
	var shade = Color("02121d")
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(w*.72,0),Vector2(w*.72,h),Vector2(0,h)]),
		PackedColorArray([Color(shade,.81),Color(shade,.0),Color(shade,.0),Color(shade,.77)]))
	if not app.opts.quiet:
		for i in 68:
			var p = Vector2(fposmod(i*127.1+sin(clock*.21+i*1.7)*22.+clock*3.,w),h-fposmod(239.*i+clock*(5.+i%14),h))
			draw_circle(p,1.+.5*(i%3),Color(GOLD if i%2 else TEAL,.24+.21*sin(clock+i)))

func title():
	var p = Vector2(maxf(330,w*.263),h*.445)
	var current = app.saved
	var crest = p+Vector2(0,-164)
	ring(crest,32,Color(GOLD,.64))
	ring(crest,28,Color(GOLD,.48))
	diamond(crest,43,GOLD,false)
	glyph("star",crest,23,BONE)
	txt("VESPERWAKE",p+Vector2(0,-76),78,BONE,0,SERIF,606)
	rule(p+Vector2(0,-16),470)
	var offset = p+Vector2(0,64)
	if current:
		txt("%s    ·    Level %d" % [Atlas.DISTRICTS[current.chapter][0],current.level],p+Vector2(0,15),19,PAPER)
		button("resume","Continue",offset,326,58,true,25)
		button("new","New Journey",offset+Vector2(0,69),326,54)
		offset.y+=65
	else: button("new","Begin Journey",offset,326,60,true,25)
	button("options","Settings",offset+Vector2(0,69),326,54)
	if not hand: button("leave","Quit",offset+Vector2(0,133),326,50)
	txt("V  "+str(ProjectSettings.get_setting("application/config/version")),Vector2(inset,h-23),15,SKY,-1)

func interlude():
	var box = Rect2(mid-Vector2(410,224),Vector2(820,448))
	pane(box)
	var page = app.screen
	var story = Atlas.DISTRICTS[run.chapter] if run else []
	var first = page=="intro"
	var last = page=="win" and run.chapter==5
	var top = mid-Vector2(0,167)
	var head
	var detail
	var tag
	var action
	var label
	if page=="confirm":
		tag="NEW JOURNEY"
		head="Leave this tide behind?"
		detail="Beginning again replaces your saved journey, including your spells and relics."
		action="begin"
		label="Begin Again"
	elif page=="dead":
		tag="THE TIDE RECEDES"
		head="Rise again"
		detail="Return to the last broken seal with full health. Your relics, spells and victories are safe."
		action="revive"
		label="Return"
	else:
		tag="DISTRICT   "+ROMAN[run.chapter]+("     /     VI" if first else "    ·    CLEARED")
		head="The Last Toll" if last else story[0]
		detail=story[1 if first else 3]
		action="play" if first else "next"
		label="Enter" if first else "Higher Tide" if last else "Continue"
	txt(tag,top,18,GOLD)
	txt(head,mid+Vector2(0,-108),44,BONE,0,SERIF,716)
	rule(mid+Vector2(0,-61),415)
	paragraph(detail,mid+Vector2(0,-18),24,700)
	if first:
		txt(run.objective(),mid+Vector2(0,79),22,TEAL)
	elif last:
		txt("Level %d   ·   %d slain   ·   Higher Tide keeps your gear and raises the danger."%[run.level,run.kills],mid+Vector2(0,91),18,TEAL)
	elif page=="win":
		txt("Next   ·   "+Atlas.DISTRICTS[run.chapter+1][0],mid+Vector2(0,83),22,TEAL)
	button(action,label,mid+Vector2(-148,155),272,57,true,23)
	button("guide" if first else "back" if page=="confirm" else "home","Controls" if first else "Cancel" if page=="confirm" else "Title Screen",mid+Vector2(148,155),272,57)

func options():
	var p = mid-Vector2(452,320)
	pane(Rect2(p,Vector2(904,640)))
	txt("Settings",p+Vector2(452,53),36,BONE,0,SERIF)
	rule(p+Vector2(452,91),780)
	var rows = [
		["Frame limit","fps",[30,60,120],["30 FPS","60 FPS","120 FPS"]],
		["3D resolution","scale",[.65,.82,1.],["65%","82%","100%"]],
		["Camera distance","zoom",[.86,1.,1.17],["Near","Medium","Far"]],
		["Sound","volume",[0,25,50,75,100],["Off","25%","50%","75%","100%"]],
		["Automatic staff","auto"],["Reduced motion","quiet"],["Show frame rate","counter"]]
	for i in rows.size():
		var row=rows[i]
		var anchor = p+Vector2(64,142+i*61)
		txt(row[0],anchor,21,PAPER,-1)
		if row.size()==2:
			button(row[1]+"/toggle","On" if app.opts[row[1]] else "Off",anchor+Vector2(633,0),274,46,app.opts[row[1]],19)
		else:
			var bw=523./row[2].size()
			for j in row[2].size():
				var v = row[2][j]
				button(row[1]+"/"+str(v),row[3][j],anchor+Vector2(253+bw*(j+.5),0),bw-7,47,is_equal_approx(float(app.opts[row[1]]),float(v)),18)
	button("back","Done",p+Vector2(452,581),258,54,true)

func guide():
	var p = mid-Vector2(495,315)
	pane(Rect2(p,Vector2(990,630)))
	txt("Field Notes",p+Vector2(495,59),38,BONE,0,SERIF)
	rule(p+Vector2(495,100),820)
	var notes = [
		["Move","Drag the left stick. Tap Blink to cross a gap." if hand else "WASD or arrows to move. Right-click to walk. Space to Blink."],
		["Spellcraft","Hold a spell to repeat it. Tap a target to focus." if hand else "Hold 1–4 or Q, E, R, F to cast. Click a target to focus."],
		["Staff","Fires at nearby foes. With automatic fire off, hold "+("the field." if hand else "left click.")],
		["Grimoire",("Tap the book" if hand else "Press Tab")+" to change spells and equip relics at any time."],
		["Surfaces","Water conducts. Oil burns. Ice shatters. Gale throws vessels."],
		["Seals","Destroy the red crystals, defeat the guardian and enter the arch."],
		["Recovery","Health returns after a few seconds without taking a hit."],
		["Progress","Loot equips by rank. Your journey saves automatically."]]
	for i in notes.size():
		var anchor = p+Vector2(63,149+i*51)
		txt(notes[i][0],anchor,20,GOLD,-1,SERIF)
		txt(notes[i][1],anchor+Vector2(178,0),20,PAPER,-1,SANS,683)
	button("back","Back",p+Vector2(495,568),240,54,true)

func pause_view():
	var p = mid-Vector2(485,315)
	pane(Rect2(p,Vector2(970,630)))
	var left = p+Vector2(234,66)
	txt("Paused",left,40,BONE,0,SERIF)
	rule(left+Vector2(0,41),300)
	var list = [["play","Resume"],["book","Grimoire"],["guide","Field Notes"],["options","Settings"],["home","Title Screen"]]
	for i in list.size(): button(list[i][0],list[i][1],left+Vector2(0,103+72*i),315,57,i==0,23)
	txt("Journey saved",left+Vector2(0,476),18,SKY)
	line(p+Vector2(461,48),p+Vector2(461,582),Color(BRASS,.75))
	var center = p+Vector2(710,296)
	txt(Atlas.DISTRICTS[run.chapter][0],center-Vector2(0,230),29,BONE,0,SERIF,429)
	txt(run.objective(),center-Vector2(0,186),21,GOLD)
	map_view(center+Vector2(0,15),Vector2(390,340))
	txt("You         Seal         Cache         Arch",center+Vector2(11,240),17,PAPER)
	for i in 4: diamond(center+Vector2([-136,-72,-2,82][i],240),5,[TEAL,RED,GOLD,BONE][i])

func map_view(p,extent):
	var box=run.map.rects[0]
	for rect in run.map.rects: box=box.merge(rect)
	var k=minf(extent.x/box.size.x,extent.y/box.size.y)
	var base=p-box.get_center()*k
	for rect in run.map.rects:
		var r=Rect2(base+rect.position*k,rect.size*k)
		draw_rect(r,Color("254553"))
		draw_rect(r,Color(SKY,.7),false,1)
	for barrier in run.map.hazards:
		if barrier.kind=="gap" and barrier.off:
			draw_rect(Rect2(base+barrier.bounds.position*k,barrier.bounds.size*k),TEAL)
		elif not barrier.off: diamond(base+barrier.p*k,4,Color("ec9054"),false)
	for i in run.seals_left(): diamond(base+run.map.rooms[i]*k,7,RED)
	for d in run.drops: diamond(base+d.p*k,4,GOLD)
	diamond(base+run.map.exit_pos*k,7,BONE,false)
	draw_circle(base+run.pos*k,7,TEAL)
	ring(base+run.pos*k,11,TEAL)

# The same carved marks appear on spell buttons, status pips and relics.
func glyph(kind,p,r,c):
	var shape = []
	var pen = maxf(1.6,r*.115)
	match kind:
		"fire":
			shape=[[-.7,-.3],[-.34,-.05],[-.08,-1],[.34,-.55],[.38,-.19],[.64,-.41],[.8,.26],[.58,.77],[.12,1],[.3,.56],[.04,.02],[-.31,.51],[-.17,.94],[-.65,.68],[-.84,.23]]
		"water":
			shape=[[0,-1],[.65,.04],[.69,.43],[.49,.82],[0,1],[-.49,.82],[-.69,.43],[-.65,.04]]
		"lightning":
			shape=[[.16,-1],[.82,-1],[.2,-.17],[.68,-.17],[-.57,1],[0,.13],[-.63,.13]]
		"wind":
			for i in 3:
				var center = p+Vector2([.25,.64,.12][i]*r,(i-1)*r*.58)
				line(center+Vector2(-r,0),center,c,pen)
				draw_arc(center-Vector2(0,r*.21),.21*r,-PI*.75,PI*.5,22,c,pen,true)
		"ice":
			for i in 6:
				var dir = Vector2.UP.rotated(i*TAU/6.)
				line(p,p+dir*r,c,pen)
				for d in [-1,1]: line(p+dir*r*.53,p+dir.rotated(d*.31)*r*.78,c,pen)
		"earth":
			shape=[[-1,.7],[-.35,-.6],[-.06,-.06],[.32,-.88],[1,.7],[.36,.7],[.13,.24],[-.14,.7]]
		"nature":
			shape=[[-.58,.7],[-.78,.12],[-.52,-.39],[.12,-.67],[.81,-.97],[.69,.13],[.48,.56],[-.1,.8],[-.39,.75],[.3,-.23]]
			line(p+Vector2(-.81,.98)*r,p+Vector2(.27,-.19)*r,c,pen)
		"void":
			for i in 3:
				draw_arc(p+Vector2.UP.rotated(i*TAU/3)*r*.35,r*.52,i*TAU/3-PI,i*TAU/3-.13,22,c,pen,true)
			diamond(p,.32*r,c)
		"blink":
			for dx in [-.75,-.12]:
				var a = p+Vector2(dx*r,0)
				line(a-Vector2(0,.68*r),a+Vector2(.67*r,0),c,pen*1.45)
				line(a+Vector2(0,.68*r),a+Vector2(.67*r,0),c,pen*1.45)
		"book":
			for d in [-1,1]:
				var q = Vector2(d*r,-r*.25)
				line(p+Vector2.UP*r*.53,p+Vector2.UP*r*.53+q,c,pen)
				line(p+Vector2.DOWN*r*.81,p+Vector2.DOWN*r*.81+q,c,pen)
				line(p+Vector2.UP*r*.53+q,p+Vector2.DOWN*r*.81+q,c,pen)
			line(p+Vector2.UP*r*.53,p+Vector2.DOWN*r*.81,c,pen)
		"pause":
			for d in [-1,1]:
				var a=p+Vector2(.32*d*r,0)
				line(a+Vector2.UP*r*.7,a+Vector2.DOWN*r*.7,c,pen*2.4)
		_:
			shape=[[0,-1.16],[.22,-.23],[.93,0],[.22,.23],[0,1.16],[-.22,.23],[-.93,0],[-.22,-.23]]
	if not shape: return
	var polygon = PackedVector2Array()
	for v in shape: polygon.append(p+Vector2(v[0],v[1])*r)
	draw_colored_polygon(polygon,c)
	if kind=="water": draw_arc(p+Vector2(0,.31*r),.4*r,.55,2.95,13,PANEL,pen,true)

func book():
	var p = mid-Vector2(585,327)
	pane(Rect2(p,Vector2(1170,654)))
	var spell_tab = app.book_tab==0
	txt("Grimoire",p+Vector2(43,54),37,BONE,-1,SERIF)
	button("spells","Spells",p+Vector2(400,53),177,51,spell_tab)
	button("loot","Relics",p+Vector2(585,53),177,51,not spell_tab)
	txt("Level %d   ·   %d / %d XP" % [run.level,run.xp,run.needed()],p+Vector2(829,54),19,GOLD)
	button("back","Done",p+Vector2(1051,53),155,50)
	line(p+Vector2(30,100),p+Vector2(1140,100),BRASS)
	line(p+Vector2(710,123),p+Vector2(710,628),BRASS)
	var info = p+Vector2(937,0)
	var spells = Book.SPELLS if spell_tab else Book.LOOT
	var selected = app.selected if spell_tab else app.relic
	for i in spells.size():
		var data = spells[i]
		var row = i%8 if spell_tab else i%4
		var col = i/8 if spell_tab else i/4
		var r = Rect2(p+Vector2(34+222*col,122+(64 if spell_tab else 126)*row),Vector2(211,56 if spell_tab else 115))
		var active = i in (run.bar if spell_tab else run.gear)
		var unlocked = run.level>=data[2] if spell_tab else run.loot.has(i)
		var kind = Book.school(i) if spell_tab else data[2]
		var color = Book.color(kind) if unlocked else Color("5d727d")
		var center = r.get_center()
		draw_rect(r,Color("1d4050") if i==selected else PANEL)
		draw_rect(r,GOLD if i==selected else Color(color,.68 if active else .17),false,1.7)
		if spell_tab:
			glyph(kind,center-Vector2(78,0),14,color)
			txt(data[0],center+Vector2(-51,-8 if not unlocked else 0),19,PAPER if unlocked else SKY,-1,SANS,132)
			if not unlocked: txt("LV  %d" % data[2],center+Vector2(-51,13),14,SKY,-1)
			if active: txt(str(run.bar.find(i)+1),center+Vector2(90,0),18,GOLD)
		else:
			glyph(kind,center-Vector2(0,28),16,color)
			txt(data[0] if unlocked else "Unfound",center+Vector2(0,6),20,BONE if unlocked else SKY)
			var sub = Book.SLOTS[data[1]]
			if unlocked: sub += "   ·   "+("Equipped " if active else "Rank ")+str(run.loot[i])
			txt(sub,center+Vector2(0,35),16,GOLD if active else SKY)
		if spell_tab or unlocked: hot.append([r,("spell/" if spell_tab else "relic/")+str(i)])
	if selected<0:
		txt("Relics",info+Vector2(0,226),34,BONE,0,SERIF)
		paragraph("Pick up a glowing cache or a fallen guardian’s prize. The strongest rank in each slot equips automatically.",info+Vector2(0,293),21,354)
		return
	var entry=spells[selected]
	var kind = Book.school(selected) if spell_tab else entry[2]
	var color = Book.color(kind)
	var center = info+Vector2(0,182)
	glyph(kind,center,33,color)
	ring(center,49,color)
	ring(center,54,Color(color,.5))
	txt(entry[0],info+Vector2(0,276),34,BONE,0,SERIF,383)
	if spell_tab:
		txt(kind.capitalize()+"    ·    %.1f sec"%entry[1],info+Vector2(0,319),21,color)
	else:
		txt(Book.SLOTS[entry[1]]+"   ·   Rank %d"%run.loot[selected],info+Vector2(0,319),21,color)
	rule(info+Vector2(0,355),329)
	paragraph(entry[3],info+Vector2(0,399),22,368)
	if spell_tab:
		if entry[2]>run.level:
			txt("Learn at level %d"%entry[2],info+Vector2(0,548),23,GOLD)
		else:
			txt("Bind to a spell slot",info+Vector2(0,504),20,SKY)
			for j in 4:
				var pos = info+Vector2(93*(j-1.5),565)
				var kind_now=Book.school(run.bar[j])
				button("slot/"+str(j),"",pos,81,66,run.bar[j]==selected)
				glyph(kind_now,pos-Vector2(0,4),17,Book.color(kind_now))
				txt(str(j+1),pos+Vector2(0,19),14,PAPER)
	else:
		var bonus = Book.scale_for(run.loot[selected])
		var stat = ["+%d%% power"%bonus,"+%d health"%int(1.5*bonus),"+%d%% recharge"%bonus][entry[1]]
		txt(stat,info+Vector2(0,484),22,color)
		if selected in run.gear: txt("Equipped",info+Vector2(0,566),25,GOLD,0,SERIF)
		else: button("equip","Equip",info+Vector2(0,566),274,58,true)

func strip(p,span,height=41):
	var r=Rect2(p-Vector2(span,height)*.5,Vector2(span,height))
	draw_rect(r,Color(INK,.84))
	line(r.position,r.position+Vector2(span,0),Color(GOLD,.56))
	line(r.end-Vector2(span,0),r.end,Color(GOLD,.56))

func meter(p,width,height,fraction,color):
	var frame=Rect2(p,Vector2(width,height))
	draw_rect(frame.grow(3),Color(INK,.92))
	draw_rect(frame,Color("2d2730"))
	draw_rect(Rect2(p,Vector2(width*clampf(fraction,0.,1.),height)),color)
	line(p,p+Vector2(width*clampf(fraction,0.,1.),0),color.lightened(.4))
	draw_rect(frame.grow(2),Color(GOLD,.56),false,1)

func world_at(p,up):
	return app.stage.camera.unproject_position(Vector3(p.x,up,p.y))

func hud():
	if run.hurt>.01:
		draw_rect(Rect2(Vector2.ZERO,size),Color(RED,run.hurt*.65))
	var boss=null
	for e in run.foes:
		if run.pos.distance_to(e.p)>14: continue
		if e.elite: boss=e
		var center=world_at(e.p,{"bishop":4.1,"warden":3.,"hound":1.6,"seal":3.45}.get(e.kind,2.45)*(1.33 if e.elite and e.kind!="bishop" else 1.))
		if e.kind=="seal" or e.hp<e.max or e.awake:
			var length=88 if e.kind=="seal" else 56
			if not e.elite: meter(center-Vector2(length*.5,0),length,5,e.hp/e.max,RED if e.kind!="seal" else GOLD)
		if run.focus==e.id and run.focus_time>0: diamond(center+Vector2(0,-16),7,TEAL)
		if e.kind=="seal": diamond(center+Vector2(0,-18),9,RED)
		if e.elite: continue
		var dx=0
		for s in ["wet","ice","burn","root","weak"]:
			if e[s]<=0: continue
			var kind={"wet":"water","ice":"ice","burn":"fire","root":"nature","weak":"void"}[s]
			var b = center+Vector2(39+dx,2)
			draw_circle(b,10,INK)
			glyph(kind,b,7,Book.color(kind))
			dx+=22
	if run.focus_time>0 and run.manual!=Vector2.INF:
		var mark=world_at(run.manual,.2)
		ring(mark,19,TEAL,2)
		diamond(mark,7,TEAL)
	var aim=run.guide()
	var intermediate = run.map.nearest_room(run.pos)==run.map.nearest_room(aim) and run.room not in run.seals_left() and run.room!=run.map.rooms.size()-1
	if aim.distance_to(run.pos)>(2.3 if intermediate else 8.0):
		var off = world_at(aim,0)-mid
		if off.dot(aim-run.pos)<0: off=(aim-run.pos)*50.
		var vec=off.normalized()
		var ratio=minf((mid.x-145.)/maxf(1,absf(off.x)),(mid.y-154.)/maxf(1,absf(off.y)))
		var mark = mid+off*minf(1.,ratio)
		var across = vec.orthogonal()*10.
		draw_circle(mark,19,Color(INK,.85))
		ring(mark,19,BRASS)
		draw_colored_polygon(PackedVector2Array([mark+vec*13.,mark-vec*9.+across,mark-vec*5.,mark-vec*9.-across]),GOLD)
	var left = Vector2(inset+36,55)
	strip(left+Vector2(131,0),305,71)
	meter(left+Vector2(32,-17),224,17,run.hp/run.max_hp(),Color("c74842"))
	meter(left+Vector2(32,11),224,5,float(run.xp)/run.needed(),Color("6cccbc"))
	if run.shield>0: meter(left+Vector2(32,22),224,3,run.shield/run.max_hp(),Color("a4daff"))
	txt("%d / %d"%[ceili(run.hp),ceili(run.max_hp())],left+Vector2(144,-10),16,BONE)
	draw_circle(left,37,INK)
	ring(left,36,BRASS,2)
	diamond(left,42,GOLD,false)
	txt(run.level,left-Vector2(0,1),25,BONE,0,SERIF)
	if app.opts.counter: txt("%d FPS"%Engine.get_frames_per_second(),left+Vector2(-22,56),19,TEAL,-1)
	var top = Vector2(mid.x,51)
	strip(top,456,71)
	txt(ROMAN[run.chapter]+"    ·    "+Atlas.DISTRICTS[run.chapter][0],top-Vector2(0,16),20,GOLD,0,SERIF)
	txt(run.objective(),top+Vector2(0,13),22,BONE,0,SANS,420)
	if boss and not run.seals_left():
		meter(top+Vector2(-192,45),384,9,boss.hp/boss.max,RED)
	for j in 2:
		var center=Vector2(w-inset-38-(1-j)*85,55)
		draw_circle(center,34,Color(INK,.93))
		ring(center,34,GOLD,1.5)
		glyph("book" if j==0 else "pause",center,16,BONE)
		if not hand: txt("Tab" if j==0 else "Esc",center+Vector2(0,45),16,PAPER)
		hot.append([Rect2(center-Vector2(38,38),Vector2(76,76)),"book" if j==0 else "pause"])
	var hint=""
	for obstacle in run.map.hazards:
		if not obstacle.off and run.pos.distance_to(obstacle.p)<5.5:
			hint={"gap":"Broken span    ·    Blink or build a bridge","briar":"Briars    ·    They look dry","flame":"Flame curtain    ·    Douse or evade"}[obstacle.kind]
	if not hint and run.chapter==0 and run.cycle==0:
		for jar in run.jars:
			if jar.p.distance_to(run.pos)<5.0: hint="Glass vessel    ·    Break it or blow it away"
	if not hint and run.chapter==0 and run.time<8 and run.cycle==0:
		hint="Drag left to move   ·   Hold a spell to cast" if hand else "WASD to move    ·    1–4 cast    ·    Space blinks"
	if hint:
		var hint_at = Vector2(mid.x,h-170 if not hand else h-53)
		strip(hint_at,467,38)
		txt(hint,hint_at,19,BONE)
	if hand:
		var origin = app.origin if app.stick_id>=0 else Vector2(inset+107,h-133)
		draw_circle(origin,84,Color(INK,.36))
		ring(origin,84,Color(BONE,.41),2)
		var thumb = origin+app.stick*62
		draw_circle(thumb,36,Color(INK,.60))
		ring(thumb,36,Color(BONE,.75),2)
		for i in 5:
			var point=Vector2(w-inset,h)-[Vector2(294,85),Vector2(260,204),Vector2(145,278),Vector2(47,184),Vector2(131,84)][i]
			cast_button(point,49 if i!=4 else 56,i)
	else:
		for i in 5: cast_button(Vector2(mid.x+(i-2)*119.,h-75),41,i)
	for popup in popups:
		var p=world_at(popup.p,2.3)-Vector2(0,popup.t*43)
		var opacity=minf(1.,(1.12-popup.t)*3)
		var extent=SERIF.get_string_size(popup.s,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+20
		draw_rect(Rect2(p-Vector2(extent/2,14),Vector2(extent,28)),Color(INK,opacity*.76))
		txt(popup.s,p,21,Color(popup.c,opacity),0,SERIF)
	for i in toasts.size():
		var t=toasts[i]
		var point=Vector2(mid.x,132+i*45)
		strip(point,416,39)
		txt(t.s,point,20,BONE,0,SANS,395)

func cast_button(p,r,i):
	var id=run.bar[i] if i<4 else -1
	var kind=Book.school(id) if i<4 else "blink"
	var title=Book.SPELLS[id][0] if i<4 else "Blink"
	var cd=run.cooldown[id] if i<4 else run.blink_cd
	var maximum=Book.SPELLS[id][1] if i<4 else 1.2 if 11 in run.gear else 2.4
	var col=Book.color(kind)
	var over = not hand and p.distance_to(get_local_mouse_position())<=r
	draw_circle(p,r+4,Color(INK,.91))
	draw_circle(p,r-4,col.darkened(.74 if not over else .56))
	ring(p,r+1,BRASS if not over else GOLD,1.5)
	ring(p,r-4,Color(col,.44),1.5)
	if i==4: diamond(p,r+7,GOLD,false)
	glyph(kind,p,r*.51,col)
	if cd>0:
		draw_circle(p,r,Color(INK,.76))
		ring(p,r-2,col,3.5,1.-cd/maximum)
		txt("%.1f"%cd,p,24,BONE)
	if i<4 and id>=8:
		for k in (id/8+1):
			diamond(p+Vector2(10*(k-id/8*.5),r-9),3,col)
	if not hand:
		var tip=p-Vector2(0,r-1)
		draw_circle(tip,14,INK)
		if i==4: draw_rect(Rect2(tip-Vector2(31,11),Vector2(62,23)),INK)
		txt(str(i+1) if i<4 else "Space",tip,16,BONE)
	var label = p+Vector2(0,r+13 if not hand else r-3)
	draw_rect(Rect2(label-Vector2(53,12),Vector2(106,24)),Color(INK,.85))
	txt(title,label,18,PAPER,0,SANS,102)
	hot.append([Rect2(p-Vector2.ONE*(r+6),Vector2.ONE*(r+6)*2),"cast"+str(i) if i<4 else "blink"])
