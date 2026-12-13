extends RefCounted

# Coordinates are X/Z, with north at -Z.
const DISTRICTS = [
	["The Salt Quay", "The sea swallowed Vesper. Every night, its bell still calls the dead home.", "Break the two moorings", "An iron tongue lies in the silt. The bell above is ringing without it."],
	["Orchard of Names", "The trees remember every soul lost to the flood. Something is feeding on their roots.", "Sever the three roots", "A name appears beneath the bark. Yours."],
	["The Sunless Forge", "A furnace beneath the water. The ordination fires are still casting bronze saints.", "Ruin the three moulds", "Inside every mould, a human tooth. The saints were once the people of Vesper."],
	["Choir Cistern", "The drowned sing in one voice. Listen between the notes and you can hear them asking to be free.", "Silence the three choirs", "The last singer tells you who ordered the gates sealed. The bishop is still above."],
	["Cloister of Glass", "The bishop has woven a seal from the final breaths of the faithful.", "Break the four vows", "With the last vow broken, the water starts to fall. At the summit, a shadow reaches for the rope."],
	["Belfry of the Deep", "One more toll will drag the living down. End the bishop’s vigil.", "Unbind the bell", "For the first time in a century, the tide goes out. Beyond the steps, a child picks a copper bell from the mud. You let it ring."],
]
# Names mark destinations, not the edges of encounters. Each route entry holds
# endpoints, signed bend in metres, half width and an optional narrow crossing.
const PLANS = [
	[
		[[0,0],[-21,-47],[-74,-71],[37,-82],[83,-45],[6,-134],[-51,-160],[-9,-207]],
		[[0,1,10,8],[1,2,7,5,"briar"],[1,3,-11,10],[3,4,-9,6,"gap"],[3,5,16,6],[2,5,13,5,"flame"],[5,6,-12,8],[5,7,13,5,"flame"],[6,7,-9,7]],
		[1,5], ["Strand of Bells","The Drowned Steps","Gullwatch","Pilot’s Rest","The Widow’s Jetty","Salt Court","Old Breakwater","The Floodgate"],[2,4]
	],[
		[[0,0],[-48,-35],[34,-52],[-85,-95],[-17,-92],[87,-95],[32,-138],[-57,-164],[6,-197],[43,-244]],
		[[0,1,-10,10],[0,2,11,6],[1,3,-8,7],[1,4,6,6,"briar"],[2,4,9,8],[2,5,-10,7],[3,4,12,6],[3,7,-11,9],[4,6,6,7],[5,6,-7,5,"flame"],[6,8,-11,10],[7,8,8,5,"briar"],[8,9,9,8]],
		[3,6,8], ["Honeybank","Rootway","Stag’s Hollow","The First Grave","Saffron Wood","Amber Well","The Hanging Orchard","Pilgrims’ Glen","The Naming Stone","Heartwood"],[5,7]
	],[
		[[0,0],[-61,-16],[-95,-73],[-28,-91],[48,-42],[89,-113],[24,-150],[-58,-162],[-13,-215],[63,-211],[35,-272]],
		[[0,1,-14,6],[0,4,7,9],[1,2,-9,5,"flame"],[2,3,11,7],[4,3,10,5,"gap"],[4,5,12,8],[5,6,-9,5,"flame"],[3,6,-10,8],[3,7,14,6],[7,8,-9,9],[6,8,11,7],[5,9,-13,7],[8,9,8,5,"gap"],[9,10,-12,6,"flame"],[8,10,10,9]],
		[2,5,8], ["Black Sand","Ingot Road","The Third Crucible","Coal Stair","Colossus Walk","Ashen Spout","Smelter’s Shelf","Chapel of Slag","The Casting Pit","The Old Hoist","Kiln of Saints"],[7,9]
	],[
		[[0,0],[4,-61],[-61,-44],[72,-67],[-100,-109],[-29,-122],[33,-119],[102,-140],[59,-191],[-18,-197],[-70,-238],[0,-284]],
		[[0,1,-15,9],[0,2,11,5,"gap"],[1,2,-5,7],[1,3,10,8],[1,5,-8,5,"briar"],[2,4,-7,7],[4,5,13,5,"gap"],[5,6,11,5],[3,6,-5,7],[3,7,5,5,"flame"],[7,8,-11,7],[8,6,7,6,"gap"],[5,9,-10,8],[8,9,11,7],[9,10,-8,6],[9,11,9,5,"gap"],[10,11,-10,8]],
		[4,7,9], ["The Sluice","Echo Pool","Lily Stair","Great Flume","West Choir","The Listening Well","Blue Vault","East Choir","Pearl Shallows","The Organ","Monks’ Refuge","The Last Voice"],[6,10]
	],[
		[[0,0],[-51,-42],[53,-34],[-92,-103],[-25,-115],[43,-99],[100,-83],[89,-170],[3,-166],[-79,-181],[-48,-241],[33,-236],[6,-300]],
		[[0,1,12,8],[0,2,-13,8],[1,3,-9,6,"briar"],[1,4,8,7],[2,5,-9,9],[2,6,6,6,"flame"],[3,4,-7,5],[4,5,-12,6,"gap"],[5,6,13,8],[6,7,-16,7],[5,8,-11,6],[4,8,5,7],[3,9,12,5,"gap"],[9,8,12,6],[8,7,10,5,"briar"],[9,10,-12,7],[7,11,13,6,"flame"],[8,11,-9,7],[10,11,13,8],[11,12,12,7],[10,12,-12,6]],
		[1,6,9,11], ["Pilgrim’s Ramp","Vow of Silence","Rose Mirror","Amethyst Copse","Cutwater","The Glass Road","Vow of Hunger","Crown of Thorns","The Cloister","Vow of Night","Cloud Garden","Vow of Ash","The Refraction"],[3,7,10]
	],[
		[[0,0],[55,-54],[-41,-45],[-89,-113],[-11,-107],[71,-131],[26,-185],[-47,-174],[-17,-236],[28,-303]],
		[[0,1,-16,5,"flame"],[0,2,5,9],[2,3,7,7],[2,4,-8,6,"gap"],[1,4,-11,6],[1,5,11,6,"briar"],[3,4,-16,9],[4,5,-6,8],[3,7,-8,5,"gap"],[4,6,-8,5,"flame"],[5,6,10,7],[6,7,-11,7],[7,8,-5,9],[6,8,8,6],[8,9,16,6,"gap"]],
		[3,5,8], ["The Long Ascent","Crown Shard","Saltwind","The Western Chain","The Last Inn","The Eastern Chain","Ember Stair","Hush Chapel","Bellfounder’s Oath","The Bishop’s Seat"],[1,7]
	],
]

