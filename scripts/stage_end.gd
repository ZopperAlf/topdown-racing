class_name StageEnd
extends RefCounted

## A stage does not begin or end in the middle of nowhere: behind the start and behind the finish the road goes on
## to a walled yard with a service park or a village. Only scenery, the timed course stays as it is.

const GAP := 1.3 # m between two buildings
const VILLAGES := {
	"sonnenwald": { "row": ["stuga", "farm", "stuga"], "back": ["farm"], "middle": "maypole" },
	"regenwald": { "row": ["cottage", "cottage", "cottage"], "back": ["castle"], "middle": "phonebox" },
	"wueste": { "row": ["kasbah", "berber", "kasbah"], "back": ["kasbah"], "middle": "palm" },
	"schneenacht": { "row": ["rorbu", "hut", "rorbu"], "back": ["stave"], "middle": "lantern" },
	"lissabon": { "row": ["casa_a", "casa_c", "casa_b"], "back": ["igreja"], "middle": "laranja" },
}

var track: TrackBuilder
var line: TrackBuilder # the piece of road between the stage and the yard
var origin: Vector3
var dir: Vector3 # away from the stage
var right: Vector3
var length: float = 0.0
var half: float = 0.0 # half width of the yard
var depth: float = 0.0
var village: bool = false

## Looks for room, smaller and closer if need be. null: none, the road just ends.
static func plan(t: TrackBuilder, at_start: bool) -> StageEnd:
	var e := StageEnd.new()
	e.track = t
	var i: int = 0 if at_start else t.sample_n - 1
	e.origin = t.points[i]
	e.dir = t.tangents[i] * (-1.0 if at_start else 1.0)
	e.right = Vector3(-e.dir.z, 0.0, e.dir.x)
	e.village = not at_start and not t.is_climb()
	for size: Array in ([[16.0, 17.0, 22.0], [12.0, 14.0, 18.0]] if at_start else [[30.0, 20.0, 34.0], [24.0, 17.0, 28.0], [20.0, 15.0, 22.0]]):
		e.length = size[0]
		e.half = size[1]
		e.depth = size[2]
		if e._has_room(at_start):
			return e
	return null

func _has_room(at_start: bool) -> bool:
	for p: Vector3 in [at(length, -half), at(length, half), at(length + depth, -half), at(length + depth, half), at(length + depth * 0.5, 0.0), at(length * 0.5, -11.0), at(length * 0.5, 11.0)]:
		for rd: Dictionary in track._river_defs:
			if absf(p.z - track._river_center_z(rd, p.x)) < 20.0:
				return false
		for k in range(0, track.sample_n, 2):
			var away: float = track.cum_len[k] if at_start else track.total_length - track.cum_len[k]
			if away > 50.0 and Vector2(track.points[k].x - p.x, track.points[k].z - p.z).length() < 27.0:
				return false
	return true

## u metres away from the stage, v metres to the side.
func at(u: float, v: float, y: float = 0.0) -> Vector3:
	return origin + dir * u + right * v + Vector3(0, y, 0)

## Distance as TrackBuilder._closest_track_dist_y() measures it: 10.8 is the wall.
func gap(x: float, z: float) -> float:
	var d := Vector2(x - origin.x, z - origin.z)
	var u: float = d.dot(Vector2(dir.x, dir.z))
	var v: float = absf(d.dot(Vector2(right.x, right.z)))
	var road: float = Vector2(maxf(maxf(-u, u - length), 0.0), v).length()
	var a: float = absf(u - length - depth * 0.5) - depth * 0.5
	var b: float = v - half
	var yard: float = Vector2(maxf(a, 0.0), maxf(b, 0.0)).length() if a > 0.0 or b > 0.0 else maxf(a, b)
	return minf(road, TrackBuilder.WALL_HALF_WIDTH + yard)

func outline() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var u := 0.0
	while u < length:
		out.append(at(u, 0.0))
		u += 8.0
	for k in range(5):
		for v: float in [-half, half]:
			out.append(at(length + depth * float(k) / 4.0, v))
	return out

func build_line() -> void:
	line = TrackBuilder.new()
	line._main = track
	line.is_rally_stage = true
	line.is_stage_end = true
	line.scenario = track.scenario
	var surf: Array = track.spec["surf"]
	line.spec = { "id": track.spec["id"], "kind": "joker", "biome": track.spec["biome"], "surf": [[0, surf[0 if dir.dot(track.tangents[0]) < -0.99 else -1][1]]] }
	# It begins a little under the stage, or a hairline shows where they meet
	line._joker_ctrl = [at(-10.0, 0.0), at(-0.25, 0.0), at(length, 0.0), at(length + 10.0, 0.0)]
	track.add_child(line)
	line._sample_spline()
	line._prepare_stage_rivers()
	line._build_spline_chunks()
	line._read_surfaces()

