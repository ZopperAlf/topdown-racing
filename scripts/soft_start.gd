class_name SoftStart
extends CanvasLayer

## Browsers on Windows need seconds to build the shaders of a whole landscape, and until now the page stood still for
## that long before the menu came. So the menu comes first, in front of a plain curtain, and the landscape behind it is
## drawn bit by bit: a few materials per picture. When everything is there, the curtain fades away.

signal done

const SLOW_MS := 30 # a picture that took longer has built shaders: take only one material for the next
const MOST := 3 # materials at once while nothing has to be built
const FADE := 0.7 # s

var _groups: Array = [] # of arrays of [node, its render layers]
var _batch: int = 1
var _last: int = 0
var _curtain := ColorRect.new()
var _is_open: bool = false

static func begin(main: Node3D) -> SoftStart:
	var s := SoftStart.new()
	s.layer = 1 # in front of the landscape, behind the menu
	s._curtain.color = Color("#1B2230") # the colour of the loading page
	s._curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s._curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.add_child(s._curtain)
	var by_look: Dictionary = {}
	s._collect(main, by_look)
	s._groups = by_look.values()
	main.add_child(s)
	return s

func _collect(node: Node, by_look: Dictionary) -> void:
	for c: Node in node.get_children():
		if c is CanvasLayer or c is Viewport:
			continue
		if c is GeometryInstance3D:
			var g := c as GeometryInstance3D
			var key: Array = _look(g)
			if not by_look.has(key):
				by_look[key] = []
			by_look[key].append([g, g.layers])
			g.layers = 0
		_collect(c, by_look)

func _look(g: GeometryInstance3D) -> Array:
	if g.material_override != null:
		return [g.get_class(), g.material_override]
	var mesh: Mesh = null
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
	if mesh == null or mesh.get_surface_count() == 0:
		return [g.get_class()]
	var own: Material = (g as MeshInstance3D).get_surface_override_material(0) if g is MeshInstance3D else null
	return [g.get_class(), own if own != null else mesh.surface_get_material(0)]

func _process(_delta: float) -> void:
	if _is_open:
		return
	var now: int = Time.get_ticks_msec()
	_batch = 1 if now - _last > SLOW_MS else mini(_batch * 2, MOST)
	_last = now
	for i in range(mini(_batch, _groups.size())):
		_show(_groups.pop_front())
	if _groups.is_empty():
		_open()

func _show(group: Array) -> void:
	for e: Array in group:
		if is_instance_valid(e[0]): # the track may have been replaced in the meantime
			(e[0] as GeometryInstance3D).layers = e[1]

func _open() -> void:
	_is_open = true
	done.emit()
	var tw := create_tween()
	tw.tween_interval(0.05)
	tw.tween_property(_curtain, "modulate:a", 0.0, FADE)
	tw.tween_callback(queue_free)

## A race begins before all is drawn: the rest comes at once, behind the loading screen.
func finish() -> void:
	if _is_open:
		return
	while not _groups.is_empty():
		_show(_groups.pop_front())
	_curtain.visible = false
	_open()