const STEP := 1.25
const water_level := -5.5
var rooms := []
var paths := []
var links := []
var names := []
var blocks := []
var seals := []
var hidden := []
var hazards := []
var exit_pos := Vector2.ZERO
var bounds := Rect2()
var polygons := []
var surface := PackedVector3Array()
var district: int
var pitch: int
var rows: int
var samples := PackedFloat32Array()
var elevations := PackedFloat32Array()
var _edges := {}
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _path_widths := []
var _navigation: AStarGrid2D

func _init(chapter: int):
	district=chapter
	var plan=PLANS[chapter]
	seals=plan[2].duplicate()
	names=plan[3].duplicate()
	hidden=plan[4].duplicate()
	_rng.seed=71352+chapter
	_noise.seed=2980+chapter
	_noise.frequency=.077
	_noise.fractal_octaves=3
	for pair in plan[0]:
		var p=Vector2(pair[0],pair[1])
		rooms.append(p)
		bounds=bounds.expand(p)
	bounds=bounds.grow(45.)
	bounds.position=(bounds.position/STEP).floor()*STEP
	pitch=ceili(bounds.size.x/STEP)+1
	rows=ceili(bounds.size.y/STEP)+1
	bounds.size=Vector2(pitch-1,rows-1)*STEP
	samples.resize(pitch*rows)
	samples.fill(-100)
	elevations.resize(pitch*rows)
	exit_pos=rooms.back()+Vector2(0,-8)
	for i in rooms.size():
		var radius = 22. if i==rooms.size()-1 else _rng.randf_range(14.,19.)
		_stamp(rooms[i],Vector2(radius,_rng.randf_range(.82,1.17)*radius))
		for j in 4:
			var direction=Vector2.RIGHT.rotated(_rng.randf_range(0,TAU))
			_stamp(rooms[i]+direction*radius*.82,Vector2(_rng.randf_range(6.,14.),_rng.randf_range(6.,13.)))
	for link in plan[1]: _trail(link)
	_sculpt()
	_triangulate()
	_obstacles()