func build_yard(ground: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y: float = 0.045 - TrackBuilder.JOKER_ROAD_DROP
	var c: Array[Vector3] = [at(length, -half, y), at(length, half, y), at(length + depth, half, y), at(length + depth, -half, y)]
	for k: int in [0, 2, 1, 0, 3, 2]:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(7.5, 0.0))
		st.add_vertex(c[k])
	_add(st.commit(), ground)

	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const THICK := 0.65
	var road: float = TrackBuilder.WALL_HALF_WIDTH + THICK
	for s: float in [-1.0, 1.0]:
		_wall(st, Vector2(length - THICK * 0.5, s * road), Vector2(length - THICK * 0.5, s * (half + THICK)))
		_wall(st, Vector2(length, s * (half + THICK * 0.5)), Vector2(length + depth, s * (half + THICK * 0.5)))
	_wall(st, Vector2(length + depth + THICK * 0.5, -half - THICK), Vector2(length + depth + THICK * 0.5, half + THICK))
	_add(st.commit(), SceneryKit.paint_material())

func _wall(st: SurfaceTool, a: Vector2, b: Vector2) -> void:
	var n: int = maxi(int(a.distance_to(b) / 4.0), 1)
	for k in range(n):
		var p: Vector2 = a.lerp(b, float(k) / float(n))
		var q: Vector2 = a.lerp(b, float(k + 1) / float(n))
		var mid: Vector2 = (p + q) * 0.5
		var along: Vector3 = (at(q.x, q.y) - at(p.x, p.y)).normalized()
		SceneryKit._box(st, Transform3D(Basis(along.cross(Vector3.UP), Vector3.UP, -along), at(mid.x, mid.y, -0.775)), Vector3(0.65, 3.65, p.distance_to(q)), Color("#C9C0B0") if k % 2 == 0 else Color("#B3AA9B"))

func _add(mesh: Mesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	track.add_child(mi)

# ------------------------------------------------------------------ what stands there

func furnish(sets: Dictionary) -> void:
	var look: Dictionary = VILLAGES[track.scenario.id] if village else { "row": ["service_a", "service_b", "service_c"], "back": ["service_b", "service_a"], "middle": "" }
	var deep: float = 0.0
	for kind: String in look["back"]:
		deep = maxf(deep, SceneryKit.mesh(kind).get_aabb().size.z + 1.6)
	var people: float = half
	for s: float in [-1.0, 1.0]:
		people = minf(people, half - 1.8 - _row(sets, look["row"], length + 1.0, length + depth - deep, func(u: float, back: float) -> Vector3: return at(u, s * (half - back)), -right * s))
	_row(sets, look["back"], 1.0 - half, half - 1.0, func(v: float, back: float) -> Vector3: return at(length + depth - back, v), -dir)
	if look["middle"] != "":
		for s: float in [-1.0, 1.0]:
			_place(sets, look["middle"], at(length + depth - deep - 1.0, s * (people - 3.0)), -dir)
	var spots: Array[Vector3] = []
	for k in range(14):
		var s: float = -1.0 if k % 2 == 0 else 1.0
		spots.append(at(length + 1.5 + float(k / 2) * (depth - deep - 3.0) / 7.0, s * (people + 0.35 * sin(float(k) * 2.1)), 0.05))
	track.fixed_crowds.append(spots)

## As many as fit side by side between two positions, backs to the wall. Returns the depth of the deepest one.
func _row(sets: Dictionary, kinds: Array, from: float, to: float, spot: Callable, facing: Vector3) -> float:
	var fit: Array[String] = []
	var wide := 0.0
	var deepest := 0.0
	for k in range(8):
		var kind: String = kinds[k % kinds.size()]
		var w: float = SceneryKit.mesh(kind).get_aabb().size.x + GAP
		if wide + w > to - from:
			break
		fit.append(kind)
		wide += w
	var x: float = (from + to - wide) * 0.5
	for kind: String in fit:
		var box: AABB = SceneryKit.mesh(kind).get_aabb()
		x += (box.size.x + GAP) * 0.5
		var right_of: Vector3 = Vector3.UP.cross(facing)
		var p: Vector3 = spot.call(x, 0.6 - box.position.z)
		_place(sets, kind, p - right_of * box.get_center().x, facing)
		x += (box.size.x + GAP) * 0.5
		deepest = maxf(deepest, box.size.z)
	return deepest

func _place(sets: Dictionary, kind: String, pos: Vector3, facing: Vector3) -> void:
	track._put(sets, kind, pos, atan2(facing.x, facing.z), Vector3.ONE)
