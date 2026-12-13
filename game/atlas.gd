extends RefCounted

# Each district is an orthogonal graph. Coordinates are X/Z, with north at -Z.
const DISTRICTS = [
	["The Salt Quay", "The sea swallowed Vesper. Every night, its bell still calls the dead home.", "Break the two moorings", "An iron tongue lies in the silt. The bell above is ringing without it."],
	["Orchard of Names", "The trees remember every soul lost to the flood. Something is feeding on their roots.", "Sever the three roots", "A name appears beneath the bark. Yours."],
	["The Sunless Forge", "A furnace beneath the water. The ordination fires are still casting bronze saints.", "Ruin the three moulds", "Inside every mould, a human tooth. The saints were once the people of Vesper."],
	["Choir Cistern", "The drowned sing in one voice. Listen between the notes and you can hear them asking to be free.", "Silence the three choirs", "The last singer tells you who ordered the gates sealed. The bishop is still above."],
	["Cloister of Glass", "The bishop has woven a seal from the final breaths of the faithful.", "Break the four vows", "With the last vow broken, the water starts to fall. At the summit, a shadow reaches for the rope."],
	["Belfry of the Deep", "One more toll will drag the living down. End the bishop’s vigil.", "Unbind the bell", "For the first time in a century, the tide goes out. Beyond the steps, a child picks a copper bell from the mud. You let it ring."],
]
# Links [from, to, optional hazard]. Other rooms contain supplies and optional fights.
const PLANS = [
	[[[0,0],[0,-28],[30,-28],[0,-56],[0,-84]], [[0,1],[1,2,"briar"],[1,3],[3,4,"flame"]], [1,3]],
	[[[0,0],[0,-28],[-30,-28],[30,-28],[30,-56],[0,-56],[0,-84]], [[0,1,"briar"],[1,2],[1,3],[3,4,"briar"],[4,5],[1,5,"flame"],[5,6]], [2,4,5]],
	[[[0,0],[-30,0],[-30,-28],[0,-28],[30,-28],[30,-56],[0,-56],[0,-84]], [[0,1],[1,2,"flame"],[2,3],[0,3,"gap"],[3,4,"flame"],[4,5],[5,6],[3,6,"flame"],[6,7]], [2,4,6]],
	[[[0,0],[0,-28],[-30,-28],[-30,-56],[0,-56],[30,-56],[30,-84],[0,-84],[0,-112]], [[0,1,"gap"],[1,2],[2,3,"gap"],[3,4],[1,4,"briar"],[4,5],[5,6,"flame"],[6,7],[4,7,"gap"],[7,8]], [3,6,7]],
	[[[0,0],[-30,0],[30,0],[-30,-28],[30,-28],[0,-28],[0,-56],[-30,-56],[30,-56],[0,-84]], [[0,1],[0,2],[1,3,"briar"],[2,4,"flame"],[3,5],[4,5],[5,6,"gap"],[3,7],[4,8],[6,7,"flame"],[6,8,"briar"],[6,9]], [1,4,7,8]],
	[[[0,0],[0,-28],[-30,-28],[30,-28],[0,-56],[0,-84]], [[0,1,"flame"],[1,2,"gap"],[1,3,"briar"],[1,4,"gap"],[4,5]], [2,3]],
]
var rects := []
var blocks := []
var rooms := []
var links := []
var seals := []
var hazards := []
var exit_pos := Vector2.ZERO

func _init(chapter: int):
	var plan = PLANS[chapter]
	seals = plan[2].duplicate()
	for pair in plan[0]:
		var center = Vector2(pair[0], pair[1])
		rooms.append(center)
		rects.append(Rect2(center - Vector2(11,10), Vector2(22,20)))
		var n = rooms.size()
		for sign_x in [-1,1]:
			for sign_y in [-1,1]:
				if (n+chapter) % 3 == 1 and sign_y == 1 and n > 1: continue
				var offset = Vector2(sign_x*(6 if n%2 else 7), sign_y*(5 if n%3 else 6))
				blocks.append(Vector3(center.x + offset.x, 1.0 if n%3 else 1.35, center.y + offset.y))
	exit_pos = rooms.back() + Vector2(0,-6)
	for edge in plan[1]:
		var a = rooms[edge[0]]
		var b = rooms[edge[1]]
		var v = (b - a).normalized()
		var mid = (a + b) * 0.5
		links.append([edge[0],edge[1]])
		var kind = edge[2] if edge.size() > 2 else ""
		var size = Vector2(6,10) if v.x == 0 else Vector2(10,6)
		if kind == "gap":
			var piece = size - v.abs() * 7
			for s in [-1,1]:
				rects.append(Rect2(mid + v*s*3.5 - piece/2, piece))
		else:
			rects.append(Rect2(mid - size/2, size))
		if kind:
			var footprint = size - v.abs() * (6.0 if kind=="gap" else 8.4)
			hazards.append({"p":mid,"dir":v,"kind":kind,"off":false,"bounds":Rect2(mid-footprint/2,footprint)})

func nearest_room(p: Vector2) -> int:
	var best = 0
	for i in rooms.size():
		if p.distance_squared_to(rooms[i]) < p.distance_squared_to(rooms[best]):
			best = i
	return best

# The guidance ribbon follows the actual walkways, even when a seal is across the water.
func route(p: Vector2, goals: Array) -> Array:
	var start = nearest_room(p)
	var pool = [[start]]
	var seen = [start]
	while pool:
		var path = pool.pop_front()
		if path.back() in goals:
			return path
		for link in links:
			if not path.back() in link: continue
			var next = link[1] if link[0] == path.back() else link[0]
			if next not in seen:
				seen.append(next)
				pool.append(path + [next])
	return []