# The signed shoreline is sampled once. Both navigation and mesh clipping
# interpolate the same triangles, including the corners of narrow peninsulas.
func _stamp(p:Vector2, radii:Vector2):
	var c=(p-bounds.position)/STEP
	var v=radii/STEP+Vector2(4,4)
	var mult=minf(radii.x,radii.y)
	for y in range(maxi(0,floori(c.y-v.y)),mini(rows,ceili(c.y+v.y))):
		for x in range(maxi(0,floori(c.x-v.x)),mini(pitch,ceili(c.x+v.x))):
			var depth=(1.-((Vector2(x,y)-c)*STEP/radii).length())*mult
			var k=x+y*pitch
			samples[k]=maxf(samples[k],depth)

func _trail(link):
	var a:Vector2=rooms[link[0]]
	var b:Vector2=rooms[link[1]]
	var tangent=a.direction_to(b)
	var across=tangent.orthogonal()
	var count=ceili(a.distance_to(b)/6.)*2
	var path=PackedVector2Array()
	var kind=link[4] if link.size()>4 else ""
	for i in count+1:
		var t=float(i)/count
		var p=a.lerp(b,t)+across*sin(PI*t)*link[2]
		path.append(p)
		var radius=link[3]*(1.+.13*cos(3.*PI*t))
		_stamp(p,Vector2.ONE*radius)
	if kind:
		var mid=path[count/2]
		hazards.append({"kind":kind,"p":mid,"dir":tangent,"off":false,"depth":2. if kind=="gap" else .82,"width":3.8})
	paths.append(path)
	_path_widths.append(link[3])
	links.append([link[0],link[1]])

func _sculpt():
	for y in rows:
		for x in pitch:
			var k=x+y*pitch
			var p=bounds.position+Vector2(x,y)*STEP
			var n=_noise.get_noise_2dv(p)
			samples[k]+=n*3.55
			var rise=clampf(-p.y/absf(rooms.back().y),0.,1.)
			var hill=sin(.081*p.x+.051*p.y+district)*.87+cos(.103*p.y-.033*p.x)*.54
			elevations[k]=1.45+rise*6.65+hill+_noise.get_noise_2dv(p*.44)*1.25+n*.16
	for h in hazards:
		# A crossing narrows gradually to the same width as its obstacle.
		var center=Vector2i((h.p-bounds.position)/STEP)
		var level=height(h.p)
		for y in range(center.y-12,center.y+13):
			for x in range(center.x-12,center.x+13):
				var k=x+y*pitch
				var d=bounds.position+Vector2(x,y)*STEP-h.p
				var depth=absf(d.dot(h.dir))
				var lateral=absf(d.cross(h.dir))
				if depth>11. or lateral>14.: continue
				var width=3.65+maxf(0.,depth-3.)*.90
				var width_mask=width-lateral
				if depth<9.: samples[k]=minf(samples[k],width_mask)
				if lateral<6.: samples[k]=maxf(samples[k],width_mask if depth<4. else 3.8-lateral)
				if h.kind=="gap": samples[k]=minf(samples[k],depth-2.)
				elevations[k]=lerpf(level,elevations[k],smoothstep(4.,10.,d.length()))
	for i in samples.size():
		if absf(samples[i])<.002: samples[i]=.002 if samples[i]>=0. else -.002

func _sample(p:Vector2, data:PackedFloat32Array) -> float:
	var cell=(p-bounds.position)/STEP
	var x=floori(cell.x)
	var y=floori(cell.y)
	if x<0 or y<0 or x>=pitch-1 or y>=rows-1: return -100.0
	var k=y*pitch+x
	var u=cell.x-x
	var v=cell.y-y
	if u>v:
		return data[k]*(1.-u)+data[k+1]*(u-v)+data[k+pitch+1]*v
	return data[k]*(1.-v)+data[k+pitch]*(v-u)+data[k+pitch+1]*u

