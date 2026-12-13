## Each cast draws a single reusable mesh of tapered strips. Its vertex
## coordinates encode progress along a strip, side of the ridge and strip ID.
extends RefCounted

const MAGIC = preload("res://shaders/spells/sorcery.gdshader")
const BOOK = preload("res://game/grimoire.gd")
const KINDS = {
	"burn": 0, "embers": 0, "steam": 1, "surge": 2, "blink": 3,
	"frost": 4, "oil": 5, "thorn": 6, "heal": 6, "web": 9,
}
const SEGMENTS = 16
const RIPPLES = 8
const AERIAL = 20
const MODES = ["burst", "ray", "meteor"]

static func strips(count: int, burst: bool) -> ArrayMesh:
	var coordinates := PackedVector3Array()
	var faces := PackedInt32Array()
	if burst: count += RIPPLES
	# Burst meshes also carry two ground ripples. Give their eight quarter
	# arcs stable IDs even when the number of aerial strips is reduced.
	for j in count:
		var index := j
		if burst:
			# Ground first so it never paints over the airborne strips.
			index = AERIAL + j if j < RIPPLES else j - RIPPLES
		for i in SEGMENTS+1:
			var k := coordinates.size()
			for side in [-1, 0, 1]:
				coordinates.append(Vector3(float(i)/SEGMENTS, side, index))
			if i < SEGMENTS:
				for a in [k, k+1]:
					faces.append_array(PackedInt32Array([a,a+1,a+3,a+1,a+4,a+3]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = coordinates
	data[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh

static func make(stage, style: String, start: Vector3, end: Vector3, element: String, r: float) -> MeshInstance3D:
	var mode := MODES.find(style)
	var school := BOOK.SCHOOLS.find(element)
	if school < 0:
		school = KINDS.get(element, 8)
	var count := AERIAL
	if mode == 1:
		count = 5 if school == 2 else (1 if element == "star" else 3)
	elif stage.quiet or r < 2.0:
		count = 10
	var key := style + str(count)
	if not stage.forms.has(key):
		stage.forms[key] = strips(count, mode == 0)
	var model := MeshInstance3D.new()
	model.mesh = stage.forms[key]
	model.position = end
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bounds := AABB(Vector3.ZERO, Vector3.ZERO).grow(r+2.)
	if mode == 1: bounds = bounds.expand(start-end)
	if mode == 2: bounds = bounds.expand(Vector3(0,20,0))
	model.custom_aabb = bounds
	var mat := ShaderMaterial.new()
	mat.shader = MAGIC
	mat.set_shader_parameter(&"relief", stage.relief)
	mat.set_shader_parameter(&"lookup", stage.grid_uv)
	mat.set_shader_parameter(&"source_point", start-end)
	mat.set_shader_parameter(&"radius", r)
	mat.set_shader_parameter(&"school", school)
	mat.set_shader_parameter(&"mode", mode)
	mat.set_shader_parameter(&"muted", stage.quiet)
	mat.set_shader_parameter(&"tint", BOOK.color(element))
	mat.render_priority = 2
	model.material_override = mat
	stage.add_child(model)
	return model