func contains(p:Vector2) -> bool:
	return _sample(p,samples)>=0.

func height(p:Vector2) -> float:
	return _sample(p.clamp(bounds.position,bounds.end-Vector2.ONE*.01),elevations)

func crossing(p:Vector2,h:Dictionary,pad:=.0) -> bool:
	var d=p-h.p
	return absf(d.dot(h.dir))<=h.depth+pad and absf(d.cross(h.dir))<=h.width+pad

func _triangulate():
	var points=PackedVector3Array()
	points.resize(samples.size())
	for k in samples.size():
		points[k]=Vector3(bounds.position.x+(k%pitch)*STEP,elevations[k],bounds.position.y+(k/pitch)*STEP)
	for y in rows-1:
		for x in pitch-1:
			var k=x+pitch*y
			if samples[k]<0. and samples[k+1]<0. and samples[k+pitch]<0. and samples[k+pitch+1]<0.: continue
			_tri(points,k,k+1,k+pitch+1)
			_tri(points,k,k+pitch+1,k+pitch)
	while not _edges.is_empty():
		var coast=PackedVector2Array()
		var key=_edges.keys()[0]
		while _edges.has(key):
			var edge=_edges[key]
			_edges.erase(key)
			coast.append(edge[0])
			key=edge[1]
		if coast.size()>2: polygons.append(coast)

func _tri(points:PackedVector3Array,a:int,b:int,c:int):
	var total=int(samples[a]>0.)+int(samples[b]>0.)+int(samples[c]>0.)
	if total==0: return
	if total==3:
		surface.append(points[a])
		surface.append(points[b])
		surface.append(points[c])
		return
	# Rotate so that a is the only vertex of its sign.
	if (samples[b]>0.)==(total==1):
		var tmp=a
		a=b
		b=c
		c=tmp
	elif (samples[c]>0.)==(total==1):
		var tmp=c
		c=b
		b=a
		a=tmp
	var u=points[a].lerp(points[b],samples[a]/(samples[a]-samples[b]))
	var v=points[a].lerp(points[c],samples[a]/(samples[a]-samples[c]))
	var ab=Vector2i(mini(a,b),maxi(a,b))
	var ac=Vector2i(mini(a,c),maxi(a,c))
	if total==1:
		surface.append(points[a])
		surface.append(u)
		surface.append(v)
		_edges[ab]=[Vector2(u.x,u.z),ac]
	else:
		surface.append(u)
		surface.append(points[b])
		surface.append(points[c])
		surface.append(u)
		surface.append(points[c])
		surface.append(v)
		_edges[ac]=[Vector2(v.x,v.z),ab]

func _obstacles():
	for i in rooms.size():
		var center:Vector2=rooms[i]
		var count=_rng.randi_range(7,11)
		for j in count:
			var dir=Vector2.RIGHT.rotated(TAU*(j+_rng.randf_range(-.32,.32))/count)
			var p=center+dir*_rng.randf_range(8.1 if i<rooms.size()-1 else 12.,18.)
			var radius=_rng.randf_range(.72,1.84)
			if _sample(p,samples)<radius+1.: continue
			if p.distance_to(exit_pos)<5. or p.distance_to(Vector2(0,5))<5.: continue
			var clear=true
			for path in paths:
				for point in path:
					if p.distance_squared_to(point)<pow(3.25+radius,2):
						clear=false
						break
			if clear: blocks.append(Vector3(p.x,radius,p.y))

func nearest_room(p:Vector2) -> int:
	var best=0
	for i in rooms.size():
		if p.distance_squared_to(rooms[i])<p.distance_squared_to(rooms[best]): best=i
	return best

# Direct collision is continuous. A coarser routing grid gives directions
# around cliffs and trunks, and treats a repairable crossing as a route.
var _blocks_by_cell := {}
var _last_goal := Vector2.INF
var _from := Vector2.INF
var _next := Vector2.INF
var chart_route := PackedVector2Array()

func _index_blocks():
	for b in blocks:
		var cell=Vector2i((Vector2(b.x,b.z)/6.).floor())
		for y in range(-1,2):
			for x in range(-1,2):
				var key=cell+Vector2i(x,y)
				if not _blocks_by_cell.has(key): _blocks_by_cell[key]=[]
				_blocks_by_cell[key].append(b)

func clear_of_rocks(p:Vector2, margin:float)->bool:
	if _blocks_by_cell.is_empty(): _index_blocks()
	var group=_blocks_by_cell.get(Vector2i((p/6.).floor()))
	if group!=null:
		for b in group:
			if Vector2(b.x,b.z).distance_squared_to(p)<(b.y+margin)*(b.y+margin): return false
	return true

func walkable(p:Vector2,margin:float) -> bool:
	var land=contains(p)
	for h in hazards:
		if p.distance_squared_to(h.p)>30.: continue
		if h.kind=="gap" and h.off and crossing(p,h,.08): return true
		if h.kind=="briar" and not h.off and crossing(p,h): return false
	return land and clear_of_rocks(p,margin)

func _make_grid():
	_navigation=AStarGrid2D.new()
	_navigation.region=Rect2i(0,0,pitch,rows)
	_navigation.cell_size=Vector2.ONE*STEP
	_navigation.offset=bounds.position
	_navigation.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_navigation.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	_navigation.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	_navigation.update()
	_navigation.fill_solid_region(_navigation.region,true)
	for k in samples.size():
		if samples[k]<1.15: continue
		var cell=Vector2i(k%pitch,k/pitch)
		var p=bounds.position+Vector2(cell)*STEP
		if clear_of_rocks(p,1.05):
			_navigation.set_point_solid(cell,false)
			if samples[k]<2.7: _navigation.set_point_weight_scale(cell,1.6)
	for h in hazards:
		var middle=Vector2i(((h.p-bounds.position)/STEP).round())
		for x in range(-4,5):
			for y in range(-4,5):
				var cell=middle+Vector2i(x,y)
				var p=bounds.position+Vector2(cell)*STEP
				if crossing(p,h,2.) and absf((p-h.p).cross(h.dir))<2.1:
					_navigation.set_point_solid(cell,false)

func _closest_cell(p:Vector2)->Vector2i:
	var center=Vector2i(((p-bounds.position)/STEP).round())
	for r in 9:
		for x in range(-r,r+1):
			for y in range(-r,r+1):
				if abs(x)!=r and abs(y)!=r: continue
				var k=center+Vector2i(x,y)
				if _navigation.is_in_boundsv(k) and not _navigation.is_point_solid(k): return k
	return center

func _clear_line(a:Vector2,b:Vector2)->bool:
	var steps=ceili(a.distance_to(b)*1.8)
	for i in range(1,steps+1):
		var p=a.lerp(b,float(i)/steps)
		if not clear_of_rocks(p,.52): return false
		if _sample(p,samples)>.32: continue
		var span=false
		for h in hazards:
			if h.kind=="gap" and crossing(p,h,.65) and absf((p-h.p).cross(h.dir))<2.4:
				span=true
				break
		if not span: return false
	return true

func waypoint(p:Vector2,goal:Vector2)->Vector2:
	var target=_waypoint(p,goal)
	for h in hazards:
		if h.off or p.distance_squared_to(h.p)>144.: continue
		var approach=(h.p-p).dot(h.dir)
		if (target-h.p).dot(h.dir)*approach<=0.: continue
		if absf((p-h.p).cross(h.dir))>6.5: continue
		if absf(approach)>6. or absf((p-h.p).cross(h.dir))>1.:
			return h.p-h.dir*signf(approach)*3.
		return h.p+h.dir*signf(approach)*5.
	return target

func _waypoint(p:Vector2,goal:Vector2)->Vector2:
	if p.distance_to(_from)<1.65 and _last_goal==goal and p.distance_to(_next)>1.0:
		return _next
	_from=p
	_last_goal=goal
	_next=goal
	if p.distance_to(goal)<15. and _clear_line(p,goal):
		chart_route=PackedVector2Array([p,goal])
		return goal
	if _navigation==null: _make_grid()
	chart_route=_navigation.get_point_path(_closest_cell(p),_closest_cell(goal))
	if chart_route.is_empty(): return goal
	for index in range(mini(12,chart_route.size()-1),-1,-1):
		var next=chart_route[index]
		if _clear_line(p,next):
			_next=next
			return next
	_next=chart_route[0]
	return _next
